(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-campaign-closed (err u104))
(define-constant err-milestone-not-ready (err u105))
(define-constant err-insufficient-funds (err u106))

(define-constant tier-bronze u100000)
(define-constant tier-silver u500000)
(define-constant tier-gold u1000000)
(define-constant tier-platinum u5000000)
(define-constant tier-diamond u10000000)


(define-map campaigns
  { campaign-id: uint }
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    target-amount: uint,
    raised-amount: uint,
    creator: principal,
    status: (string-ascii 10),
    created-at: uint,
    milestones: uint
  }
)

(define-map milestones
  { campaign-id: uint, milestone-id: uint }
  {
    description: (string-ascii 300),
    amount: uint,
    completed: bool,
    verified-by: (optional principal),
    completion-block: (optional uint)
  }
)

(define-map donations
  { campaign-id: uint, donor: principal }
  { amount: uint, donated-at: uint }
)

(define-map oracles principal bool)

(define-data-var next-campaign-id uint u1)
(define-data-var platform-fee-rate uint u50)

(define-public (register-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set oracles oracle true))
  )
)

(define-public (remove-oracle (oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete oracles oracle))
  )
)

(define-public (create-campaign 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (target-amount uint)
    (milestone-descriptions (list 10 (string-ascii 300)))
  )
  (let
    (
      (campaign-id (var-get next-campaign-id))
      (milestone-amount (/ target-amount (len milestone-descriptions)))
    )
    (map-set campaigns
      { campaign-id: campaign-id }
      {
        title: title,
        description: description,
        target-amount: target-amount,
        raised-amount: u0,
        creator: tx-sender,
        status: "active",
        created-at: stacks-block-height,
        milestones: (len milestone-descriptions)
      }
    )
    (map create-milestone-helper 
         (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9)
         milestone-descriptions
    )
    (var-set next-campaign-id (+ campaign-id u1))
    (ok campaign-id)
  )
)

(define-private (create-milestone-helper (index uint) (description (string-ascii 300)))
  (let ((campaign-id (- (var-get next-campaign-id) u1)))
    (if (< index (len (list description)))
      (map-set milestones
        { campaign-id: campaign-id, milestone-id: index }
        {
          description: description,
          amount: (/ (get target-amount (unwrap-panic (map-get? campaigns { campaign-id: campaign-id }))) 
                     (get milestones (unwrap-panic (map-get? campaigns { campaign-id: campaign-id })))),
          completed: false,
          verified-by: none,
          completion-block: none
        }
      )
      false
    )
  )
)

(define-public (donate (campaign-id uint) (amount uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-not-found))
      (current-donation (default-to { amount: u0, donated-at: u0 } 
                                  (map-get? donations { campaign-id: campaign-id, donor: tx-sender })))
    )
    (asserts! (is-eq (get status campaign) "active") err-campaign-closed)
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign { raised-amount: (+ (get raised-amount campaign) amount) })
    )
    (map-set donations
      { campaign-id: campaign-id, donor: tx-sender }
      { 
        amount: (+ (get amount current-donation) amount),
        donated-at: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (verify-milestone (campaign-id uint) (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id }) err-not-found))
      (is-oracle (default-to false (map-get? oracles tx-sender)))
    )
    (asserts! is-oracle err-unauthorized)
    (asserts! (not (get completed milestone)) err-milestone-not-ready)
    (map-set milestones
      { campaign-id: campaign-id, milestone-id: milestone-id }
      (merge milestone {
        completed: true,
        verified-by: (some tx-sender),
        completion-block: (some stacks-block-height)
      })
    )
    (try! (release-milestone-funds campaign-id milestone-id))
    (ok true)
  )
)

(define-private (release-milestone-funds (campaign-id uint) (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id }) err-not-found))
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-not-found))
      (release-amount (get amount milestone))
      (platform-fee (/ (* release-amount (var-get platform-fee-rate)) u10000))
      (net-amount (- release-amount platform-fee))
    )
    (try! (as-contract (stx-transfer? net-amount tx-sender (get creator campaign))))
    (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
    (ok true)
  )
)

(define-public (close-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-not-found))
    )
    (asserts! (or (is-eq tx-sender (get creator campaign)) (is-eq tx-sender contract-owner)) err-unauthorized)
    (map-set campaigns
      { campaign-id: campaign-id }
      (merge campaign { status: "closed" })
    )
    (ok true)
  )
)

