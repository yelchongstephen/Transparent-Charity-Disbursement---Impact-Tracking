# 🏥 Transparent Charity Disbursement & Impact Tracking

A blockchain-based smart contract system that ensures transparent and accountable charity fund distribution through milestone-based releases verified by trusted oracles.

## ✨ Features

- 🎯 **Milestone-Based Fund Release**: Funds are only released when specific milestones are verified
- 🔍 **Oracle Verification System**: Trusted oracles verify milestone completion 
- 💰 **Transparent Donations**: All donations and disbursements are recorded on-chain
- 🏗️ **Campaign Management**: Create and manage charity campaigns with defined goals
- 📊 **Impact Tracking**: Track real-world impact through verified milestones
- 💵 **Automatic Refunds**: Donors can receive refunds if campaigns are closed without completion

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks Wallet or compatible wallet
- Basic understanding of Clarity smart contracts

### Installation

1. Clone the repository
2. Navigate to the project directory
3. Install dependencies:
```bash
clarinet check
```

## 📖 Usage

### For Campaign Creators

#### 1️⃣ Create a Campaign
```clarity
(contract-call? .charity-contract create-campaign 
  "Build School in Rural Village"
  "Construction of primary school with 5 classrooms, library, and playground"
  u1000000
  (list "Foundation laid" "Walls completed" "Roof installed" "Interior finished" "School operational"))
```

#### 2️⃣ Close Campaign (if needed)
```clarity
(contract-call? .charity-contract close-campaign u1)
```

### For Donors 💝

#### Make a Donation
```clarity
(contract-call? .charity-contract donate u1 u50000)
```

#### Check Your Donation
```clarity
(contract-call? .charity-contract get-donation u1 'SP1234567890ABCDEF)
```

#### Request Refund (if campaign closed)
```clarity
(contract-call? .charity-contract refund-donor u1 'SP1234567890ABCDEF)
```

### For Oracles 🔮

#### Register as Oracle (Owner only)
```clarity
(contract-call? .charity-contract register-oracle 'SP0987654321FEDCBA)
```

#### Verify Milestone
```clarity
(contract-call? .charity-contract verify-milestone u1 u0)
```

### For Contract Owners 👑

#### Set Platform Fee Rate (basis points)
```clarity
(contract-call? .charity-contract set-platform-fee-rate u250)
```

#### Remove Oracle
```clarity
(contract-call? .charity-contract remove-oracle 'SP0987654321FEDCBA)
```

## 📋 Read-Only Functions

### Get Campaign Details
```clarity
(contract-call? .charity-contract get-campaign u1)
```

### Get Milestone Status
```clarity
(contract-call? .charity-contract get-milestone u1 u0)
```

### Check Oracle Status
```clarity
(contract-call? .charity-contract is-oracle 'SP0987654321FEDCBA)
```

### Get Platform Fee Rate
```clarity
(contract-call? .charity-contract get-platform-fee-rate)
```

## 🔧 Contract Structure

### Data Maps
- **campaigns**: Store campaign information and metadata
- **milestones**: Track milestone progress and verification
- **donations**: Record donor contributions
- **oracles**: Manage trusted verification addresses

### Key Functions
- `create-campaign`: Initialize new charity campaign
- `donate`: Contribute funds to a campaign
- `verify-milestone`: Oracle verification of milestone completion
- `release-milestone-funds`: Automatic fund release after verification
- `register-oracle`: Add trusted verification addresses

## 🎯 Impact Tracking

The contract tracks real-world impact through:
- ✅ Milestone completion verification
- 📍 Block height timestamps for all activities  
- 🔗 Oracle verification history
- 💰 Fund flow transparency
- 📈 Campaign progress metrics

## 🔒 Security Features

- Owner-only oracle management
- Milestone verification requirements
- Automatic fund release only after verification
- Campaign status validation
- Platform fee controls

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🌟 Support

If you find this project helpful, please give it a star! ⭐
