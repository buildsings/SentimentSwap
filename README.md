# SentimentSwap

Collective mood oracle transforming aggregate sentiment intelligence into tradeable synthetic derivatives reflecting behavioral momentum and market psychology indicators.

## Overview

SentimentSwap is a decentralized sentiment oracle and derivatives trading platform built on the Stacks blockchain using Clarity smart contracts. The protocol enables participants to contribute sentiment data as oracles and trade synthetic tokens based on market psychology indicators.

## Features

### Decentralized Sentiment Oracle
- Stake-based oracle registration system requiring 1 STX minimum stake
- Reputation tracking for oracles based on submission accuracy
- Epoch-based sentiment aggregation (~24 hours per epoch)
- Consensus mechanism requiring minimum 3 oracle submissions

### Synthetic Derivative Tokens
- **Bull Tokens**: Profit when aggregate sentiment increases
- **Bear Tokens**: Profit when aggregate sentiment decreases
- Dynamic pricing based on current sentiment deviation from neutral
- Position tracking with entry sentiment and epoch recording

### Market Psychology Indicators
- Real-time sentiment score (0-100 scale)
- Momentum indicator tracking sentiment velocity (-100 to +100)
- Fear/Greed index derived from aggregate readings
- Bull/Bear volume ratio analytics

## Technical Specifications

| Parameter | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity (Version 3) |
| Epoch Length | 144 blocks (~24 hours) |
| Min Oracles for Consensus | 3 |
| Oracle Stake Required | 1,000,000 microSTX (1 STX) |
| Base Token Price | 100,000 microSTX (0.1 STX) |
| Sentiment Range | 0-100 |
| Neutral Sentiment | 50 |

### Token Definitions

