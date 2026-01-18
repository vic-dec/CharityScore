# CharityScore

A comprehensive charity reputation scoring system built on the Stacks blockchain using Clarity smart contracts. CharityScore measures transparency, fund utilization efficiency, and impact delivery through third-party auditor integration with immutable scoring locks.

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

CharityScore provides a decentralized, transparent mechanism for evaluating and tracking charity organizations' performance. The system enables registered third-party auditors to submit scores across three key metrics, which are then combined into an overall reputation score. Once finalized, scores can be locked to prevent manipulation, ensuring accountability and trust.

### Problem Statement

Traditional charity evaluation systems suffer from:
- Centralized control and potential bias
- Lack of transparency in scoring methodologies
- Susceptibility to score manipulation
- No immutable audit trail

### Solution

CharityScore addresses these issues by:
- Decentralizing auditor participation
- Recording all scores on-chain with full transparency
- Implementing period-based score locking
- Maintaining immutable audit records

## Features

### Core Functionality

- **Multi-Metric Scoring**: Evaluates charities across three dimensions:
  - Transparency Score (30% weight): Disclosure and reporting quality
  - Fund Utilization Score (35% weight): Efficiency of fund usage
  - Impact Score (35% weight): Actual outcome delivery

- **Third-Party Auditor System**: Registered auditors can submit independent evaluations with hash-linked notes for off-chain documentation.

- **Score Locking Mechanism**: Prevents score manipulation by allowing auditors to lock scores for specific periods, creating immutable finalized records.

- **Wallet-Based Lookup**: Charities can be queried by their wallet address for easy integration with other dApps.

### Administrative Features

- Charity registration and deactivation
- Auditor registration, activation, and deactivation
- Audit count tracking for both charities and auditors

### Data Integrity

- All scores validated within 0-100 bounds
- Period validation prevents future-dated audits
- Locked scores cannot be modified
- Complete audit trail with timestamps

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Smart Contract Language | Clarity |
| Contract Version | 1.0.0 |
| Score Range | 0-100 |
| Name Field Length | 64 ASCII characters |
| Notes Hash | 32-byte buffer |

### Score Weighting Formula

```
Overall Score = (Transparency * 30 + Fund Utilization * 35 + Impact * 35) / 100
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-CHARITY-NOT-FOUND | Specified charity does not exist |
| u102 | ERR-CHARITY-ALREADY-EXISTS | Charity wallet already registered |
| u103 | ERR-SCORE-LOCKED | Score for period is already locked |
| u104 | ERR-INVALID-SCORE | Score outside valid range (0-100) |
| u105 | ERR-AUDITOR-NOT-REGISTERED | Auditor not found in registry |
| u106 | ERR-AUDITOR-ALREADY-EXISTS | Auditor already registered |
| u107 | ERR-CANNOT-LOCK-UNSCORED | Cannot lock score for unaudited charity |
| u108 | ERR-INVALID-PERIOD | Period is in the future |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- Node.js v16 or higher (for testing)
- Stacks wallet for deployment

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/CharityScore.git
cd CharityScore
```

2. Install dependencies:
```bash
cd CharityScore_contract
npm install
```

3. Verify the installation:
```bash
clarinet check
```

### Running Tests

Execute the test suite using Vitest:

```bash
npm test
```

Or run tests in watch mode:

```bash
npm run test:watch
```

### Local Development Console

Launch the Clarinet console for interactive development:

```bash
clarinet console
```

## Usage Examples

### Registering a Charity (Admin)

```clarity
;; Register a new charity organization
(contract-call? .CharityScore register-charity
    "Red Cross Foundation"
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (ok u1) - the charity ID
```

### Registering an Auditor (Admin)

```clarity
;; Register a third-party auditor
(contract-call? .CharityScore register-auditor
    'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG
    "Independent Audit Corp")
;; Returns: (ok true)
```

### Submitting an Audit (Auditor)

```clarity
;; Submit audit scores for a charity
(contract-call? .CharityScore submit-audit
    u1                                              ;; charity-id
    u100000                                         ;; period (block height)
    u85                                             ;; transparency score
    u90                                             ;; fund utilization score
    u78                                             ;; impact score
    0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef)  ;; notes hash
;; Returns: (ok u84) - the calculated overall score
```

### Locking a Score (Auditor)

```clarity
;; Lock scores for a specific period to prevent changes
(contract-call? .CharityScore lock-score u1 u100000)
;; Returns: (ok true)
```

### Querying Charity Information

```clarity
;; Get charity details
(contract-call? .CharityScore get-charity u1)
;; Returns: (some { name: "Red Cross Foundation", wallet: ..., registered-at: ..., is-active: true })

;; Get charity scores
(contract-call? .CharityScore get-charity-scores u1)
;; Returns: (some { transparency-score: u85, fund-utilization-score: u90, impact-score: u78, overall-score: u84, ... })

;; Get only the overall score
(contract-call? .CharityScore get-overall-score u1)
;; Returns: (some u84)

;; Look up charity by wallet address
(contract-call? .CharityScore get-charity-id-by-wallet 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
;; Returns: (some { charity-id: u1 })
```

### Checking Lock Status

