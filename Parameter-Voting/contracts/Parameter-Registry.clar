;; Blockchain Selection Governance Contract
;; A robust smart contract for proposing and voting on blockchain parameter changes

;; Constants
(define-constant contract-owner tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-EXPIRED (err u102))
(define-constant ERR-PROPOSAL-ALREADY-EXECUTED (err u103))
(define-constant ERR-ALREADY-VOTED (err u104))
(define-constant ERR-INSUFFICIENT-VOTES (err u105))
(define-constant ERR-INVALID-PROPOSAL (err u106))
(define-constant ERR-PROPOSAL-STILL-ACTIVE (err u107))
(define-constant ERR-INVALID-PARAMETER (err u108))
(define-constant ERR-INVALID-VOTING-POWER (err u109))
(define-constant ERR-INVALID-DURATION (err u110))
(define-constant ERR-INVALID-THRESHOLD (err u111))

;; Data Variables
(define-data-var proposal-count uint u0)
(define-data-var voting-duration uint u1440) ;; ~10 days in blocks
(define-data-var quorum-threshold uint u51) ;; 51% quorum required
(define-data-var proposal-threshold uint u100) ;; Min tokens to create proposal

;; Data Maps
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 256),
        description: (string-utf8 1024),
        parameter-name: (string-ascii 64),
        parameter-value: (string-ascii 256),
        start-block: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        executed: bool,
        passed: bool
    }
)

(define-map votes
    {proposal-id: uint, voter: principal}
    {vote: bool, weight: uint}
)

(define-map voting-power principal uint)

(define-map delegations
    principal
    {delegate: principal, amount: uint}
)

(define-map blockchain-parameters
    (string-ascii 64)
    (string-ascii 256)
)

;; Read-only functions
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes {proposal-id: proposal-id, voter: voter})
)

(define-read-only (get-voting-power (account principal))
    (default-to u0 (map-get? voting-power account))
)

(define-read-only (get-delegation (delegator principal))
    (map-get? delegations delegator)
)

(define-read-only (get-parameter (param-name (string-ascii 64)))
    (map-get? blockchain-parameters param-name)
)

(define-read-only (get-proposal-count)
    (ok (var-get proposal-count))
)

(define-read-only (get-voting-duration)
    (ok (var-get voting-duration))
)

(define-read-only (get-quorum-threshold)
    (ok (var-get quorum-threshold))
)

(define-read-only (get-proposal-threshold)
    (ok (var-get proposal-threshold))
)

