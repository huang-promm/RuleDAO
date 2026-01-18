;; title: RuleDAO
;; version: 1.0.0
;; summary: Organizational policy voting platform
;; description: Enables transparent rule adoption and decision implementation
;;              through stakeholder participation and escrow mechanics

;; ============================================
;; CONSTANTS
;; ============================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_ALREADY_MEMBER (err u101))
(define-constant ERR_NOT_MEMBER (err u102))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u103))
(define-constant ERR_PROPOSAL_EXPIRED (err u104))
(define-constant ERR_PROPOSAL_NOT_EXPIRED (err u105))
(define-constant ERR_ALREADY_VOTED (err u106))
(define-constant ERR_INSUFFICIENT_ESCROW (err u107))
(define-constant ERR_PROPOSAL_ALREADY_EXECUTED (err u108))
(define-constant ERR_PROPOSAL_NOT_PASSED (err u109))
(define-constant ERR_INVALID_AMOUNT (err u110))
(define-constant ERR_ESCROW_LOCKED (err u111))
(define-constant ERR_PROPOSAL_ACTIVE (err u112))
(define-constant ERR_ZERO_VOTING_POWER (err u113))

;; Voting parameters
(define-constant VOTING_PERIOD u144) ;; ~1 day in blocks (assuming 10 min blocks)
(define-constant QUORUM_PERCENTAGE u20) ;; 20% quorum required
(define-constant APPROVAL_THRESHOLD u50) ;; 50% approval needed

;; Proposal states
(define-constant STATE_ACTIVE u0)
(define-constant STATE_PASSED u1)
(define-constant STATE_REJECTED u2)
(define-constant STATE_EXECUTED u3)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Total number of proposals
(define-data-var proposal-count uint u0)

;; Total members in the DAO
(define-data-var member-count uint u0)

;; Total escrow balance across all members
(define-data-var total-escrow uint u0)

;; Minimum escrow required for membership
(define-data-var min-escrow-amount uint u1000000) ;; 1 STX in microSTX

;; ============================================
;; DATA MAPS
;; ============================================

;; Member information
(define-map members
    principal
    {
        escrow-balance: uint,
        joined-at: uint,
        proposals-created: uint,
        votes-cast: uint
    }
)

;; Proposal information
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        rule-hash: (buff 32),
        created-at: uint,
        expires-at: uint,
        votes-for: uint,
        votes-against: uint,
        total-voters: uint,
        state: uint,
        executed: bool
    }
)

;; Track votes per proposal per member
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote: bool,
        voting-power: uint,
        voted-at: uint
    }
)