```clarity
;; Check if a period is locked
(contract-call? .CharityScore is-period-locked u1 u100000)
;; Returns: true or false

;; Get full lock details
(contract-call? .CharityScore get-score-lock u1 u100000)
;; Returns: (some { is-locked: true, locked-at: ..., locked-by: ..., final-score: u84 })
```

### Score Calculation Helper

```clarity
;; Calculate a potential score before submitting
(contract-call? .CharityScore calculate-score u85 u90 u78)
;; Returns: (some u84)
```

## Contract Functions

### Administrative Functions (Owner Only)

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-charity` | `name: string-ascii(64)`, `wallet: principal` | Register a new charity organization |
| `register-auditor` | `auditor: principal`, `name: string-ascii(64)` | Register a new third-party auditor |
| `deactivate-auditor` | `auditor: principal` | Deactivate an existing auditor |
| `reactivate-auditor` | `auditor: principal` | Reactivate a deactivated auditor |
| `deactivate-charity` | `charity-id: uint` | Deactivate a charity organization |

### Auditor Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `submit-audit` | `charity-id: uint`, `period: uint`, `transparency: uint`, `fund-utilization: uint`, `impact: uint`, `notes-hash: buff(32)` | Submit audit scores for a charity |
| `lock-score` | `charity-id: uint`, `period: uint` | Lock scores for a period to prevent changes |

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-charity` | `charity-id: uint` | `optional tuple` | Get charity information |
| `get-charity-id-by-wallet` | `wallet: principal` | `optional tuple` | Look up charity ID by wallet |
| `get-charity-scores` | `charity-id: uint` | `optional tuple` | Get all charity scores |
| `get-overall-score` | `charity-id: uint` | `optional uint` | Get only the overall score |
| `get-auditor` | `auditor: principal` | `optional tuple` | Get auditor information |
| `is-auditor-active` | `auditor: principal` | `bool` | Check if auditor is active |
| `get-audit-record` | `charity-id: uint`, `auditor: principal`, `period: uint` | `optional tuple` | Get specific audit record |
| `get-score-lock` | `charity-id: uint`, `period: uint` | `optional tuple` | Get lock details for period |
| `is-period-locked` | `charity-id: uint`, `period: uint` | `bool` | Check if period is locked |
| `get-total-charities` | none | `uint` | Get total registered charities |
| `get-total-auditors` | none | `uint` | Get total registered auditors |
| `get-contract-owner` | none | `principal` | Get contract owner address |
| `calculate-score` | `transparency: uint`, `fund-utilization: uint`, `impact: uint` | `optional uint` | Calculate overall score |

## Deployment Guide

### Testnet Deployment

1. Configure your deployment settings in `settings/Devnet.toml` or `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments apply --testnet
```

3. Verify deployment:
```bash
clarinet deployments check --testnet
```

### Mainnet Deployment

1. Update `settings/Mainnet.toml` with production values

2. Ensure sufficient STX for deployment fees

3. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Steps

1. **Register Initial Auditors**: As the contract owner, register trusted third-party auditors
2. **Register Charities**: Add charity organizations to the system
3. **Verify Access Controls**: Confirm only authorized addresses can perform admin functions
4. **Monitor Initial Audits**: Review the first audit submissions for accuracy

### Integration

To integrate CharityScore with your dApp:

```javascript
// Example using @stacks/transactions
import { callReadOnlyFunction, cvToJSON } from '@stacks/transactions';

const getCharityScore = async (charityId) => {
  const result = await callReadOnlyFunction({
    contractAddress: 'YOUR_CONTRACT_ADDRESS',
    contractName: 'CharityScore',
    functionName: 'get-overall-score',
    functionArgs: [uintCV(charityId)],
    network: 'mainnet',
    senderAddress: 'YOUR_ADDRESS',
  });
  return cvToJSON(result);
};
```

## Security Notes

### Access Control

- **Contract Owner**: Only the deploying address can register charities and auditors, and manage their active status
- **Auditors**: Only registered, active auditors can submit scores and lock periods
- **Public**: Anyone can read charity scores and audit records

### Score Integrity

- All scores are validated to be within 0-100 bounds before acceptance
- Periods cannot be in the future (must be <= current block height)
- Once locked, scores for a period cannot be modified
- Each audit record is uniquely identified by charity-id, auditor, and period

### Best Practices

1. **Auditor Vetting**: Carefully vet auditors before registration to maintain scoring integrity
2. **Regular Monitoring**: Monitor audit submissions for anomalies
3. **Period Management**: Establish clear policies for when to lock scoring periods
4. **Off-Chain Verification**: Use the notes-hash field to link to detailed off-chain audit reports
5. **Multi-Auditor Coverage**: Encourage multiple auditors to evaluate each charity for balanced assessments

### Known Limitations

- Score aggregation uses the latest audit rather than averaging multiple audits
- No built-in dispute resolution mechanism
- Deactivated charities/auditors retain historical records but cannot participate
- Contract owner cannot be changed after deployment

### Audit Recommendations

Before mainnet deployment:
- Conduct a professional smart contract audit
- Perform thorough testnet testing with realistic scenarios
- Establish incident response procedures
- Document auditor onboarding and offboarding processes

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue on the project repository.