```clarity
(define-fungible-token sentiment-bull-token)
(define-fungible-token sentiment-bear-token)
```

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-INVALID-SENTIMENT | Sentiment value out of valid range |
| u102 | ERR-INSUFFICIENT-BALANCE | Insufficient token or STX balance |
| u103 | ERR-ORACLE-LOCKED | Oracle submissions are temporarily locked |
| u104 | ERR-INVALID-AMOUNT | Invalid token amount specified |
| u105 | ERR-EPOCH-NOT-ENDED | Epoch has not completed yet |
| u106 | ERR-ALREADY-SUBMITTED | Oracle already submitted for current epoch |
| u107 | ERR-NO-POSITION | User has no active position |
| u108 | ERR-EPOCH-ENDED | Epoch has already ended |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (latest version)
- [Stacks CLI](https://github.com/hirosystems/stacks.js) (optional, for deployment)
- Node.js 16+ (for testing utilities)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/SentimentSwap.git
cd SentimentSwap
```

2. Navigate to the contract directory:
```bash
cd SentimentSwap_contract
```

3. Install dependencies and check the contract:
```bash
clarinet check
```

4. Run the interactive console:
```bash
clarinet console
```

## Usage Examples

### Oracle Operations

#### Register as an Oracle
```clarity
;; Stake 1 STX to become a registered oracle
(contract-call? .SentimentSwap register-oracle)
```

#### Submit Sentiment Reading
```clarity
;; Submit sentiment value (0-100 scale)
;; 0 = extremely bearish, 50 = neutral, 100 = extremely bullish
(contract-call? .SentimentSwap submit-sentiment u65)
```

#### Finalize Epoch
```clarity
;; Finalize the current epoch after epoch length has passed
;; Requires minimum oracle submissions for consensus
(contract-call? .SentimentSwap finalize-epoch)
```

#### Withdraw Oracle Stake
```clarity
;; Withdraw stake (penalty applied if reputation < 50)
(contract-call? .SentimentSwap withdraw-oracle-stake)
```

### Trading Operations

#### Buy Bull Tokens
```clarity
;; Purchase bull tokens (profit when sentiment rises)
(contract-call? .SentimentSwap buy-bull-tokens u100)
```

#### Buy Bear Tokens
```clarity
;; Purchase bear tokens (profit when sentiment falls)
(contract-call? .SentimentSwap buy-bear-tokens u100)
```

#### Redeem Tokens
```clarity
;; Redeem bull tokens for STX based on sentiment performance
(contract-call? .SentimentSwap redeem-bull-tokens u50)

;; Redeem bear tokens for STX based on sentiment performance
(contract-call? .SentimentSwap redeem-bear-tokens u50)
```

### Query Functions

#### Get Current Sentiment
```clarity
(contract-call? .SentimentSwap get-current-sentiment)
;; Returns: { sentiment: uint, momentum: uint, epoch: uint }
```

#### Get Market Psychology
```clarity
(contract-call? .SentimentSwap get-market-psychology)
;; Returns: { sentiment, momentum, fear-greed-index, bull-bear-ratio, market-direction, total-volume }
```

#### Get Token Prices
```clarity
(contract-call? .SentimentSwap get-token-prices)
;; Returns: { bull-price: uint, bear-price: uint }
```

#### Get User Position
```clarity
(contract-call? .SentimentSwap get-user-position 'SP123...)
;; Returns: { bull-tokens, bear-tokens, entry-sentiment, entry-epoch }
```

#### Estimate Payout
```clarity
;; Estimate bull token payout
(contract-call? .SentimentSwap estimate-bull-payout 'SP123... u100)

;; Estimate bear token payout
(contract-call? .SentimentSwap estimate-bear-payout 'SP123... u100)
```

## Contract Functions Documentation

### Public Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-oracle` | None | Register as an oracle by staking required STX amount |
| `submit-sentiment` | `sentiment: uint` | Submit sentiment reading (0-100) for current epoch |
| `finalize-epoch` | None | Finalize epoch and calculate aggregate sentiment |
| `buy-bull-tokens` | `amount: uint` | Purchase bull derivative tokens |
| `buy-bear-tokens` | `amount: uint` | Purchase bear derivative tokens |
| `redeem-bull-tokens` | `amount: uint` | Redeem bull tokens for STX payout |
| `redeem-bear-tokens` | `amount: uint` | Redeem bear tokens for STX payout |
| `withdraw-oracle-stake` | None | Withdraw oracle stake (may include penalty) |
| `set-oracle-lock` | `locked: bool` | Admin: Lock/unlock oracle submissions |
| `transfer-ownership` | `new-owner: principal` | Admin: Transfer contract ownership |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-current-sentiment` | None | Current sentiment, momentum, and epoch |
| `get-market-psychology` | None | Comprehensive market psychology indicators |
| `get-oracle-info` | `oracle: principal` | Oracle stake, reputation, submissions, accuracy |
| `get-user-position` | `user: principal` | User's token positions and entry data |
| `get-token-balances` | `user: principal` | User's bull and bear token balances |
| `get-token-prices` | None | Current dynamic prices for both tokens |
| `get-epoch-info` | None | Current epoch details and status |
| `get-epoch-data` | `epoch: uint` | Historical data for specific epoch |
| `estimate-bull-payout` | `user: principal, amount: uint` | Estimated payout for bull redemption |
| `estimate-bear-payout` | `user: principal, amount: uint` | Estimated payout for bear redemption |
| `get-config` | None | Contract configuration parameters |

## Deployment Guide

### Local Development

1. Start the Clarinet console:
```bash
cd SentimentSwap_contract
clarinet console
```

2. Test contract deployment in console:
```clarity
(contract-call? .SentimentSwap get-config)
```

### Testnet Deployment

1. Configure your deployment settings in `Clarinet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --testnet
```

3. Deploy to testnet:
```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Ensure thorough testing has been completed on testnet

2. Generate mainnet deployment:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Deploy to mainnet:
```bash
clarinet deployments apply --mainnet
```

## Architecture

### Data Storage

**Maps:**
- `oracles`: Stores oracle registration data (stake, reputation, submissions, accuracy)
- `oracle-submissions`: Tracks per-epoch sentiment submissions by oracle
- `user-positions`: Records user derivative positions and entry points
- `epoch-sentiment`: Historical sentiment data per epoch

**Variables:**
- `current-sentiment`: Latest aggregated sentiment value
- `sentiment-momentum`: Directional momentum indicator
- `current-epoch`: Current epoch counter
- `oracle-locked`: Administrative lock state

### Pricing Mechanism

Token prices are dynamically calculated based on sentiment deviation from neutral (50):

- Bull tokens become more expensive when sentiment is bullish (>50)
- Bear tokens become more expensive when sentiment is bearish (<50)
- Price multiplier: `base_price * (100 + deviation * 2) / 100`

### Payout Calculation

Redemption payouts are based on sentiment change from entry:

- Bull tokens: Profit increases with sentiment rise from entry point
- Bear tokens: Profit increases with sentiment fall from entry point
- Multiplier: `100 + (sentiment_change * 2)%`

## Security Notes

### Access Control
- Admin functions restricted to contract owner only
- Oracle operations require valid stake registration
- Epoch finalization requires minimum oracle consensus

### Economic Security
- Oracle stake requirement prevents spam submissions
- Reputation-based penalty on stake withdrawal discourages malicious behavior
- Minimum consensus threshold ensures data reliability

### Considerations
- Oracle collusion risk: Multiple oracles could coordinate submissions
- Price manipulation: Large positions could influence market psychology metrics
- Epoch timing: Block-based epochs may have variance in actual time duration

### Best Practices
- Verify oracle reputation before trusting sentiment data
- Monitor bull/bear volume ratios for unusual activity
- Use `estimate-*-payout` functions before redemption to verify expected returns
- Keep track of epoch timing using `get-epoch-info`

## Testing

Run contract checks:
```bash
clarinet check
```

Run test suite (if available):
```bash
clarinet test
```

## License

This project is open source. See LICENSE file for details.

## Contributing

Contributions are welcome. Please ensure all changes pass `clarinet check` before submitting pull requests.
