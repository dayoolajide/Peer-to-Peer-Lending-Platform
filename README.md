Peer-to-Peer Lending Platform Smart Contract

A robust Clarity smart contract implementing a decentralized peer-to-peer lending platform on the Stacks blockchain. This contract enables secure lending and borrowing with collateral protection, automated interest calculations, and default handling mechanisms.

## Features

### Core Functionality

- **Loan Creation**: Borrowers can create loan requests with specified terms and collateral
- **Loan Funding**: Lenders can fund available loans from their account balance
- **Flexible Repayment**: Support for partial and full loan repayments with automatic interest calculation
- **Collateral Management**: Automatic collateral handling with liquidation for defaulted loans
- **User Balance System**: Internal balance management with deposit/withdraw functionality


### Security & Validation

- Comprehensive input validation and sanitization
- Protection against overflow attacks and malicious inputs
- Collateral-backed loans with automatic liquidation
- Platform fee system for sustainable operations
- Access control for sensitive operations


## Contract Structure

### Data Maps

- `loans`: Stores loan details including borrower, lender, amounts, and status
- `user-balances`: Tracks user account balances within the contract
- `loan-repayments`: Records repayment history and progress


### Key Functions

#### User Management

- `deposit(amount)`: Add STX to user's contract balance
- `withdraw(amount)`: Withdraw STX from contract balance
- `get-user-balance(user)`: Check user's current balance


#### Loan Operations

- `create-loan(amount, interest-rate, duration, collateral)`: Create new loan request
- `fund-loan(loan-id)`: Fund an available loan
- `repay-loan(loan-id, amount)`: Make loan repayment
- `liquidate-loan(loan-id)`: Liquidate expired/defaulted loan


#### Read-Only Functions

- `get-loan(loan-id)`: Retrieve loan details
- `calculate-total-repayment(loan-id)`: Calculate total amount owed
- `is-loan-expired(loan-id)`: Check if loan has expired


## Usage Example

```plaintext
;; 1. Deposit funds
(contract-call? .lending-platform deposit u1000000) ;; 1 STX

;; 2. Create a loan (1 STX, 10% annual rate, 1000 blocks, 0.5 STX collateral)
(contract-call? .lending-platform create-loan u1000000 u1000 u1000 u500000)

;; 3. Fund the loan (as lender)
(contract-call? .lending-platform fund-loan u1)

;; 4. Repay the loan (as borrower)
(contract-call? .lending-platform repay-loan u1 u1050000) ;; Principal + interest
```

## Interest Calculation

The contract uses simple interest calculation:

```plaintext
Interest = (Principal × Annual Rate × Duration in Blocks) / (10000 × 52560)
```

- Annual rates are in basis points (1000 = 10%)
- Assumes ~52,560 blocks per year
- Maximum interest rate capped at 50% annually


## Error Codes

| Code | Error | Description
|-----|-----|-----
| u100 | ERR-NOT-AUTHORIZED | Caller lacks permission
| u101 | ERR-LOAN-NOT-FOUND | Invalid loan ID
| u102 | ERR-LOAN-ALREADY-FUNDED | Loan already has lender
| u103 | ERR-LOAN-NOT-FUNDED | Loan not yet funded
| u104 | ERR-INSUFFICIENT-FUNDS | Insufficient balance
| u105 | ERR-LOAN-EXPIRED | Loan past due date
| u106 | ERR-INVALID-AMOUNT | Invalid input amount
| u107 | ERR-LOAN-DEFAULTED | Loan marked as defaulted


## Security Considerations

- **Collateral Protection**: All loans require collateral to protect lenders
- **Input Validation**: Comprehensive validation prevents malicious inputs
- **Access Controls**: Function-level permissions protect sensitive operations
- **Overflow Protection**: Safe arithmetic prevents integer overflow attacks
- **Liquidation Mechanism**: Automatic collateral seizure for expired loans


## Deployment

1. Deploy the contract to Stacks blockchain
2. Set appropriate platform fee (default: 2.5%)
3. Users must deposit STX before participating
4. Monitor loan activities and platform performance


## Platform Economics

- **Platform Fee**: 2.5% of all repayments (adjustable by contract owner)
- **Maximum Interest Rate**: 50% annually
- **Collateral Requirement**: Mandatory for all loans
- **Fee Cap**: Platform fee cannot exceed 10%


This contract provides a secure, decentralized foundation for peer-to-peer lending with robust protections for both borrowers and lenders while maintaining platform sustainability through fee collection.