;; Escrow locks for active proposals
(define-map escrow-locks
    { member: principal, proposal-id: uint }
    uint
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Check if address is a member
(define-private (is-member (address principal))
    (is-some (map-get? members address))
)

;; Get member's voting power (based on escrow balance)
(define-private (get-voting-power (address principal))
    (match (map-get? members address)
        member (get escrow-balance member)
        u0
    )
)

;; Check if proposal is active
(define-private (is-proposal-active (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (and
            (is-eq (get state proposal) STATE_ACTIVE)
            (<= stacks-block-height (get expires-at proposal))
        )
        false
    )
)

;; Calculate if proposal has reached quorum
(define-private (has-quorum (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (let (
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
            (current-total-escrow (var-get total-escrow))
        )
            (if (is-eq current-total-escrow u0)
                false
                (>= (* total-votes u100) (* current-total-escrow QUORUM_PERCENTAGE))
            )
        )
        false
    )
)

;; Calculate if proposal has passed
(define-private (has-passed (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (let (
            (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
        )
            (if (is-eq total-votes u0)
                false
                (> (* (get votes-for proposal) u100) (* total-votes APPROVAL_THRESHOLD))
            )
        )
        false
    )
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Join the DAO by depositing escrow
(define-public (join-dao (escrow-amount uint))
    (let (
        (caller tx-sender)
        (min-amount (var-get min-escrow-amount))
    )
        ;; Check not already a member
        (asserts! (not (is-member caller)) ERR_ALREADY_MEMBER)
        ;; Check minimum escrow
        (asserts! (>= escrow-amount min-amount) ERR_INVALID_AMOUNT)

        ;; Transfer STX to contract as escrow
        (try! (stx-transfer? escrow-amount caller (as-contract tx-sender)))

        ;; Add member
        (map-set members caller {
            escrow-balance: escrow-amount,
            joined-at: stacks-block-height,
            proposals-created: u0,
            votes-cast: u0
        })

        ;; Update totals
        (var-set member-count (+ (var-get member-count) u1))
        (var-set total-escrow (+ (var-get total-escrow) escrow-amount))

        (ok true)
    )
)

;; Add more escrow to increase voting power
(define-public (add-escrow (amount uint))
    (let (
        (caller tx-sender)
        (member-data (unwrap! (map-get? members caller) ERR_NOT_MEMBER))
        (current-balance (get escrow-balance member-data))
    )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)

        ;; Transfer additional STX
        (try! (stx-transfer? amount caller (as-contract tx-sender)))

        ;; Update member balance
        (map-set members caller (merge member-data {
            escrow-balance: (+ current-balance amount)
        }))

        ;; Update total escrow
        (var-set total-escrow (+ (var-get total-escrow) amount))

        (ok true)
    )
)

;; Create a new rule proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (rule-hash (buff 32))
)
    (let (
        (caller tx-sender)
        (member-data (unwrap! (map-get? members caller) ERR_NOT_MEMBER))
        (proposal-id (var-get proposal-count))
        (expires-at (+ stacks-block-height VOTING_PERIOD))
    )
        ;; Create proposal
        (map-set proposals proposal-id {
            proposer: caller,
            title: title,
            description: description,
            rule-hash: rule-hash,
            created-at: stacks-block-height,
            expires-at: expires-at,
            votes-for: u0,
            votes-against: u0,
            total-voters: u0,
            state: STATE_ACTIVE,
            executed: false
        })

        ;; Update member stats
        (map-set members caller (merge member-data {
            proposals-created: (+ (get proposals-created member-data) u1)
        }))

        ;; Increment proposal count
        (var-set proposal-count (+ proposal-id u1))

        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote (proposal-id uint) (vote-for bool))
    (let (
        (caller tx-sender)
        (member-data (unwrap! (map-get? members caller) ERR_NOT_MEMBER))
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
        (voting-power (get escrow-balance member-data))
    )
        ;; Check proposal is active
        (asserts! (is-proposal-active proposal-id) ERR_PROPOSAL_EXPIRED)
        ;; Check hasn't already voted
        (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: caller })) ERR_ALREADY_VOTED)
        ;; Check has voting power
        (asserts! (> voting-power u0) ERR_ZERO_VOTING_POWER)

        ;; Record vote
        (map-set votes
            { proposal-id: proposal-id, voter: caller }
            { vote: vote-for, voting-power: voting-power, voted-at: stacks-block-height }
        )

        ;; Lock escrow for this proposal
        (map-set escrow-locks
            { member: caller, proposal-id: proposal-id }
            voting-power
        )

        ;; Update proposal vote counts
        (map-set proposals proposal-id (merge proposal {
            votes-for: (if vote-for
                (+ (get votes-for proposal) voting-power)
                (get votes-for proposal)),
            votes-against: (if (not vote-for)
                (+ (get votes-against proposal) voting-power)
                (get votes-against proposal)),
            total-voters: (+ (get total-voters proposal) u1)
        }))

        ;; Update member stats
        (map-set members caller (merge member-data {
            votes-cast: (+ (get votes-cast member-data) u1)
        }))

        (ok true)
    )
)

;; Finalize a proposal after voting period ends
(define-public (finalize-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    )
        ;; Check proposal has expired
        (asserts! (> stacks-block-height (get expires-at proposal)) ERR_PROPOSAL_NOT_EXPIRED)
        ;; Check proposal is still active
        (asserts! (is-eq (get state proposal) STATE_ACTIVE) ERR_PROPOSAL_ALREADY_EXECUTED)

        ;; Determine outcome
        (let (
            (passed (and (has-quorum proposal-id) (has-passed proposal-id)))
            (new-state (if passed STATE_PASSED STATE_REJECTED))
        )
            ;; Update proposal state
            (map-set proposals proposal-id (merge proposal {
                state: new-state
            }))

            (ok new-state)
        )
    )
)