(define-public (refund-donor (campaign-id uint) (donor principal))
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-not-found))
      (donation (unwrap! (map-get? donations { campaign-id: campaign-id, donor: donor }) err-not-found))
      (refund-amount (get amount donation))
    )
    (asserts! (is-eq (get status campaign) "closed") err-campaign-closed)
    (asserts! (or (is-eq tx-sender donor) (is-eq tx-sender contract-owner)) err-unauthorized)
    (try! (as-contract (stx-transfer? refund-amount tx-sender donor)))
    (map-delete donations { campaign-id: campaign-id, donor: donor })
    (ok true)
  )
)

(define-read-only (get-campaign (campaign-id uint))
  (map-get? campaigns { campaign-id: campaign-id })
)

(define-read-only (get-milestone (campaign-id uint) (milestone-id uint))
  (map-get? milestones { campaign-id: campaign-id, milestone-id: milestone-id })
)

(define-read-only (get-donation (campaign-id uint) (donor principal))
  (map-get? donations { campaign-id: campaign-id, donor: donor })
)

(define-read-only (is-oracle (address principal))
  (default-to false (map-get? oracles address))
)

(define-read-only (get-platform-fee-rate)
  (var-get platform-fee-rate)
)

(define-public (set-platform-fee-rate (rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= rate u1000) err-invalid-amount)
    (ok (var-set platform-fee-rate rate))
  )
)

(define-map donor-stats
  principal
  {
    total-donated: uint,
    campaigns-supported: uint,
    first-donation-block: uint,
    last-donation-block: uint,
    tier: (string-ascii 10)
  }
)

(define-data-var leaderboard-size uint u10)

(define-private (calculate-tier (amount uint))
  (if (>= amount tier-diamond)
    "diamond"
    (if (>= amount tier-platinum)
      "platinum"
      (if (>= amount tier-gold)
        "gold"
        (if (>= amount tier-silver)
          "silver"
          (if (>= amount tier-bronze)
            "bronze"
            "none"
          )
        )
      )
    )
  )
)

(define-private (update-donor-stats (donor principal) (amount uint) (campaign-id uint))
  (let
    (
      (existing-stats (map-get? donor-stats donor))
      (current-total (match existing-stats stats (get total-donated stats) u0))
      (current-campaigns (match existing-stats stats (get campaigns-supported stats) u0))
      (first-block (match existing-stats stats (get first-donation-block stats) stacks-block-height))
      (new-total (+ current-total amount))
    )
    (map-set donor-stats donor {
      total-donated: new-total,
      campaigns-supported: (+ current-campaigns u1),
      first-donation-block: first-block,
      last-donation-block: stacks-block-height,
      tier: (calculate-tier new-total)
    })
  )
)

(define-read-only (get-donor-stats (donor principal))
  (map-get? donor-stats donor)
)

(define-read-only (get-donor-tier (donor principal))
  (match (map-get? donor-stats donor)
    stats (ok (get tier stats))
    (ok "none")
  )
)


(define-map campaign-updates
  { campaign-id: uint, update-id: uint }
  {
    message: (string-ascii 500),
    posted-by: principal,
    posted-at: uint,
    milestone-ref: (optional uint)
  }
)

(define-map campaign-update-count
  { campaign-id: uint }
  { count: uint }
)

(define-public (post-campaign-update 
    (campaign-id uint) 
    (message (string-ascii 500))
    (milestone-ref (optional uint))
  )
  (let
    (
      (campaign (unwrap! (map-get? campaigns { campaign-id: campaign-id }) err-not-found))
      (current-count (default-to { count: u0 } (map-get? campaign-update-count { campaign-id: campaign-id })))
      (update-id (get count current-count))
    )
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (is-eq (get status campaign) "active") err-campaign-closed)
    (map-set campaign-updates
      { campaign-id: campaign-id, update-id: update-id }
      {
        message: message,
        posted-by: tx-sender,
        posted-at: stacks-block-height,
        milestone-ref: milestone-ref
      }
    )
    (map-set campaign-update-count
      { campaign-id: campaign-id }
      { count: (+ update-id u1) }
    )
    (ok update-id)
  )
)

(define-read-only (get-campaign-update (campaign-id uint) (update-id uint))
  (map-get? campaign-updates { campaign-id: campaign-id, update-id: update-id })
)

(define-read-only (get-campaign-update-count (campaign-id uint))
  (match (map-get? campaign-update-count { campaign-id: campaign-id })
    count-data (ok (get count count-data))
    (ok u0)
  )
)

(define-read-only (get-latest-campaign-update (campaign-id uint))
  (let
    (
      (count (default-to { count: u0 } (map-get? campaign-update-count { campaign-id: campaign-id })))
      (last-id (get count count))
    )
    (if (> last-id u0)
      (map-get? campaign-updates { campaign-id: campaign-id, update-id: (- last-id u1) })
      none
    )
  )
)