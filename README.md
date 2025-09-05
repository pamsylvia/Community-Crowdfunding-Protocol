# 🌟 Community Crowdfunding Protocol (CrowdFund)

A decentralized crowdfunding smart contract built on Stacks that enables community-driven project funding with milestone-based fund release.

## 🚀 Features

- **📋 Project Creation**: Create funding campaigns with detailed milestones
- **💰 Secure Contributions**: Contributors can safely pledge STX tokens
- **🎯 Milestone-Based Release**: Funds are released only when milestones are approved by contributors
- **🔄 Automatic Refunds**: Built-in refund mechanism for failed or delayed projects
- **🗳️ Community Voting**: Contributors vote to approve milestone completions
- **📊 Progress Tracking**: Real-time funding and milestone progress monitoring
- **🎁 Reward Tiers**: Create contribution tiers with exclusive rewards for backers

## 🏗️ How It Works

1. **Project Creation** 📝  
   Project owners create campaigns with funding goals, deadlines, and predefined milestones

2. **Community Funding** 💵  
   Contributors pledge STX tokens to support projects they believe in

3. **Milestone Voting** 🗳️  
   When milestones are completed, contributors vote to approve fund release

4. **Fund Release** 💸  
   Approved milestone funds are automatically transferred to project owners

5. **Refund Protection** 🛡️  
   Automatic refunds if projects fail to reach goals or meet deadlines

## 📋 Usage Instructions

### Creating a Project

```clarity
(contract-call? .CrowdFund create-project 
  "Community Garden" 
  "Building a sustainable community garden for local food production"
  u1000000  ;; 1000 STX funding goal
  u4320     ;; deadline (block height)
  (list "Planning" "Construction" "Launch")  ;; milestone titles
  (list "Complete design and permits" "Build infrastructure" "Grand opening")  ;; descriptions
  (list u300000 u500000 u200000)  ;; milestone amounts
  (list u1440 u2880 u4320))       ;; milestone deadlines
```

### Contributing to a Project

```clarity
(contract-call? .CrowdFund contribute u1 u100000)  ;; contribute 100 STX to project #1
```

### Voting on Milestones

```clarity
(contract-call? .CrowdFund vote-milestone u1 u1)  ;; vote to approve milestone #1 of project #1
```

### Releasing Milestone Funds

```clarity
(contract-call? .CrowdFund release-milestone-funds u1 u1)  ;; release funds for approved milestone
```

### Requesting Refunds

```clarity
(contract-call? .CrowdFund request-refund u1)  ;; request refund for project #1
```

### Creating Reward Tiers

```clarity
(contract-call? .CrowdFund create-reward-tier 
  u1                           ;; project ID
  "Early Bird Special"         ;; reward title
  "Get exclusive access"       ;; description  
  u50000                       ;; minimum 50 STX contribution
  u100                         ;; maximum 100 backers
  true                         ;; digital reward
  "Digital artwork + newsletter") ;; reward details
```

### Claiming Rewards

```clarity
(contract-call? .CrowdFund claim-reward u1 u1)  ;; claim reward from tier #1 of project #1
```

### Fulfilling Rewards (Project Owner)

```clarity
(contract-call? .CrowdFund fulfill-reward u1 u1 'SP123...)  ;; mark reward as fulfilled
```

## 📖 Read-Only Functions

### Project Information
- `get-project (project-id)` - Get complete project details
- `get-project-stats (project-id)` - Get funding progress and statistics
- `calculate-funding-progress (project-id)` - Get funding percentage
- `is-project-active (project-id)` - Check if project is still accepting contributions

### Milestone Information  
- `get-milestone (project-id milestone-id)` - Get milestone details
- `get-milestone-progress (project-id milestone-id)` - Get voting progress
- `can-release-milestone (project-id milestone-id)` - Check if milestone can be released

### Contribution Information
- `get-contribution (project-id contributor)` - Get contributor's pledge details
- `get-project-contributors (project-id)` - List all project contributors
- `get-refundable-amount (project-id contributor)` - Check refundable amount

### Reward Information
- `get-reward-tier (project-id tier-id)` - Get reward tier details
- `get-reward-claim (project-id tier-id contributor)` - Get reward claim status
- `is-eligible-for-tier (project-id tier-id contributor)` - Check reward eligibility
- `get-contributor-rewards (project-id contributor)` - Get contributor's reward info
- `get-tier-availability (project-id tier-id)` - Check tier availability status

### Contract Information
- `get-next-project-id` - Get the ID for the next project
- `get-next-tier-id` - Get the ID for the next reward tier
- `get-total-contract-balance` - View total STX held by contract
- `has-voted-milestone (project-id milestone-id voter)` - Check if user voted on milestone

## 🔧 Development Setup

### Prerequisites
- [Clarinet](https://docs.hiro.so/stacks/clarinet) installed
- Node.js and npm for testing

### Installation

```bash
# Clone the repository
git clone https://github.com/pamsylvia/Community-Crowdfunding-Protocol
cd Community-Crowdfunding-Protocol

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Contract Validation

```bash
clarinet check
```

## 🏛️ Contract Architecture

The contract uses five main data structures:

- **Projects Map**: Stores project metadata, funding goals, and status
- **Milestones Map**: Tracks milestone details and approval status  
- **Contributions Map**: Records individual contributor pledges
- **Reward Tiers Map**: Defines contribution tiers with specific rewards
- **Reward Claims Map**: Tracks which contributors have claimed rewards

## 🔒 Security Features

- ✅ Only project owners can release milestone funds
- ✅ Contributors must vote to approve milestones before fund release
- ✅ Automatic refunds for failed projects
- ✅ Emergency pause functionality for contract owner
- ✅ Prevention of double contributions and voting
- ✅ Deadline enforcement for contributions and refunds

## 📊 Error Codes

| Code | Description |
|------|-------------|
| 100  | Unauthorized action |
| 101  | Project/milestone not found |
| 102  | Already exists (contribution/vote) |
| 103  | Insufficient funds |
| 104  | Project has ended |
| 105  | Project not funded |
| 106  | Milestone not ready |
| 107  | Already contributed/voted |
| 108  | Invalid amount |
| 109  | Deadline passed |
| 110  | Milestone already completed |
| 111  | Reward already claimed |
| 112  | Not eligible for reward tier |
| 113  | Invalid reward tier |

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run `clarinet check` to validate
5. Submit a pull request

## 📄 License

MIT License - see LICENSE file for details

---

Built with ❤️ for the Stacks community
