;; title: CharityScore
;; version: 1.0.0
;; summary: Charity reputation scoring system
;; description: A comprehensive charity reputation contract measuring transparency,
;;              fund utilization efficiency, and impact delivery with third-party
;;              auditor integration and scoring locks.

;; ============================================
;; CONSTANTS
;; ============================================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CHARITY-NOT-FOUND (err u101))
(define-constant ERR-CHARITY-ALREADY-EXISTS (err u102))
(define-constant ERR-SCORE-LOCKED (err u103))
(define-constant ERR-INVALID-SCORE (err u104))
(define-constant ERR-AUDITOR-NOT-REGISTERED (err u105))
(define-constant ERR-AUDITOR-ALREADY-EXISTS (err u106))
(define-constant ERR-CANNOT-LOCK-UNSCORED (err u107))
(define-constant ERR-INVALID-PERIOD (err u108))

;; Score boundaries (0-100 scale)
(define-constant MIN-SCORE u0)
(define-constant MAX-SCORE u100)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Total registered charities
(define-data-var total-charities uint u0)

;; Total registered auditors
(define-data-var total-auditors uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Charity information
(define-map charities
    { charity-id: uint }
    {
        name: (string-ascii 64),
        wallet: principal,
        registered-at: uint,
        is-active: bool
    }
)

;; Charity ID lookup by wallet
(define-map charity-by-wallet
    { wallet: principal }
    { charity-id: uint }
)

;; Charity scores - core reputation metrics
(define-map charity-scores
    { charity-id: uint }
    {
        transparency-score: uint,         ;; Disclosure & reporting quality (0-100)
        fund-utilization-score: uint,     ;; Efficiency of fund usage (0-100)
        impact-score: uint,               ;; Actual outcome delivery (0-100)
        overall-score: uint,              ;; Weighted average (0-100)
        last-updated: uint,
        total-audits: uint
    }
)

;; Score locks - prevents score manipulation after finalization
(define-map score-locks
    { charity-id: uint, period: uint }
    {
        is-locked: bool,
        locked-at: uint,
        locked-by: principal,
        final-score: uint
    }
)

;; Registered auditors
(define-map auditors
    { auditor: principal }
    {
        name: (string-ascii 64),
        registered-at: uint,
        is-active: bool,
        total-audits: uint
    }
)

;; Individual audit records
(define-map audit-records
    { charity-id: uint, auditor: principal, period: uint }
    {
        transparency-score: uint,
        fund-utilization-score: uint,
        impact-score: uint,
        submitted-at: uint,
        notes-hash: (buff 32)
    }
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Validate score is within bounds
(define-private (is-valid-score (score uint))
    (and (>= score MIN-SCORE) (<= score MAX-SCORE))
)

;; Calculate weighted overall score
(define-private (calculate-overall-score
    (transparency uint)
    (fund-utilization uint)
    (impact uint))
    ;; Weights: Transparency 30%, Fund Utilization 35%, Impact 35%
    (/ (+ (+ (* transparency u30) (* fund-utilization u35)) (* impact u35)) u100)
)

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is registered auditor
(define-private (is-registered-auditor (auditor principal))
    (match (map-get? auditors { auditor: auditor })
        auditor-data (get is-active auditor-data)
        false
    )
)

;; Check if score is locked for a period
(define-private (is-score-locked (charity-id uint) (period uint))
    (match (map-get? score-locks { charity-id: charity-id, period: period })
        lock-data (get is-locked lock-data)
        false
    )
)

;; ============================================
;; PUBLIC FUNCTIONS - ADMIN
;; ============================================

;; Register a new charity (admin only)
(define-public (register-charity (name (string-ascii 64)) (wallet principal))
    (let
        (
            (new-id (+ (var-get total-charities) u1))
        )
        ;; Only contract owner can register charities
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        ;; Check charity doesn't already exist
        (asserts! (is-none (map-get? charity-by-wallet { wallet: wallet })) ERR-CHARITY-ALREADY-EXISTS)

        ;; Register the charity
        (map-set charities
            { charity-id: new-id }
            {
                name: name,
                wallet: wallet,
                registered-at: stacks-block-height,
                is-active: true
            }
        )

        ;; Set wallet lookup
        (map-set charity-by-wallet
            { wallet: wallet }
            { charity-id: new-id }
        )

        ;; Initialize scores to zero
        (map-set charity-scores
            { charity-id: new-id }
            {
                transparency-score: u0,
                fund-utilization-score: u0,
                impact-score: u0,
                overall-score: u0,
                last-updated: stacks-block-height,
                total-audits: u0
            }
        )

        ;; Update total
        (var-set total-charities new-id)
        (ok new-id)
    )
)

;; Register a new auditor (admin only)
(define-public (register-auditor (auditor principal) (name (string-ascii 64)))
    (begin
        ;; Only contract owner can register auditors
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        ;; Check auditor doesn't already exist
        (asserts! (is-none (map-get? auditors { auditor: auditor })) ERR-AUDITOR-ALREADY-EXISTS)

        ;; Register the auditor
        (map-set auditors
            { auditor: auditor }
            {
                name: name,
                registered-at: stacks-block-height,
                is-active: true,
                total-audits: u0
            }
        )

        (var-set total-auditors (+ (var-get total-auditors) u1))
        (ok true)
    )
)

;; Deactivate an auditor (admin only)
(define-public (deactivate-auditor (auditor principal))
    (let
        (
            (auditor-data (unwrap! (map-get? auditors { auditor: auditor }) ERR-AUDITOR-NOT-REGISTERED))
        )
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

        (map-set auditors
            { auditor: auditor }
            (merge auditor-data { is-active: false })
        )
        (ok true)
    )
)

;; Reactivate an auditor (admin only)
(define-public (reactivate-auditor (auditor principal))
    (let
        (
            (auditor-data (unwrap! (map-get? auditors { auditor: auditor }) ERR-AUDITOR-NOT-REGISTERED))
        )
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

        (map-set auditors
            { auditor: auditor }
            (merge auditor-data { is-active: true })
        )
        (ok true)
    )
)

;; Deactivate a charity (admin only)
(define-public (deactivate-charity (charity-id uint))
    (let
        (
            (charity-data (unwrap! (map-get? charities { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
        )
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

        (map-set charities
            { charity-id: charity-id }
            (merge charity-data { is-active: false })
        )
        (ok true)
    )
)

;; ============================================
;; PUBLIC FUNCTIONS - AUDITOR
;; ============================================

;; Submit audit scores for a charity (auditor only)
(define-public (submit-audit
    (charity-id uint)
    (period uint)
    (transparency uint)
    (fund-utilization uint)
    (impact uint)
    (notes-hash (buff 32)))
    (let
        (
            (charity-data (unwrap! (map-get? charities { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
            (current-scores (unwrap! (map-get? charity-scores { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
            (auditor-data (unwrap! (map-get? auditors { auditor: tx-sender }) ERR-AUDITOR-NOT-REGISTERED))
            (new-overall (calculate-overall-score transparency fund-utilization impact))
        )
        ;; Verify auditor is active
        (asserts! (get is-active auditor-data) ERR-NOT-AUTHORIZED)
        ;; Verify charity is active
        (asserts! (get is-active charity-data) ERR-CHARITY-NOT-FOUND)
        ;; Verify scores are valid
        (asserts! (is-valid-score transparency) ERR-INVALID-SCORE)
        (asserts! (is-valid-score fund-utilization) ERR-INVALID-SCORE)
        (asserts! (is-valid-score impact) ERR-INVALID-SCORE)
        ;; Verify period is not locked
        (asserts! (not (is-score-locked charity-id period)) ERR-SCORE-LOCKED)
        ;; Verify period is valid (not in the future)
        (asserts! (<= period stacks-block-height) ERR-INVALID-PERIOD)

        ;; Record the individual audit
        (map-set audit-records
            { charity-id: charity-id, auditor: tx-sender, period: period }
            {
                transparency-score: transparency,
                fund-utilization-score: fund-utilization,
                impact-score: impact,
                submitted-at: stacks-block-height,
                notes-hash: notes-hash
            }
        )

        ;; Update charity's aggregate scores (using latest audit)
        (map-set charity-scores
            { charity-id: charity-id }
            {
                transparency-score: transparency,
                fund-utilization-score: fund-utilization,
                impact-score: impact,
                overall-score: new-overall,
                last-updated: stacks-block-height,
                total-audits: (+ (get total-audits current-scores) u1)
            }
        )

        ;; Update auditor's audit count
        (map-set auditors
            { auditor: tx-sender }
            (merge auditor-data { total-audits: (+ (get total-audits auditor-data) u1) })
        )

        (ok new-overall)
    )
)

;; Lock scores for a specific period (auditor only)
(define-public (lock-score (charity-id uint) (period uint))
    (let
        (
            (current-scores (unwrap! (map-get? charity-scores { charity-id: charity-id }) ERR-CHARITY-NOT-FOUND))
        )
        ;; Verify caller is active auditor
        (asserts! (is-registered-auditor tx-sender) ERR-NOT-AUTHORIZED)
        ;; Verify score is not already locked
        (asserts! (not (is-score-locked charity-id period)) ERR-SCORE-LOCKED)
        ;; Verify charity has been audited at least once
        (asserts! (> (get total-audits current-scores) u0) ERR-CANNOT-LOCK-UNSCORED)

        ;; Create the lock
        (map-set score-locks
            { charity-id: charity-id, period: period }
            {
                is-locked: true,
                locked-at: stacks-block-height,
                locked-by: tx-sender,
                final-score: (get overall-score current-scores)
            }
        )

        (ok true)
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get charity information
(define-read-only (get-charity (charity-id uint))
    (map-get? charities { charity-id: charity-id })
)

;; Get charity ID by wallet
(define-read-only (get-charity-id-by-wallet (wallet principal))
    (map-get? charity-by-wallet { wallet: wallet })
)

;; Get charity scores
(define-read-only (get-charity-scores (charity-id uint))
    (map-get? charity-scores { charity-id: charity-id })
)

;; Get overall score only
(define-read-only (get-overall-score (charity-id uint))
    (match (map-get? charity-scores { charity-id: charity-id })
        scores (some (get overall-score scores))
        none
    )
)

;; Get auditor information
(define-read-only (get-auditor (auditor principal))
    (map-get? auditors { auditor: auditor })
)

;; Check if auditor is active
(define-read-only (is-auditor-active (auditor principal))
    (is-registered-auditor auditor)
)

;; Get audit record
(define-read-only (get-audit-record (charity-id uint) (auditor principal) (period uint))
    (map-get? audit-records { charity-id: charity-id, auditor: auditor, period: period })
)

;; Get score lock status
(define-read-only (get-score-lock (charity-id uint) (period uint))
    (map-get? score-locks { charity-id: charity-id, period: period })
)

;; Check if score is locked for period
(define-read-only (is-period-locked (charity-id uint) (period uint))
    (is-score-locked charity-id period)
)

;; Get total registered charities
(define-read-only (get-total-charities)
    (var-get total-charities)
)

;; Get total registered auditors
(define-read-only (get-total-auditors)
    (var-get total-auditors)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)

;; Calculate score for given values (helper for frontend)
(define-read-only (calculate-score (transparency uint) (fund-utilization uint) (impact uint))
    (if (and (and (is-valid-score transparency) (is-valid-score fund-utilization)) (is-valid-score impact))
        (some (calculate-overall-score transparency fund-utilization impact))
        none
    )
)
