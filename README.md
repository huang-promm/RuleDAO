# RuleDAO

Organizational policy voting platform enabling transparent rule adoption and decision implementation through stakeholder participation and escrow mechanics.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

RuleDAO is a decentralized autonomous organization (DAO) smart contract built on the Stacks blockchain using Clarity. It provides a governance framework where stakeholders can propose, vote on, and implement organizational rules through a transparent, on-chain voting mechanism backed by STX escrow deposits.

The platform enables organizations to:
- Establish democratic decision-making processes
- Ensure stakeholder accountability through escrow mechanics
- Track and implement approved policies on-chain
- Maintain transparent voting records

## Features

### Membership System
- **Escrow-Based Membership**: Members join by depositing STX as escrow, ensuring skin-in-the-game participation
- **Dynamic Voting Power**: Voting power is proportional to escrow balance
- **Flexible Escrow Management**: Members can add more escrow or withdraw (subject to lock conditions)

### Proposal Management
- **Rule Proposals**: Create proposals with title, description, and rule hash for off-chain content verification
- **Time-Bound Voting**: Each proposal has a defined voting period (144 blocks, approximately 1 day)
- **State Tracking**: Proposals progress through Active, Passed, Rejected, and Executed states

### Voting Mechanism
- **Weighted Voting**: Votes are weighted by member's escrow balance
- **Quorum Requirements**: 20% of total escrow must participate for valid outcomes
- **Approval Threshold**: 50%+ approval required for proposals to pass
- **Vote Locking**: Escrow is locked during active proposal participation

### Governance Features
- **Proposal Finalization**: Anyone can trigger finalization after voting period ends
- **Execution Tracking**: Passed proposals can be marked as executed for implementation tracking
- **Admin Controls**: Contract owner can adjust minimum escrow requirements

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Voting Period | 144 blocks (~1 day) |
| Quorum | 20% |
| Approval Threshold | 50% |
| Default Min Escrow | 1,000,000 microSTX (1 STX) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR_NOT_AUTHORIZED | Caller lacks required permissions |
| u101 | ERR_ALREADY_MEMBER | Address is already a DAO member |
| u102 | ERR_NOT_MEMBER | Address is not a DAO member |
| u103 | ERR_PROPOSAL_NOT_FOUND | Proposal ID does not exist |
| u104 | ERR_PROPOSAL_EXPIRED | Proposal voting period has ended |
| u105 | ERR_PROPOSAL_NOT_EXPIRED | Proposal voting period still active |
| u106 | ERR_ALREADY_VOTED | Member has already voted on proposal |
| u107 | ERR_INSUFFICIENT_ESCROW | Insufficient escrow balance |
| u108 | ERR_PROPOSAL_ALREADY_EXECUTED | Proposal has already been executed |
| u109 | ERR_PROPOSAL_NOT_PASSED | Proposal did not pass voting |
| u110 | ERR_INVALID_AMOUNT | Invalid amount specified |
| u111 | ERR_ESCROW_LOCKED | Escrow is locked in active proposals |
| u112 | ERR_PROPOSAL_ACTIVE | Proposal is still in active voting |
| u113 | ERR_ZERO_VOTING_POWER | Member has no voting power |

### Proposal States

| State | Value | Description |
|-------|-------|-------------|
| STATE_ACTIVE | u0 | Proposal is open for voting |
| STATE_PASSED | u1 | Proposal passed after finalization |
| STATE_REJECTED | u2 | Proposal rejected after finalization |
| STATE_EXECUTED | u3 | Passed proposal has been executed |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity development environment
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) - For deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/RuleDAO.git
cd RuleDAO
```

2. Navigate to the contract directory:
```bash
cd RuleDAO_contract
```

3. Install dependencies and check contract:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

5. Start a local development console:
```bash
clarinet console
```

## Usage Examples

### Joining the DAO

To become a member, deposit at least 1 STX (1,000,000 microSTX):

```clarity
;; Join with minimum escrow (1 STX)
(contract-call? .RuleDAO join-dao u1000000)

;; Join with higher escrow for more voting power (10 STX)
(contract-call? .RuleDAO join-dao u10000000)
```

### Managing Escrow

```clarity
;; Add more escrow to increase voting power
(contract-call? .RuleDAO add-escrow u5000000)

;; Withdraw escrow (if not locked)
(contract-call? .RuleDAO withdraw-escrow u2000000)