(define-read-only (calculate-proposal-status (proposal-id uint))
    (let
        (
            (proposal-data (unwrap! (get-proposal proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (total-votes (+ (get votes-for proposal-data) (get votes-against proposal-data)))
            (quorum (var-get quorum-threshold))
            (current-height stacks-block-height)
        )
        (ok {
            proposal-id: proposal-id,
            total-votes: total-votes,
            votes-for: (get votes-for proposal-data),
            votes-against: (get votes-against proposal-data),
            is-active: (and 
                (>= current-height (get start-block proposal-data))
                (<= current-height (get end-block proposal-data))
            ),
            has-quorum: (>= (* total-votes u100) quorum),
            is-passing: (> (get votes-for proposal-data) (get votes-against proposal-data)),
            executed: (get executed proposal-data)
        })
    )
)

(define-read-only (get-effective-voting-power (voter principal))
    (let
        (
            (base-power (get-voting-power voter))
            (delegation-info (get-delegation voter))
        )
        (match delegation-info
            delegated-data (- base-power (get amount delegated-data))
            base-power
        )
    )
)

;; Private functions
(define-private (is-proposal-active (proposal-id uint))
    (match (get-proposal proposal-id)
        proposal-data
            (and 
                (>= stacks-block-height (get start-block proposal-data))
                (<= stacks-block-height (get end-block proposal-data))
                (not (get executed proposal-data))
            )
        false
    )
)

(define-private (is-proposal-ended (proposal-id uint))
    (match (get-proposal proposal-id)
        proposal-data (> stacks-block-height (get end-block proposal-data))
        false
    )
)

(define-private (validate-parameter-name (param-name (string-ascii 64)))
    (and 
        (> (len param-name) u0)
        (<= (len param-name) u64)
    )
)

(define-private (validate-parameter-value (param-value (string-ascii 256)))
    (and 
        (> (len param-value) u0)
        (<= (len param-value) u256)
    )
)

(define-private (validate-title (title (string-ascii 256)))
    (and 
        (> (len title) u0)
        (<= (len title) u256)
    )
)

(define-private (validate-description (description (string-utf8 1024)))
    (and 
        (> (len description) u0)
        (<= (len description) u1024)
    )
)

;; Public functions
(define-public (register-voting-power (amount uint))
    (begin
        (asserts! (> amount u0) ERR-INVALID-VOTING-POWER)
        (ok (map-set voting-power tx-sender amount))
    )
)

(define-public (delegate-voting-power (delegate principal) (amount uint))
    (let
        (
            (delegator-power (get-voting-power tx-sender))
        )
        (asserts! (<= amount delegator-power) ERR-INSUFFICIENT-VOTES)
        (asserts! (> amount u0) ERR-INVALID-VOTING-POWER)
        (asserts! (not (is-eq tx-sender delegate)) ERR-INVALID-PARAMETER)
        (ok (map-set delegations tx-sender {delegate: delegate, amount: amount}))
    )
)

(define-public (revoke-delegation)
    (ok (map-delete delegations tx-sender))
)

(define-public (create-proposal 
    (title (string-ascii 256))
    (description (string-utf8 1024))
    (parameter-name (string-ascii 64))
    (parameter-value (string-ascii 256))
)
    (let
        (
            (proposer-power (get-voting-power tx-sender))
            (new-proposal-id (+ (var-get proposal-count) u1))
            (duration (var-get voting-duration))
            (current-height stacks-block-height)
        )
        (asserts! (validate-title title) ERR-INVALID-PROPOSAL)
        (asserts! (validate-description description) ERR-INVALID-PROPOSAL)
        (asserts! (validate-parameter-name parameter-name) ERR-INVALID-PARAMETER)
        (asserts! (validate-parameter-value parameter-value) ERR-INVALID-PARAMETER)
        (asserts! (>= proposer-power (var-get proposal-threshold)) ERR-NOT-AUTHORIZED)
        (asserts! (> duration u0) ERR-INVALID-DURATION)
        
        (map-set proposals new-proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            parameter-name: parameter-name,
            parameter-value: parameter-value,
            start-block: current-height,
            end-block: (+ current-height duration),
            votes-for: u0,
            votes-against: u0,
            executed: false,
            passed: false
        })
        
        (var-set proposal-count new-proposal-id)
        (ok new-proposal-id)
    )
)

(define-public (cast-vote (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal-data (unwrap! (get-proposal proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (voter-power (get-effective-voting-power tx-sender))
            (existing-vote (get-vote proposal-id tx-sender))
        )
        (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
        (asserts! (> voter-power u0) ERR-INVALID-VOTING-POWER)
        (asserts! (is-proposal-active proposal-id) ERR-PROPOSAL-EXPIRED)
        
        (map-set votes 
            {proposal-id: proposal-id, voter: tx-sender}
            {vote: vote-for, weight: voter-power}
        )
        
        (map-set proposals proposal-id
            (merge proposal-data {
                votes-for: (if vote-for 
                    (+ (get votes-for proposal-data) voter-power)
                    (get votes-for proposal-data)
                ),
                votes-against: (if vote-for
                    (get votes-against proposal-data)
                    (+ (get votes-against proposal-data) voter-power)
                )
            })
        )
        
        (ok true)
    )
)

(define-public (execute-proposal (proposal-id uint))
    (let
        (
            (proposal-data (unwrap! (get-proposal proposal-id) ERR-PROPOSAL-NOT-FOUND))
            (total-votes (+ (get votes-for proposal-data) (get votes-against proposal-data)))
            (quorum (var-get quorum-threshold))
        )
        (asserts! (is-proposal-ended proposal-id) ERR-PROPOSAL-STILL-ACTIVE)
        (asserts! (not (get executed proposal-data)) ERR-PROPOSAL-ALREADY-EXECUTED)
        (asserts! (>= (* total-votes u100) quorum) ERR-INSUFFICIENT-VOTES)
        
        (let
            (
                (passed (> (get votes-for proposal-data) (get votes-against proposal-data)))
            )
            (map-set proposals proposal-id
                (merge proposal-data {
                    executed: true,
                    passed: passed
                })
            )
            
            (if passed
                (begin
                    (map-set blockchain-parameters 
                        (get parameter-name proposal-data)
                        (get parameter-value proposal-data)
                    )
                    (ok {executed: true, passed: true})
                )
                (ok {executed: true, passed: false})
            )
        )
    )
)

(define-public (set-voting-duration (new-duration uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> new-duration u0) ERR-INVALID-DURATION)
        (asserts! (<= new-duration u10000) ERR-INVALID-DURATION)
        (ok (var-set voting-duration new-duration))
    )
)

(define-public (set-quorum-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> new-threshold u0) ERR-INVALID-THRESHOLD)
        (asserts! (<= new-threshold u100) ERR-INVALID-THRESHOLD)
        (ok (var-set quorum-threshold new-threshold))
    )
)

(define-public (set-proposal-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> new-threshold u0) ERR-INVALID-THRESHOLD)
        (ok (var-set proposal-threshold new-threshold))
    )
)

(define-public (initialize-parameter (param-name (string-ascii 64)) (param-value (string-ascii 256)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-NOT-AUTHORIZED)
        (asserts! (validate-parameter-name param-name) ERR-INVALID-PARAMETER)
        (asserts! (validate-parameter-value param-value) ERR-INVALID-PARAMETER)
        (ok (map-set blockchain-parameters param-name param-value))
    )
)