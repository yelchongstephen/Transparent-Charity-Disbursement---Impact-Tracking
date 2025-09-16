(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-campaign-closed (err u104))
(define-constant err-milestone-not-ready (err u105))
(define-constant err-insufficient-funds (err u106))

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
