# DAO-Governed Identity Contract

A decentralized identity verification and reputation system built on Stacks blockchain, governed by community voting mechanisms.

## Overview

This smart contract implements a decentralized autonomous organization (DAO) that manages digital identities, reputation scores, and verification status through community governance. Members with sufficient reputation can participate in voting on identity verification proposals and reputation adjustments.

## Features

### 🆔 Identity Management
- **Decentralized Identity (DID)** creation and storage
- **Reputation scoring** system with community-driven adjustments
- **Multi-level verification** (unverified, community-verified, DAO-verified)
- **Immutable identity records** with creation timestamps

### 🗳️ DAO Governance
- **Proposal-based decision making** for identity verification and reputation changes
- **Weighted voting** based on member reputation
- **Quorum requirements** (60% participation threshold)
- **Time-bound voting** periods (~1 week)
- **Automatic proposal execution** upon successful voting

### 🏛️ Membership System
- **Reputation-based membership** (minimum 500 reputation required)
- **Voting power** calculated from reputation scores
- **Member activity tracking** (proposals made, votes cast)

## Contract Architecture

### Data Structures

#### Identities
```clarity
{
    did: string-ascii 256,           // Decentralized identifier
    reputation: uint,                // Community reputation score
    verified: bool,                  // Verification status
    created-at: uint,               // Block height of creation
    verification-level: uint         // 0=unverified, 1=community, 2=dao
}
```

#### Governance Members
```clarity
{
    voting-power: uint,             // Calculated from reputation
    joined-at: uint,                // Block height when joined
    proposals-made: uint,           // Number of proposals created
    votes-cast: uint                // Number of votes participated in
}
```

#### Proposals
```clarity
{
    proposer: principal,            // Who created the proposal
    proposal-type: uint,            // 1=verify, 2=reputation-change, 3=governance
    subject: principal,             // Target of the proposal
    description: string-ascii 512,  // Proposal description
    votes-for: uint,               // Supporting votes
    votes-against: uint,           // Opposing votes
    total-votes: uint,             // Total participation
    created-at: uint,              // Creation block
    ends-at: uint,                 // Voting deadline
    executed: bool,                // Execution status
    parameters: optional           // Type-specific parameters
}
```

## Key Functions

### Identity Functions

#### `create-identity`
Creates a new identity with initial reputation of 100.
```clarity
(create-identity "did:example:123abc")
```

#### `get-identity`
Retrieves identity information for a given principal.
```clarity
(get-identity 'SP1234...)
```

### DAO Functions

#### `join-dao`
Join the governance DAO (requires minimum 500 reputation).
```clarity
(join-dao)
```

#### `create-proposal`
Create a new governance proposal.
```clarity
(create-proposal 
    u1                          ;; proposal-type (1=verify)
    'SP1234...                  ;; subject principal
    "Verify John Doe identity"  ;; description
    none                        ;; reputation-delta (optional)
    (some u2)                   ;; verification-level (optional)
)
```

#### `vote`
Cast a vote on an active proposal.
```clarity
(vote u1 true)  ;; Vote 'yes' on proposal #1
```

#### `execute-proposal`
Execute a passed proposal after voting period ends.
```clarity
(execute-proposal u1)
```

## Governance Parameters

| Parameter | Value | Description |
|-----------|-------|-------------|
| `MIN-VOTING-REPUTATION` | 500 | Minimum reputation to join DAO |
| `VOTING-PERIOD` | 1008 blocks | ~1 week voting duration |
| `QUORUM-THRESHOLD` | 60% | Required participation rate |
| `APPROVAL-THRESHOLD` | 50%+ | Required approval rate |

## Proposal Types

1. **Identity Verification** (`u1`): Verify a user's identity and upgrade verification level
2. **Reputation Adjustment** (`u2`): Increase or decrease a user's reputation score
3. **Governance Changes** (`u3`): Modify DAO parameters or rules

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `ERR-NOT-AUTHORIZED` | Insufficient permissions |
| u101 | `ERR-PROPOSAL-NOT-FOUND` | Invalid proposal ID |
| u102 | `ERR-ALREADY-VOTED` | User already voted on proposal |
| u103 | `ERR-VOTING-CLOSED` | Voting period has ended |
| u104 | `ERR-INSUFFICIENT-REPUTATION` | Below minimum reputation threshold |
| u105 | `ERR-IDENTITY-NOT-FOUND` | Identity does not exist |

## Usage Examples

### Creating an Identity
```clarity
;; Create a new decentralized identity
(contract-call? .dao-identity create-identity "did:stacks:mainnet:SP1234...")
```

### Joining the DAO
```clarity
;; Join governance (requires 500+ reputation)
(contract-call? .dao-identity join-dao)
```

### Proposing Identity Verification
```clarity
;; Propose to verify someone's identity
(contract-call? .dao-identity create-proposal 
    u1 
    'SP5678... 
    "Verify Alice's professional credentials"
    none 
    (some u2))
```

### Voting on Proposals
```clarity
;; Vote 'yes' on proposal #5
(contract-call? .dao-identity vote u5 true)
```

## Security Considerations

- **Reputation attacks**: Malicious actors cannot easily game the reputation system due to DAO oversight
- **Voting manipulation**: Time-bound voting and quorum requirements prevent rushed decisions
- **Identity spoofing**: Multi-level verification provides graduated trust levels
- **Sybil resistance**: Reputation requirements for DAO membership limit fake accounts

## Development Setup

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) for local development
- Stacks testnet account for deployment testing

### Local Testing
```bash
# Initialize Clarinet project
clarinet new dao-identity-project
cd dao-identity-project

# Add the contract
# Copy the contract code to contracts/dao-identity.clar

# Run tests
clarinet test

# Check contract syntax
clarinet check
```

## Deployment

### Testnet Deployment
```bash
# Deploy to testnet
clarinet deploy --testnet

# Verify deployment
clarinet console --testnet
```

### Mainnet Deployment
```bash
# Deploy to mainnet (ensure thorough testing first)
clarinet deploy --mainnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Add comprehensive tests
4. Submit a pull request with detailed description

## License

MIT License - see LICENSE file for details

## Roadmap

- [ ] Integration with existing DID standards (W3C DID)
- [ ] Multi-signature proposal creation for high-impact changes  
- [ ] Reputation decay mechanism for inactive users
- [ ] Cross-chain identity bridging
- [ ] Web interface for easier DAO participation
- [ ] Advanced voting mechanisms (quadratic voting, delegated voting)

## Support

For questions, issues, or contributions:
- Open an issue on GitHub
- Join our community Discord
- Check the documentation wiki

---

*Built with ❤️ on Stacks blockchain*