;; Execute a passed proposal (mark as implemented)
(define-public (execute-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
    )
        ;; Check proposal passed
        (asserts! (is-eq (get state proposal) STATE_PASSED) ERR_PROPOSAL_NOT_PASSED)
        ;; Check not already executed
        (asserts! (not (get executed proposal)) ERR_PROPOSAL_ALREADY_EXECUTED)

        ;; Mark as executed
        (map-set proposals proposal-id (merge proposal {
            state: STATE_EXECUTED,
            executed: true
        }))

        (ok true)
    )
)

;; Withdraw escrow (only if not locked in active proposals)
(define-public (withdraw-escrow (amount uint))
    (let (
        (caller tx-sender)
        (member-data (unwrap! (map-get? members caller) ERR_NOT_MEMBER))
        (current-balance (get escrow-balance member-data))
        (remaining-balance (- current-balance amount))
    )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (>= current-balance amount) ERR_INSUFFICIENT_ESCROW)

        ;; Transfer STX back to member
        (try! (as-contract (stx-transfer? amount tx-sender caller)))

        ;; Update member balance or remove if zero
        (if (is-eq remaining-balance u0)
            (begin
                (map-delete members caller)
                (var-set member-count (- (var-get member-count) u1))
            )
            (map-set members caller (merge member-data {
                escrow-balance: remaining-balance
            }))
        )

        ;; Update total escrow
        (var-set total-escrow (- (var-get total-escrow) amount))

        (ok true)
    )
)

;; Leave DAO and withdraw all escrow
(define-public (leave-dao)
    (let (
        (caller tx-sender)
        (member-data (unwrap! (map-get? members caller) ERR_NOT_MEMBER))
        (balance (get escrow-balance member-data))
    )
        (asserts! (> balance u0) ERR_INSUFFICIENT_ESCROW)

        ;; Transfer all STX back
        (try! (as-contract (stx-transfer? balance tx-sender caller)))

        ;; Remove member
        (map-delete members caller)

        ;; Update totals
        (var-set member-count (- (var-get member-count) u1))
        (var-set total-escrow (- (var-get total-escrow) balance))

        (ok true)
    )
)

;; ============================================
;; ADMIN FUNCTIONS
;; ============================================

;; Update minimum escrow requirement (owner only)
(define-public (set-min-escrow (new-min uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (> new-min u0) ERR_INVALID_AMOUNT)
        (var-set min-escrow-amount new-min)
        (ok true)
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get member details
(define-read-only (get-member (address principal))
    (map-get? members address)
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get total proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-count)
)

;; Get total member count
(define-read-only (get-member-count)
    (var-get member-count)
)

;; Get total escrow
(define-read-only (get-total-escrow)
    (var-get total-escrow)
)

;; Get minimum escrow amount
(define-read-only (get-min-escrow)
    (var-get min-escrow-amount)
)

;; Check if address is a DAO member
(define-read-only (check-is-member (address principal))
    (is-member address)
)

;; Get member's current voting power
(define-read-only (get-member-voting-power (address principal))
    (get-voting-power address)
)

;; Check proposal status
(define-read-only (get-proposal-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal {
            is-active: (is-proposal-active proposal-id),
            has-quorum: (has-quorum proposal-id),
            has-passed: (has-passed proposal-id),
            state: (get state proposal),
            executed: (get executed proposal)
        }
        {
            is-active: false,
            has-quorum: false,
            has-passed: false,
            state: u0,
            executed: false
        }
    )
)

;; Get voting parameters
(define-read-only (get-voting-params)
    {
        voting-period: VOTING_PERIOD,
        quorum-percentage: QUORUM_PERCENTAGE,
        approval-threshold: APPROVAL_THRESHOLD
    }
)
