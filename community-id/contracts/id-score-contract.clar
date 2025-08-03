;; DAO-Governed Identity Contract
;; Identity verification and reputation managed by community governance

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-VOTED (err u102))
(define-constant ERR-VOTING-CLOSED (err u103))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u104))
(define-constant ERR-IDENTITY-NOT-FOUND (err u105))

;; Constants
(define-constant MIN-VOTING-REPUTATION u500)
(define-constant VOTING-PERIOD u1008) ;; ~1 week in blocks
(define-constant QUORUM-THRESHOLD u60) ;; 60% participation required

;; Data structures
(define-map identities
    principal
    {
        did: (string-ascii 256),
        reputation: uint,
        verified: bool,
        created-at: uint,
        verification-level: uint ;; 0=unverified, 1=community, 2=dao
    }
)

(define-map governance-members
    principal
    {
        voting-power: uint,
        joined-at: uint,
        proposals-made: uint,
        votes-cast: uint
    }
)

(define-map proposals
    uint
    {
        proposer: principal,
        proposal-type: uint, ;; 1=verify, 2=reputation-change, 3=governance
        subject: principal,
        description: (string-ascii 512),
        votes-for: uint,
        votes-against: uint,
        total-votes: uint,
        created-at: uint,
        ends-at: uint,
        executed: bool,
        parameters: (optional { reputation-delta: int, verification-level: uint })
    }
)

(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote: bool, ;; true=for, false=against
        voting-power: uint,
        timestamp: uint
    }
)

;; Counters
(define-data-var next-proposal-id uint u1)
(define-data-var total-members uint u0)

;; Governance functions
(define-public (join-dao)
    (let ((identity (unwrap! (map-get? identities tx-sender) ERR-IDENTITY-NOT-FOUND)))
        (asserts! (>= (get reputation identity) MIN-VOTING-REPUTATION) ERR-INSUFFICIENT-REPUTATION)
        (map-set governance-members tx-sender {
            voting-power: (/ (get reputation identity) u100),
            joined-at: block-height,
            proposals-made: u0,
            votes-cast: u0
        })
        (var-set total-members (+ (var-get total-members) u1))
        (ok true)
    )
)

(define-public (create-proposal 
    (proposal-type uint) 
    (subject principal) 
    (description (string-ascii 512))
    (reputation-delta (optional int))
    (verification-level (optional uint)))
    (let (
        (proposal-id (var-get next-proposal-id))
        (member (unwrap! (map-get? governance-members tx-sender) ERR-NOT-AUTHORIZED))
    )
        (map-set proposals proposal-id {
            proposer: tx-sender,
            proposal-type: proposal-type,
            subject: subject,
            description: description,
            votes-for: u0,
            votes-against: u0,
            total-votes: u0,
            created-at: block-height,
            ends-at: (+ block-height VOTING-PERIOD),
            executed: false,
            parameters: (if (or (is-some reputation-delta) (is-some verification-level))
                (some { 
                    reputation-delta: (default-to 0 reputation-delta),
                    verification-level: (default-to u0 verification-level)
                })
                none
            )
        })
        (map-set governance-members tx-sender
            (merge member { proposals-made: (+ (get proposals-made member) u1) })
        )
        (var-set next-proposal-id (+ proposal-id u1))
        (ok proposal-id)
    )
)

(define-public (vote (proposal-id uint) (vote-for bool))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (member (unwrap! (map-get? governance-members tx-sender) ERR-NOT-AUTHORIZED))
        (existing-vote (map-get? votes { proposal-id: proposal-id, voter: tx-sender }))
    )
        (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
        (asserts! (<= block-height (get ends-at proposal)) ERR-VOTING-CLOSED)
        
        (let ((voting-power (get voting-power member)))
            (map-set votes 
                { proposal-id: proposal-id, voter: tx-sender }
                {
                    vote: vote-for,
                    voting-power: voting-power,
                    timestamp: block-height
                }
            )
            (map-set proposals proposal-id
                (merge proposal {
                    votes-for: (if vote-for 
                        (+ (get votes-for proposal) voting-power)
                        (get votes-for proposal)
                    ),
                    votes-against: (if vote-for
                        (get votes-against proposal)
                        (+ (get votes-against proposal) voting-power)
                    ),
                    total-votes: (+ (get total-votes proposal) voting-power)
                })
            )
            (map-set governance-members tx-sender
                (merge member { votes-cast: (+ (get votes-cast member) u1) })
            )
            (ok true)
        )
    )
)

(define-public (execute-proposal (proposal-id uint))
    (let ((proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND)))
        (asserts! (> block-height (get ends-at proposal)) ERR-VOTING-CLOSED)
        (asserts! (not (get executed proposal)) ERR-NOT-AUTHORIZED)
        
        ;; Check if proposal passed
        (let (
            (total-voting-power (* (var-get total-members) u10)) ;; Estimate
            (participation-rate (/ (* (get total-votes proposal) u100) total-voting-power))
            (approval-rate (if (> (get total-votes proposal) u0)
                (/ (* (get votes-for proposal) u100) (get total-votes proposal))
                u0
            ))
        )
            (if (and (>= participation-rate QUORUM-THRESHOLD) (> approval-rate u50))
                (begin
                    ;; Execute based on proposal type
                    (if (is-eq (get proposal-type proposal) u1) ;; Verification
                        (try! (verify-identity-internal (get subject proposal)))
                        (if (is-eq (get proposal-type proposal) u2) ;; Reputation change
                            (try! (adjust-reputation-internal 
                                (get subject proposal) 
                                (get reputation-delta (unwrap! (get parameters proposal) ERR-PROPOSAL-NOT-FOUND))
                            ))
                            true ;; Other proposal types
                        )
                    )
                    (map-set proposals proposal-id
                        (merge proposal { executed: true })
                    )
                    (ok true)
                )
                (ok false) ;; Proposal failed
            )
        )
    )
)

;; Internal functions
(define-private (verify-identity-internal (user principal))
    (let ((identity (unwrap! (map-get? identities user) ERR-IDENTITY-NOT-FOUND)))
        (map-set identities user
            (merge identity { verified: true, verification-level: u2 })
        )
        (ok true)
    )
)

(define-private (adjust-reputation-internal (user principal) (delta int))
    (let ((identity (unwrap! (map-get? identities user) ERR-IDENTITY-NOT-FOUND)))
        (let ((current-rep (get reputation identity)))
            (map-set identities user
                (merge identity { 
                    reputation: (if (>= delta 0)
                        (+ current-rep (to-uint delta))
                        (if (>= current-rep (to-uint (- delta)))
                            (- current-rep (to-uint (- delta)))
                            u0
                        )
                    )
                })
            )
            (ok true)
        )
    )
)

;; Public identity functions
(define-public (create-identity (did (string-ascii 256)))
    (begin
        (asserts! (is-none (map-get? identities tx-sender)) ERR-NOT-AUTHORIZED)
        (map-set identities tx-sender {
            did: did,
            reputation: u100,
            verified: false,
            created-at: block-height,
            verification-level: u0
        })
        (ok true)
    )
)

;; Read functions
(define-read-only (get-identity (user principal))
    (map-get? identities user)
)

(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-governance-member (member principal))
    (map-get? governance-members member)
)

(define-read-only (get-total-members)
    (var-get total-members)
)