;; Leave DAO and withdraw all escrow
(contract-call? .RuleDAO leave-dao)
```

### Creating a Proposal

```clarity
;; Create a new rule proposal
(contract-call? .RuleDAO create-proposal
    "Update Membership Requirements"
    "This proposal suggests increasing the minimum escrow to 5 STX to ensure committed participation."
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
)
```

### Voting on Proposals

```clarity
;; Vote in favor of proposal 0
(contract-call? .RuleDAO vote u0 true)

;; Vote against proposal 1
(contract-call? .RuleDAO vote u1 false)
```

### Finalizing and Executing Proposals

```clarity
;; Finalize a proposal after voting period ends
(contract-call? .RuleDAO finalize-proposal u0)

;; Execute a passed proposal
(contract-call? .RuleDAO execute-proposal u0)
```

### Querying Contract State

```clarity
;; Get proposal details
(contract-call? .RuleDAO get-proposal u0)

;; Get member information
(contract-call? .RuleDAO get-member 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)

;; Check proposal status
(contract-call? .RuleDAO get-proposal-status u0)

;; Get voting parameters
(contract-call? .RuleDAO get-voting-params)

;; Get DAO statistics
(contract-call? .RuleDAO get-member-count)
(contract-call? .RuleDAO get-total-escrow)
(contract-call? .RuleDAO get-proposal-count)
```

## Contract Functions

### Public Functions

#### Membership Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `join-dao` | `escrow-amount: uint` | Join the DAO by depositing STX escrow |
| `add-escrow` | `amount: uint` | Add more STX to increase voting power |
| `withdraw-escrow` | `amount: uint` | Withdraw STX from escrow balance |
| `leave-dao` | - | Exit DAO and withdraw all escrow |

#### Proposal Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-proposal` | `title: string-ascii 100`, `description: string-ascii 500`, `rule-hash: buff 32` | Create a new rule proposal |
| `vote` | `proposal-id: uint`, `vote-for: bool` | Cast a vote on an active proposal |
| `finalize-proposal` | `proposal-id: uint` | Finalize proposal after voting ends |
| `execute-proposal` | `proposal-id: uint` | Mark passed proposal as executed |

#### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-min-escrow` | `new-min: uint` | Update minimum escrow requirement (owner only) |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-proposal` | `proposal-id: uint` | Proposal details or none |
| `get-member` | `address: principal` | Member details or none |
| `get-vote` | `proposal-id: uint`, `voter: principal` | Vote details or none |
| `get-proposal-count` | - | Total number of proposals |
| `get-member-count` | - | Total number of members |
| `get-total-escrow` | - | Total STX in escrow |
| `get-min-escrow` | - | Minimum escrow requirement |
| `check-is-member` | `address: principal` | Boolean membership status |
| `get-member-voting-power` | `address: principal` | Member's voting power |
| `get-proposal-status` | `proposal-id: uint` | Comprehensive proposal status |
| `get-voting-params` | - | Voting configuration parameters |

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml with testnet settings:
```toml
[network]
name = "testnet"
```

2. Deploy using Clarinet:
```bash
clarinet deploy --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Update Clarinet.toml for mainnet:
```toml
[network]
name = "mainnet"
```

3. Deploy with appropriate fees:
```bash
clarinet deploy --mainnet
```

### Post-Deployment Setup

1. Verify contract deployment on explorer
2. Test basic functions (join-dao, create-proposal)
3. Configure minimum escrow if different from default
4. Document deployed contract address for users

## Security Notes

### Access Control
- Contract owner privileges are limited to adjusting minimum escrow requirements
- All other governance actions require membership
- Proposal creation and voting require active membership status

### Escrow Security
- STX deposits are held in the contract
- Withdrawal is permitted only for unlocked balances
- Voting locks escrow for the duration of active proposals
- Members can fully exit only when not participating in active votes

### Voting Integrity
- Each member can vote only once per proposal
- Voting power is snapshot at vote time based on escrow balance
- Votes cannot be changed after casting
- Finalization can only occur after voting period expires

### Best Practices
- Verify rule-hash matches off-chain proposal content before voting
- Review proposal details thoroughly before voting
- Maintain sufficient escrow for desired voting influence
- Monitor proposal expiration times

### Audit Recommendations
- Conduct formal security audit before mainnet deployment
- Test edge cases around escrow locking and unlocking
- Verify quorum and approval calculations under various scenarios
- Test contract behavior with maximum member and proposal counts

### Known Considerations
- Voting power is based on escrow at vote time, not at proposal creation
- Minimum escrow changes affect new members only
- Contract owner is set at deployment and cannot be transferred

## License

This project is open source. See the repository for license details.

---

For questions or contributions, please open an issue or pull request on the project repository.
