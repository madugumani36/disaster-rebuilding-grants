
A blockchain-based platform for managing disaster recovery funds with progressive disbursement tied to verified rebuilding milestones.

## Overview

This smart contract system enables transparent, accountable distribution of disaster rebuilding grants. Funds are released incrementally as construction progress is validated by authorized inspectors, ensuring accountability and preventing misuse of recovery resources.

## Core Functionality

### Grant Pool Management
- Contract owner deposits STX tokens into a centralized grant pool
- Pool tracks available balance and cumulative deposits
- All approved grants draw from this shared pool

### Application Process
Disaster victims apply for rebuilding assistance by submitting:
- Geographic location of damaged property
- Type of disaster (hurricane, earthquake, flood, etc.)
- Requested grant amount
- Detailed description of rebuilding needs

Applications enter pending status until administrative review.

### Project Approval & Stage Setup
Contract owner reviews applications and approves qualified projects. Upon approval, the system divides each grant into six mandatory rebuilding phases:

1. **Foundation** - Site preparation and structural base
2. **Structure** - Frame, walls, and primary construction
3. **Roofing** - Weather protection and exterior completion
4. **Utilities** - Electrical, plumbing, and HVAC systems
5. **Finishing** - Interior work and final touches
6. **Inspection** - Final safety and compliance verification

Each stage receives a percentage allocation of the total grant amount, configurable per project.

### Validator Network
Authorized validators (construction inspectors, engineers, disaster recovery specialists) are registered by the contract owner. Each validator:
- Receives assignment to specific projects
- Reviews completion evidence submitted by applicants
- Casts approval or rejection votes on stage milestones
- Builds reputation through validation history

### Progress Verification Workflow

1. **Evidence Submission**: Applicant submits photo documentation, contractor invoices, or other proof of stage completion
2. **Validator Review**: Assigned validators examine evidence and vote (approved/rejected with notes)
3. **Threshold Requirement**: Stage requires minimum validator approvals (default: 3 validators)
4. **Fund Disbursement**: Once approval threshold is met, contract owner triggers fund release for that stage
5. **Progression**: Project advances to next stage, repeating the cycle

### Fund Release
After stage approval, the contract:
- Transfers allocated STX amount from grant pool to applicant
- Records disbursement timestamp
- Updates project statistics
- Advances project to next stage
- Marks project complete after final stage disbursement

### Project Lifecycle Management
- **Active**: Ongoing rebuilding with stages in progress
- **Completed**: All six stages approved and funded
- **Cancelled**: Administratively terminated with reason logged

## Key Benefits

**Transparency**: All transactions, votes, and decisions recorded on-chain  
**Accountability**: Multi-validator approval prevents fraud  
**Efficiency**: Automated stage progression reduces administrative overhead  
**Flexibility**: Customizable stage allocations per project needs  
**Auditability**: Complete history of fund flow and validation decisions

## Data Structures

### Projects
Stores applicant details, grant amount, current stage, status, and timestamps

### Project Stages
Tracks allocated amount, disbursed funds, approval count, and completion evidence for each of six phases

### Validators
Maintains validator credentials, reputation scores, specializations, and activity status

### Validator Votes
Records individual validator decisions with timestamps and explanatory notes

### Applicant Stats
Aggregates total projects and funds received per applicant

## Security Features

- Owner-only administrative functions (deposits, approvals, validator management)
- Applicant-restricted evidence submission
- Validator-gated voting rights
- Prevents double-voting on same stage
- Enforces sequential stage progression
- Validates sufficient pool balance before disbursement
- Immutable audit trail of all actions

## Usage Scenarios

### Scenario: Post-Hurricane Home Rebuilding
1. Pool funded with 500,000 STX
2. Homeowner applies for 50,000 STX grant
3. Owner approves with stage breakdown: 20%, 25%, 20%, 15%, 15%, 5%
4. Three structural engineers assigned as validators
5. Homeowner completes foundation, submits photos
6. Validators inspect and approve
7. 10,000 STX (20%) released to homeowner
8. Process repeats through roofing, utilities, finishing, and final inspection
9. Project marked complete after final disbursement

### Scenario: Multi-Family Apartment Complex
1. Apartment association applies for 200,000 STX
2. Custom stage percentages account for large-scale construction
3. Five validators assigned (structural, electrical, plumbing specialists)
4. Higher validation threshold set (5 approvals required)
5. Phased disbursement over 12-month reconstruction timeline

## Administrative Functions

- `deposit-to-grant-pool`: Fund the grant pool with STX
- `register-validator`: Add new validator with specialization
- `approve-project-with-stages`: Activate pending application with stage breakdown
- `assign-validator-to-project`: Designate validators for specific projects
- `disburse-stage-funds`: Release approved stage payment
- `cancel-project`: Terminate project with documented reason
- `set-minimum-validators`: Adjust approval threshold

## Applicant Functions

- `apply-for-grant`: Submit rebuilding grant application
- `submit-stage-completion`: Provide evidence of milestone completion

## Validator Functions

- `vote-stage-completion`: Approve or reject stage completion with notes

## Read-Only Queries

- `get-project`: Retrieve full project details
- `get-project-stage`: View specific stage information
- `get-validator`: Access validator profile
- `get-validator-vote`: Check individual vote on stage
- `is-project-validator`: Verify validator assignment
- `get-applicant-stats`: View applicant history
- `get-grant-pool-balance`: Check available funds
- `get-total-grants-distributed`: System-wide disbursement total
- `get-active-projects-count`: Current projects in progress

## Technical Specifications

- **Contract Language**: Clarity
- **Blockchain**: Stacks
- **Stage Count**: 6 fixed stages per project
- **Default Validator Threshold**: 3 approvals
- **Currency**: STX (Stacks tokens)
- **Status States**: Pending (0), Active (1), Completed (2), Cancelled (3)

## Error Codes

- `u100`: Owner-only function
- `u101`: Resource not found
- `u102`: Unauthorized access
- `u103`: Invalid amount
- `u104`: Invalid stage
- `u105`: Already exists
- `u106`: Insufficient funds
- `u107`: Stage not approved
- `u108`: Already validated
- `u109`: Not assigned validator
- `u110`: Project completed
- `u111`: Project cancelled
- `u112`: Invalid percentage
- `u113`: Minimum validators not met
- `u114`: Already voted

## Future Enhancements

- Multi-signature approvals for large grants
- Dynamic validator reputation scoring
- Integration with off-chain evidence storage (IPFS)
- Automated stage progression based on time locks
- Grant insurance mechanisms
- Community voting for validator selection
- Mobile application for evidence submission
- Real-time construction progress dashboards

## Development

To check the contract file, run:
```bash
clarinet check
```

## License

MIT License

## Contributing

This project welcomes contributions for expanded functionality, improved validation mechanisms, and enhanced transparency features.
