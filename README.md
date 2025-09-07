# External API Data Integration

A Clarity smart contract system for secure integration and validation of external API data sources on the Stacks blockchain.

## Overview

This project provides a decentralized solution for integrating external API data into blockchain applications through smart contracts. The system consists of two core components:

- **API Oracle Contract**: Manages external data feeds, validates sources, and provides price/data feeds
- **Data Validator Contract**: Implements consensus mechanisms and data quality validation

## Problem Domain

Blockchain applications often require real-world data (prices, weather, market data) that exists outside the blockchain. Traditional oracles are centralized and present single points of failure. This system provides:

- Decentralized data sourcing
- Multi-source validation
- Tamper-resistant data feeds
- Transparent pricing mechanisms

## Architecture

### System Components

1. **API Oracle (`api-oracle.clar`)**
   - External data source management
   - Price feed aggregation
   - Data source reputation tracking
   - Configurable update intervals

2. **Data Validator (`data-validator.clar`)**
   - Consensus mechanism for data validation
   - Quality scoring algorithms
   - Dispute resolution system
   - Historical data integrity checks

### Data Flow

```
External APIs → API Oracle → Data Validation → Consumer Contracts
```

## Features

- **Multi-Source Aggregation**: Combines data from multiple external sources
- **Consensus Validation**: Requires multiple validators to confirm data accuracy
- **Economic Incentives**: Rewards accurate data providers, penalizes bad actors
- **Historical Tracking**: Maintains audit trails of all data updates
- **Access Control**: Configurable permissions for data consumers

## Technical Requirements

- **Stacks Blockchain**: Deployed on Stacks mainnet/testnet
- **Clarinet**: Development and testing framework
- **Node.js**: For testing and integration scripts

## Development Setup

### Prerequisites

```bash
# Install Clarinet
curl --proto '=https' --tlsv1.2 -sSf https://install.clarinet.xyz | sh

# Install Node.js dependencies
npm install
```

### Project Structure

```
external-api-data-integration/
├── contracts/
│   ├── api-oracle.clar
│   └── data-validator.clar
├── tests/
│   ├── api-oracle_test.ts
│   └── data-validator_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
└── Clarinet.toml
```

## Testing

### Unit Tests

```bash
# Run all contract tests
clarinet test

# Run specific contract tests
clarinet test --filter api-oracle
clarinet test --filter data-validator
```

### Integration Tests

```bash
# Validate contract syntax
clarinet check

# Local deployment simulation
clarinet integrate
```

## Deployment

### Testnet Deployment

```bash
# Deploy to Stacks testnet
clarinet publish --testnet

# Verify deployment
clarinet console --testnet
```

### Mainnet Deployment

```bash
# Deploy to Stacks mainnet
clarinet publish --mainnet
```

## Usage Examples

### Oracle Data Request

```clarity
;; Request price data from oracle
(contract-call? .api-oracle get-price-feed "BTC-USD")

;; Validate data through consensus
(contract-call? .data-validator validate-data data-hash validator-list)
```

### Integration with Consumer Contracts

```clarity
;; Use oracle data in your contract
(define-public (execute-trade (amount uint))
  (let ((btc-price (unwrap! (contract-call? .api-oracle get-price-feed "BTC-USD") (err u1))))
    ;; Execute trade logic using validated price data
    (ok btc-price)))
```

## Configuration

### Oracle Parameters

- **Update Frequency**: Configurable data update intervals
- **Minimum Sources**: Required number of data sources for consensus
- **Validation Threshold**: Minimum validator agreement percentage
- **Economic Parameters**: Staking requirements and reward rates

### Network Settings

Configure network-specific parameters in the settings files:
- `Devnet.toml`: Local development
- `Testnet.toml`: Stacks testnet
- `Mainnet.toml`: Stacks mainnet production

## Security Considerations

- **Data Source Validation**: All external sources must be whitelisted
- **Economic Security**: Validators stake STX tokens to participate
- **Dispute Mechanisms**: On-chain governance for resolving conflicts
- **Rate Limiting**: Protection against spam and manipulation

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write comprehensive tests
4. Submit pull request with detailed description

## License

This project is open source and available under the [MIT License](LICENSE).

## Support

For technical support and questions:
- Documentation: [Stacks Documentation](https://docs.stacks.co/)
- Community: [Stacks Discord](https://discord.gg/stacks)
- Issues: GitHub Issues tab

## Roadmap

- [ ] Multi-chain oracle support
- [ ] Advanced consensus algorithms
- [ ] GUI for oracle management
- [ ] Integration with major DeFi protocols
- [ ] Enhanced economic security models
