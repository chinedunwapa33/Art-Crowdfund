# Decentralized Public Art Funding Smart Contract

A comprehensive smart contract built on the Stacks blockchain that enables crowdfunding and decentralized governance for public art installations. This contract provides transparent fund management, milestone-based project execution, and community-driven decision making.

## Features

### Core Functionality
- **Project Creation**: Artists can propose public art installations with detailed specifications
- **Crowdfunding**: Community members can contribute STX tokens to support projects
- **Milestone Management**: Projects are executed in phases with milestone-based fund releases
- **Community Governance**: Contributors can vote on project decisions proportional to their contributions
- **Refund System**: Automatic refunds available for cancelled or unfunded projects
- **Transparent Tracking**: Complete visibility into project progress and fund allocation

### Project Lifecycle
1. **Proposed**: Initial project creation by artist
2. **Funding**: Active crowdfunding period
3. **Funded**: Successfully reached funding goal
4. **In Progress**: Milestone completion phase
5. **Completed**: All milestones finished
6. **Cancelled**: Project terminated (refunds available)

## Contract Architecture

### Data Structures

#### Art Projects
Each project contains:
- Creator information and project details
- Funding goals and current raised amounts
- Timeline with funding and completion deadlines
- Status tracking and milestone progress
- Location and description metadata

#### Contributions
- Individual contribution amounts per project
- Contributor statistics across all projects
- Contribution timestamps for refund eligibility

#### Milestones
- Milestone descriptions and target dates
- Funding release amounts per milestone
- Completion status and dates

#### Voting System
- Vote records with contributor voting power
- Weighted voting based on contribution amounts
- Vote timestamps and decisions

### Constants and Configuration

```clarity
MIN-FUNDING-THRESHOLD: 1,000,000 microSTX
DEFAULT-FUNDING-PERIOD: 4,320 blocks (~30 days)
DEFAULT-VOTING-PERIOD: 1,008 blocks (~7 days)
```

## Public Functions

### Project Management

#### `create-project`
Creates a new art project proposal.

**Parameters:**
- `title`: Project title (max 100 ASCII characters)
- `description`: Detailed description (max 500 UTF-8 characters)
- `location`: Installation location (max 100 ASCII characters)
- `funding-goal`: Target amount in microSTX
- `completion-deadline`: Expected completion block height
- `milestone-count`: Number of project milestones

**Returns:** Project ID on success

#### `start-funding`
Initiates the funding period for a proposed project.

**Parameters:**
- `project-id`: Target project identifier

**Authorization:** Project creator or contract owner only

#### `contribute-to-project`
Contribute STX tokens to support a project.

**Parameters:**
- `project-id`: Target project identifier
- `amount`: Contribution amount in microSTX

**Requirements:**
- Funding period must be active
- Contribution amount must be greater than zero

### Milestone System

#### `create-milestone`
Define project milestones with funding release schedules.

**Parameters:**
- `project-id`: Target project identifier
- `milestone-id`: Unique milestone identifier
- `description`: Milestone description (max 200 UTF-8 characters)
- `target-date`: Expected completion block height
- `funding-release`: Amount to release upon completion

**Authorization:** Project creator only

#### `complete-milestone`
Mark milestone as completed and release associated funds.

**Parameters:**
- `project-id`: Target project identifier
- `milestone-id`: Target milestone identifier

**Authorization:** Project creator only
**Requirements:** Project must be in funded status

### Community Governance

#### `vote-on-project`
Cast weighted votes on project decisions.

**Parameters:**
- `project-id`: Target project identifier
- `vote-decision`: Boolean vote (true for approve, false for reject)

**Requirements:**
- Must be a project contributor
- One vote per contributor per project
- Voting power proportional to contribution amount

### Refund System

#### `request-refund`
Request refund for contributed funds.

**Parameters:**
- `project-id`: Target project identifier

**Eligibility:**
- Project is cancelled by administrator
- Funding period ended without reaching minimum threshold
- Must have contributed to the project

### Administrative Functions

#### `cancel-project`
Cancel a project and enable refunds.

**Parameters:**
- `project-id`: Target project identifier

**Authorization:** Contract owner only

#### `update-setting`
Modify contract configuration parameters.

**Parameters:**
- `setting-key`: Configuration parameter name
- `setting-value`: New parameter value

**Authorization:** Contract owner only

## Read-Only Functions

### Project Information
- `get-project-details`: Retrieve complete project information
- `get-funding-percentage`: Calculate current funding percentage
- `is-funding-active`: Check if funding period is active

### Contributor Data
- `get-contribution`: Get specific contribution details
- `get-contributor-stats`: Retrieve contributor statistics

### Milestone Tracking
- `get-milestone`: Retrieve milestone information

### Voting Records
- `get-vote`: Check voting records for specific contributors

### Contract Statistics
- `get-contract-stats`: Global contract metrics including:
  - Total projects created
  - Total funding raised across all projects
  - Number of completed projects
  - Next available project ID

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| 100 | ERR-NOT-AUTHORIZED | Insufficient permissions |
| 101 | ERR-PROJECT-NOT-FOUND | Project does not exist |
| 102 | ERR-PROJECT-ALREADY-EXISTS | Project ID already in use |
| 103 | ERR-FUNDING-PERIOD-ENDED | Funding deadline passed |
| 104 | ERR-FUNDING-PERIOD-ACTIVE | Invalid operation during funding |
| 105 | ERR-INSUFFICIENT-FUNDS | Inadequate balance |
| 106 | ERR-PROJECT-NOT-FUNDED | Project funding goal not met |
| 107 | ERR-PROJECT-ALREADY-COMPLETED | Milestone already finished |
| 108 | ERR-INVALID-AMOUNT | Invalid monetary amount |
| 109 | ERR-REFUND-NOT-AVAILABLE | Refund conditions not met |
| 110 | ERR-VOTING-PERIOD-ENDED | Voting deadline passed |
| 111 | ERR-ALREADY-VOTED | Contributor already voted |
| 112 | ERR-MINIMUM-FUNDING-NOT-MET | Insufficient funding raised |

## Usage Examples

### Creating a New Project
```clarity
(create-project 
  "Downtown Mural Project"
  "A vibrant community mural celebrating local culture and history"
  "Main Street Plaza"
  u5000000  ;; 5 STX funding goal
  (+ block-height u8640)  ;; 60 days completion deadline
  u3  ;; 3 milestones
)
```

### Contributing to a Project
```clarity
(contribute-to-project u1 u1000000)  ;; Contribute 1 STX to project #1
```

### Creating Project Milestones
```clarity
(create-milestone 
  u1  ;; Project ID
  u1  ;; Milestone ID
  "Complete design and community approval"
  (+ block-height u1440)  ;; 10 days target
  u1500000  ;; Release 1.5 STX upon completion
)
```

## Security Considerations

- **Fund Safety**: All contributions are held in the contract until milestone completion or refund
- **Authorization Checks**: Strict permission validation for sensitive operations
- **Atomic Operations**: State changes and fund transfers are atomic
- **Refund Protection**: Automatic refund eligibility for failed or cancelled projects

## Development and Deployment

This contract is written in Clarity and designed for deployment on the Stacks blockchain. It requires no external dependencies and uses only native Clarity functions for maximum security and reliability.