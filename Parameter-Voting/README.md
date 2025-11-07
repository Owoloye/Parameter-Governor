# Blockchain Selection Governance Contract

A robust smart contract for proposing and voting on blockchain parameter changes, built on the Stacks blockchain using Clarity.

## Overview

This governance contract enables decentralized decision-making for blockchain parameter modifications through a proposal and voting system. Token holders can create proposals, cast weighted votes, delegate voting power, and execute approved changes.

## Features

- **Proposal Creation**: Token holders can submit proposals to modify blockchain parameters
- **Weighted Voting**: Voting power based on token holdings
- **Vote Delegation**: Users can delegate their voting power to trusted representatives
- **Quorum Requirements**: Proposals must meet minimum participation thresholds
- **Automated Execution**: Approved proposals automatically update blockchain parameters
- **Configurable Governance**: Adjustable voting duration, quorum, and proposal thresholds
- **Comprehensive Validation**: Input validation for all parameters and proposals

## Contract Structure

### Constants

- `contract-owner`: The address of the contract deployer with administrative privileges
- Error codes ranging from `ERR-NOT-AUTHORIZED (u100)` to `ERR-INVALID-THRESHOLD (u111)`

### Data Variables

- `proposal-count`: Tracks the total number of proposals created
- `voting-duration`: Duration of voting period in blocks (default: 1440 blocks, approximately 10 days)
- `quorum-threshold`: Minimum percentage of votes required (default: 51%)
- `proposal-threshold`: Minimum voting power required to create a proposal (default: 100 tokens)

### Data Maps

- `proposals`: Stores proposal details including metadata, voting results, and execution status
- `votes`: Records individual votes with weight for each proposal
- `voting-power`: Maps principals to their voting power
- `delegations`: Tracks voting power delegations between principals
- `blockchain-parameters`: Stores approved blockchain parameter values

## Functions

### Read-Only Functions

#### `get-proposal`
```clarity
(get-proposal (proposal-id uint))
```
Retrieves complete proposal information by ID.

#### `get-vote`
```clarity
(get-vote (proposal-id uint) (voter principal))
```
Returns voting record for a specific voter on a proposal.

#### `get-voting-power`
```clarity
(get-voting-power (account principal))
```
Returns the total voting power registered for an account.

#### `get-delegation`
```clarity
(get-delegation (delegator principal))
```
Returns delegation information for a principal.

#### `get-parameter`
```clarity
(get-parameter (param-name (string-ascii 64)))
```
Retrieves the current value of a blockchain parameter.

#### `get-proposal-count`
```clarity
(get-proposal-count)
```
Returns the total number of proposals created.

#### `get-voting-duration`
```clarity
(get-voting-duration)
```
Returns the current voting duration in blocks.

#### `get-quorum-threshold`
```clarity
(get-quorum-threshold)
```
Returns the current quorum threshold percentage.

#### `get-proposal-threshold`
```clarity
(get-proposal-threshold)
```
Returns the minimum voting power required to create proposals.

#### `calculate-proposal-status`
```clarity
(calculate-proposal-status (proposal-id uint))
```
Calculates comprehensive status information for a proposal including voting statistics, activity status, and quorum achievement.

#### `get-effective-voting-power`
```clarity
(get-effective-voting-power (voter principal))
```
Returns the actual voting power available to a voter after accounting for delegations.

### Public Functions

#### `register-voting-power`
```clarity
(register-voting-power (amount uint))
```
Registers voting power for the transaction sender. Amount must be greater than zero.

#### `delegate-voting-power`
```clarity
(delegate-voting-power (delegate principal) (amount uint))
```
Delegates a specified amount of voting power to another principal. Cannot delegate to self or exceed available voting power.

#### `revoke-delegation`
```clarity
(revoke-delegation)
```
Removes any existing delegation for the transaction sender.

#### `create-proposal`
```clarity
(create-proposal 
    (title (string-ascii 256))
    (description (string-utf8 1024))
    (parameter-name (string-ascii 64))
    (parameter-value (string-ascii 256))
)
```
Creates a new governance proposal. Requires minimum voting power threshold and validates all input parameters.

**Requirements**:
- Caller must have voting power greater than or equal to `proposal-threshold`
- Title must be 1-256 characters
- Description must be 1-1024 characters
- Parameter name must be 1-64 characters
- Parameter value must be 1-256 characters

**Returns**: New proposal ID

#### `cast-vote`
```clarity
(cast-vote (proposal-id uint) (vote-for bool))
```
Casts a vote on an active proposal. Vote weight is based on effective voting power.

**Requirements**:
- Proposal must be active (between start-block and end-block)
- Voter must not have already voted on this proposal
- Voter must have voting power greater than zero

**Parameters**:
- `proposal-id`: ID of the proposal to vote on
- `vote-for`: true for yes, false for no

#### `execute-proposal`
```clarity
(execute-proposal (proposal-id uint))
```
Executes a proposal after the voting period ends, if quorum is met.

**Requirements**:
- Proposal voting period must be ended
- Proposal must not already be executed
- Total votes must meet quorum threshold

**Effects**:
- If proposal passes (more votes for than against), updates the blockchain parameter
- Marks proposal as executed regardless of pass/fail
- Records pass/fail status

#### `set-voting-duration`
```clarity
(set-voting-duration (new-duration uint))
```
Updates the voting duration. Only callable by contract owner.

**Requirements**:
- Caller must be contract owner
- Duration must be between 1 and 10,000 blocks

#### `set-quorum-threshold`
```clarity
(set-quorum-threshold (new-threshold uint))
```
Updates the quorum threshold percentage. Only callable by contract owner.

**Requirements**:
- Caller must be contract owner
- Threshold must be between 1 and 100

#### `set-proposal-threshold`
```clarity
(set-proposal-threshold (new-threshold uint))
```
Updates the minimum voting power required to create proposals. Only callable by contract owner.

**Requirements**:
- Caller must be contract owner
- Threshold must be greater than zero

#### `initialize-parameter`
```clarity
(initialize-parameter (param-name (string-ascii 64)) (param-value (string-ascii 256)))
```
Initializes or updates a blockchain parameter. Only callable by contract owner.

**Requirements**:
- Caller must be contract owner
- Parameter name must be 1-64 characters
- Parameter value must be 1-256 characters