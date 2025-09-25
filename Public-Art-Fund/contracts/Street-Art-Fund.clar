;; Decentralized Public Art Funding Smart Contract
;; This contract enables crowdfunding and management of public art installations
;; through decentralized governance and transparent fund management

;; Contract constants for error handling
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROJECT-NOT-FOUND (err u101))
(define-constant ERR-PROJECT-ALREADY-EXISTS (err u102))
(define-constant ERR-FUNDING-PERIOD-ENDED (err u103))
(define-constant ERR-FUNDING-PERIOD-ACTIVE (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-PROJECT-NOT-FUNDED (err u106))
(define-constant ERR-PROJECT-ALREADY-COMPLETED (err u107))
(define-constant ERR-INVALID-AMOUNT (err u108))
(define-constant ERR-REFUND-NOT-AVAILABLE (err u109))
(define-constant ERR-VOTING-PERIOD-ENDED (err u110))
(define-constant ERR-ALREADY-VOTED (err u111))
(define-constant ERR-MINIMUM-FUNDING-NOT-MET (err u112))
(define-constant ERR-INVALID-INPUT (err u113))

;; Contract owner for administrative functions
(define-constant CONTRACT-OWNER tx-sender)

;; Minimum funding threshold for project approval (in microSTX)
(define-constant MIN-FUNDING-THRESHOLD u1000000)

;; Default funding period duration in blocks (approximately 30 days)
(define-constant DEFAULT-FUNDING-PERIOD u4320)

;; Default voting period duration in blocks (approximately 7 days)  
(define-constant DEFAULT-VOTING-PERIOD u1008)

;; Maximum values for input validation
(define-constant MAX-PROJECT-ID u1000000)
(define-constant MAX-MILESTONE-ID u1000)
(define-constant MAX-FUNDING-GOAL u100000000000000) ;; 100M STX
(define-constant MAX-MILESTONE-COUNT u100)
(define-constant MAX-FUNDING-RELEASE u10000000000) ;; 10M STX per milestone

;; Project status enumeration using uint constants
(define-constant STATUS-PROPOSED u0)
(define-constant STATUS-FUNDING u1)
(define-constant STATUS-FUNDED u2)
(define-constant STATUS-IN-PROGRESS u3)
(define-constant STATUS-COMPLETED u4)
(define-constant STATUS-CANCELLED u5)

;; Data structure for art project proposals
(define-map art-projects
    { project-id: uint }
    {
        creator: principal,           ;; Artist or project proposer
        title: (string-ascii 100),   ;; Project title
        description: (string-utf8 500), ;; Detailed project description
        location: (string-ascii 100), ;; Installation location
        funding-goal: uint,           ;; Target funding amount in microSTX
        funding-raised: uint,         ;; Current funding raised
        funding-deadline: uint,       ;; Block height deadline for funding
        status: uint,                 ;; Current project status
        created-at: uint,            ;; Block height when created
        completion-deadline: uint,    ;; Expected completion block height
        milestone-count: uint,        ;; Number of project milestones
        completed-milestones: uint    ;; Number of completed milestones
    }
)

;; Track individual contributions for refund purposes
(define-map project-contributions
    { project-id: uint, contributor: principal }
    { amount: uint, contributed-at: uint }
)

;; Track total contributions per contributor across all projects
(define-map contributor-totals
    { contributor: principal }
    { total-contributed: uint, projects-backed: uint }
)

;; Milestone tracking for project progress
(define-map project-milestones
    { project-id: uint, milestone-id: uint }
    {
        description: (string-utf8 200),
        target-date: uint,
        completion-date: (optional uint),
        funding-release: uint,
        is-completed: bool
    }
)

;; Voting system for community governance decisions
(define-map project-votes
    { project-id: uint, voter: principal }
    {
        vote: bool,                  ;; true for approve, false for reject
        voting-power: uint,          ;; Based on contribution amount
        voted-at: uint
    }
)

;; Administrative settings that can be updated
(define-map contract-settings
    { setting-key: (string-ascii 50) }
    { setting-value: uint }
)

;; Global contract statistics
(define-data-var total-projects uint u0)
(define-data-var total-funding-raised uint u0)
(define-data-var total-projects-completed uint u0)
(define-data-var next-project-id uint u1)

;; Input validation helpers
(define-private (validate-project-id (project-id uint))
    (and (> project-id u0) (<= project-id MAX-PROJECT-ID))
)

(define-private (validate-milestone-id (milestone-id uint))
    (and (> milestone-id u0) (<= milestone-id MAX-MILESTONE-ID))
)

(define-private (validate-string-length (str (string-ascii 100)))
    (> (len str) u0)
)

(define-private (validate-utf8-string-length (str (string-utf8 500)))
    (> (len str) u0)
)

(define-private (validate-funding-goal (amount uint))
    (and (> amount u0) (<= amount MAX-FUNDING-GOAL))
)

(define-private (validate-milestone-count (count uint))
    (and (> count u0) (<= count MAX-MILESTONE-COUNT))
)

(define-private (validate-funding-release (amount uint))
    (and (> amount u0) (<= amount MAX-FUNDING-RELEASE))
)

;; Read-only function to get project details
(define-read-only (get-project-details (project-id uint))
    (map-get? art-projects { project-id: project-id })
)

;; Read-only function to get contributor's contribution to specific project
(define-read-only (get-contribution (project-id uint) (contributor principal))
    (map-get? project-contributions { project-id: project-id, contributor: contributor })
)

;; Read-only function to get contributor's total statistics
(define-read-only (get-contributor-stats (contributor principal))
    (map-get? contributor-totals { contributor: contributor })
)

;; Read-only function to get milestone details
(define-read-only (get-milestone (project-id uint) (milestone-id uint))
    (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
)

;; Read-only function to check if contributor has voted on a project
(define-read-only (get-vote (project-id uint) (voter principal))
    (map-get? project-votes { project-id: project-id, voter: voter })
)

;; Read-only function to get contract statistics
(define-read-only (get-contract-stats)
    {
        total-projects: (var-get total-projects),
        total-funding-raised: (var-get total-funding-raised),
        total-projects-completed: (var-get total-projects-completed),
        next-project-id: (var-get next-project-id)
    }
)

;; Read-only function to check if project funding period is active
(define-read-only (is-funding-active (project-id uint))
    (match (map-get? art-projects { project-id: project-id })
        project-data
        (and 
            (is-eq (get status project-data) STATUS-FUNDING)
            (<= block-height (get funding-deadline project-data))
        )
        false
    )
)

;; Read-only function to calculate project funding percentage
(define-read-only (get-funding-percentage (project-id uint))
    (match (map-get? art-projects { project-id: project-id })
        project-data
        (let ((goal (get funding-goal project-data))
              (raised (get funding-raised project-data)))
            (if (> goal u0)
                (/ (* raised u100) goal)
                u0
            )
        )
        u0
    )
)

;; Public function to create a new art project proposal
(define-public (create-project 
    (title (string-ascii 100))
    (description (string-utf8 500))
    (location (string-ascii 100))
    (funding-goal uint)
    (completion-deadline uint)
    (milestone-count uint)
)
    (let ((project-id (var-get next-project-id))
          (funding-deadline (+ block-height DEFAULT-FUNDING-PERIOD)))
        
        ;; Validate all input parameters
        (asserts! (validate-string-length title) ERR-INVALID-INPUT)
        (asserts! (validate-utf8-string-length description) ERR-INVALID-INPUT)
        (asserts! (validate-string-length location) ERR-INVALID-INPUT)
        (asserts! (validate-funding-goal funding-goal) ERR-INVALID-AMOUNT)
        (asserts! (> completion-deadline block-height) ERR-INVALID-AMOUNT)
        (asserts! (validate-milestone-count milestone-count) ERR-INVALID-AMOUNT)
        
        ;; Check if project already exists (shouldn't happen with auto-increment)
        (asserts! (is-none (map-get? art-projects { project-id: project-id })) ERR-PROJECT-ALREADY-EXISTS)
        
        ;; Create the project record
        (map-set art-projects
            { project-id: project-id }
            {
                creator: tx-sender,
                title: title,
                description: description,
                location: location,
                funding-goal: funding-goal,
                funding-raised: u0,
                funding-deadline: funding-deadline,
                status: STATUS-PROPOSED,
                created-at: block-height,
                completion-deadline: completion-deadline,
                milestone-count: milestone-count,
                completed-milestones: u0
            }
        )
        
        ;; Update global statistics
        (var-set total-projects (+ (var-get total-projects) u1))
        (var-set next-project-id (+ project-id u1))
        
        (ok project-id)
    )
)

;; Public function to start funding period for a project (only creator or admin)
(define-public (start-funding (project-id uint))
    (begin
        ;; Validate input
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (begin
                ;; Check authorization (creator or contract owner)
                (asserts! (or 
                    (is-eq tx-sender (get creator project-data))
                    (is-eq tx-sender CONTRACT-OWNER)
                ) ERR-NOT-AUTHORIZED)
                
                ;; Check if project is in proposed status
                (asserts! (is-eq (get status project-data) STATUS-PROPOSED) ERR-FUNDING-PERIOD-ACTIVE)
                
                ;; Update project status to funding
                (map-set art-projects
                    { project-id: project-id }
                    (merge project-data { status: STATUS-FUNDING })
                )
                
                (ok true)
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Public function to contribute funds to an art project
(define-public (contribute-to-project (project-id uint) (amount uint))
    (begin
        ;; Validate inputs
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (begin
                ;; Check if funding period is still active
                (asserts! (is-funding-active project-id) ERR-FUNDING-PERIOD-ENDED)
                
                ;; Transfer STX from contributor to contract
                (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
                
                ;; Update project funding
                (let ((new-funding-raised (+ (get funding-raised project-data) amount)))
                    (map-set art-projects
                        { project-id: project-id }
                        (merge project-data { funding-raised: new-funding-raised })
                    )
                    
                    ;; Record individual contribution for potential refunds
                    (match (map-get? project-contributions { project-id: project-id, contributor: tx-sender })
                        existing-contribution
                        ;; Update existing contribution
                        (map-set project-contributions
                            { project-id: project-id, contributor: tx-sender }
                            {
                                amount: (+ (get amount existing-contribution) amount),
                                contributed-at: (get contributed-at existing-contribution)
                            }
                        )
                        ;; Create new contribution record
                        (map-set project-contributions
                            { project-id: project-id, contributor: tx-sender }
                            {
                                amount: amount,
                                contributed-at: block-height
                            }
                        )
                    )
                    
                    ;; Update contributor total statistics
                    (match (map-get? contributor-totals { contributor: tx-sender })
                        existing-stats
                        ;; Update existing stats
                        (map-set contributor-totals
                            { contributor: tx-sender }
                            {
                                total-contributed: (+ (get total-contributed existing-stats) amount),
                                projects-backed: (get projects-backed existing-stats)
                            }
                        )
                        ;; Create new contributor stats
                        (map-set contributor-totals
                            { contributor: tx-sender }
                            {
                                total-contributed: amount,
                                projects-backed: u1
                            }
                        )
                    )
                    
                    ;; Update global funding statistics
                    (var-set total-funding-raised (+ (var-get total-funding-raised) amount))
                    
                    ;; Check if funding goal is reached
                    (if (>= new-funding-raised (get funding-goal project-data))
                        (map-set art-projects
                            { project-id: project-id }
                            (merge project-data { 
                                funding-raised: new-funding-raised,
                                status: STATUS-FUNDED 
                            })
                        )
                        true
                    )
                    
                    (ok amount)
                )
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Public function to create project milestones (only project creator)
(define-public (create-milestone 
    (project-id uint)
    (milestone-id uint)
    (description (string-utf8 200))
    (target-date uint)
    (funding-release uint)
)
    (begin
        ;; Validate all inputs
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        (asserts! (validate-milestone-id milestone-id) ERR-INVALID-INPUT)
        (asserts! (validate-utf8-string-length description) ERR-INVALID-INPUT)
        (asserts! (> target-date block-height) ERR-INVALID-INPUT)
        (asserts! (validate-funding-release funding-release) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (begin
                ;; Check if caller is project creator
                (asserts! (is-eq tx-sender (get creator project-data)) ERR-NOT-AUTHORIZED)
                
                ;; Validate milestone doesn't already exist
                (asserts! (is-none (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })) ERR-PROJECT-ALREADY-EXISTS)
                
                ;; Create milestone
                (map-set project-milestones
                    { project-id: project-id, milestone-id: milestone-id }
                    {
                        description: description,
                        target-date: target-date,
                        completion-date: none,
                        funding-release: funding-release,
                        is-completed: false
                    }
                )
                
                (ok true)
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Public function to mark milestone as completed and release funds
(define-public (complete-milestone (project-id uint) (milestone-id uint))
    (begin
        ;; Validate inputs
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        (asserts! (validate-milestone-id milestone-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (match (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
                milestone-data
                (begin
                    ;; Check if caller is project creator
                    (asserts! (is-eq tx-sender (get creator project-data)) ERR-NOT-AUTHORIZED)
                    
                    ;; Check if project is funded
                    (asserts! (is-eq (get status project-data) STATUS-FUNDED) ERR-PROJECT-NOT-FUNDED)
                    
                    ;; Check if milestone is not already completed
                    (asserts! (not (get is-completed milestone-data)) ERR-PROJECT-ALREADY-COMPLETED)
                    
                    ;; Mark milestone as completed
                    (map-set project-milestones
                        { project-id: project-id, milestone-id: milestone-id }
                        (merge milestone-data {
                            completion-date: (some block-height),
                            is-completed: true
                        })
                    )
                    
                    ;; Release milestone funding to creator
                    (try! (as-contract (stx-transfer? (get funding-release milestone-data) tx-sender (get creator project-data))))
                    
                    ;; Update project milestone completion count
                    (let ((new-completed-count (+ (get completed-milestones project-data) u1)))
                        (map-set art-projects
                            { project-id: project-id }
                            (merge project-data { 
                                completed-milestones: new-completed-count,
                                status: (if (is-eq new-completed-count (get milestone-count project-data))
                                    STATUS-COMPLETED
                                    STATUS-IN-PROGRESS
                                )
                            })
                        )
                        
                        ;; Update global completed projects count if fully completed
                        (if (is-eq new-completed-count (get milestone-count project-data))
                            (var-set total-projects-completed (+ (var-get total-projects-completed) u1))
                            true
                        )
                    )
                    
                    (ok true)
                )
                ERR-PROJECT-NOT-FOUND
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Public function for community voting on project decisions
(define-public (vote-on-project (project-id uint) (vote-decision bool))
    (begin
        ;; Validate input
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (match (map-get? project-contributions { project-id: project-id, contributor: tx-sender })
                contribution-data
                (begin
                    ;; Check if contributor hasn't already voted
                    (asserts! (is-none (map-get? project-votes { project-id: project-id, voter: tx-sender })) ERR-ALREADY-VOTED)
                    
                    ;; Record vote with voting power based on contribution amount
                    (map-set project-votes
                        { project-id: project-id, voter: tx-sender }
                        {
                            vote: vote-decision,
                            voting-power: (get amount contribution-data),
                            voted-at: block-height
                        }
                    )
                    
                    (ok true)
                )
                ERR-NOT-AUTHORIZED
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Public function to request refund if project is cancelled or funding failed
(define-public (request-refund (project-id uint))
    (begin
        ;; Validate input
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (match (map-get? project-contributions { project-id: project-id, contributor: tx-sender })
                contribution-data
                (begin
                    ;; Check if refund is available (project cancelled or funding failed)
                    (asserts! (or
                        (is-eq (get status project-data) STATUS-CANCELLED)
                        (and
                            (> block-height (get funding-deadline project-data))
                            (< (get funding-raised project-data) MIN-FUNDING-THRESHOLD)
                        )
                    ) ERR-REFUND-NOT-AVAILABLE)
                    
                    ;; Transfer refund amount back to contributor
                    (try! (as-contract (stx-transfer? (get amount contribution-data) tx-sender tx-sender)))
                    
                    ;; Remove contribution record after refund
                    (map-delete project-contributions { project-id: project-id, contributor: tx-sender })
                    
                    (ok (get amount contribution-data))
                )
                ERR-INSUFFICIENT-FUNDS
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Administrative function to cancel a project (only contract owner)
(define-public (cancel-project (project-id uint))
    (begin
        ;; Validate input
        (asserts! (validate-project-id project-id) ERR-INVALID-INPUT)
        
        (match (map-get? art-projects { project-id: project-id })
            project-data
            (begin
                ;; Check if caller is contract owner
                (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
                
                ;; Update project status to cancelled
                (map-set art-projects
                    { project-id: project-id }
                    (merge project-data { status: STATUS-CANCELLED })
                )
                
                (ok true)
            )
            ERR-PROJECT-NOT-FOUND
        )
    )
)

;; Administrative function to update contract settings
(define-public (update-setting (setting-key (string-ascii 50)) (setting-value uint))
    (begin
        ;; Validate inputs
        (asserts! (validate-string-length setting-key) ERR-INVALID-INPUT)
        (asserts! (> setting-value u0) ERR-INVALID-INPUT)
        
        ;; Check if caller is contract owner
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        
        ;; Update setting
        (map-set contract-settings
            { setting-key: setting-key }
            { setting-value: setting-value }
        )
        
        (ok true)
    )
)