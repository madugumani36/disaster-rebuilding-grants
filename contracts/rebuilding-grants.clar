;; Disaster Rebuilding Grants Contract
;; Manages milestone-based fund distribution for disaster recovery projects

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-milestone-not-validated (err u107))
(define-constant err-already-validated (err u108))
(define-constant err-already-disbursed (err u109))
(define-constant err-invalid-milestone (err u110))

;; Disaster status constants
(define-constant status-registered u1)
(define-constant status-assessment-complete u2)
(define-constant status-grants-allocated u3)
(define-constant status-rebuilding u4)
(define-constant status-completed u5)

;; Data Variables
(define-data-var disaster-nonce uint u0)
(define-data-var grant-nonce uint u0)
(define-data-var milestone-nonce uint u0)
(define-data-var total-fund-pool uint u0)
(define-data-var total-allocated-funds uint u0)
(define-data-var total-disbursed-funds uint u0)

;; Data Maps
(define-map disasters
  uint
  {
    location: (string-ascii 100),
    disaster-type: (string-ascii 50),
    severity-level: uint,
    affected-population: uint,
    estimated-damage: uint,
    registered-at: uint,
    status: uint,
    registered-by: principal
  }
)

(define-map grants
  uint
  {
    disaster-id: uint,
    recipient: principal,
    total-amount: uint,
    disbursed-amount: uint,
    milestone-count: uint,
    validated-milestones: uint,
    allocated-at: uint,
    status: uint
  }
)

(define-map milestones
  uint
  {
    grant-id: uint,
    description: (string-ascii 200),
    required-amount: uint,
    validation-required: bool,
    validated: bool,
    validated-by: (optional principal),
    validated-at: (optional uint),
    disbursed: bool,
    disbursed-at: (optional uint),
    sequence-number: uint
  }
)

(define-map validators principal bool)

(define-map disaster-grants
  { disaster-id: uint, grant-index: uint }
  uint
)

(define-map grant-milestones
  { grant-id: uint, milestone-index: uint }
  uint
)

(define-map disbursement-history
  uint
  {
    grant-id: uint,
    milestone-id: uint,
    amount: uint,
    recipient: principal,
    disbursed-at: uint,
    disbursed-by: principal
  }
)

(define-data-var disbursement-nonce uint u0)

;; Read-only functions
(define-read-only (get-disaster (disaster-id uint))
  (map-get? disasters disaster-id)
)

(define-read-only (get-grant (grant-id uint))
  (map-get? grants grant-id)
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

(define-read-only (is-validator (account principal))
  (default-to false (map-get? validators account))
)

(define-read-only (get-fund-pool-status)
  {
    total-pool: (var-get total-fund-pool),
    allocated: (var-get total-allocated-funds),
    disbursed: (var-get total-disbursed-funds),
    available: (- (var-get total-fund-pool) (var-get total-allocated-funds))
  }
)

(define-read-only (get-disaster-grant (disaster-id uint) (grant-index uint))
  (map-get? disaster-grants { disaster-id: disaster-id, grant-index: grant-index })
)

(define-read-only (get-grant-milestone (grant-id uint) (milestone-index uint))
  (map-get? grant-milestones { grant-id: grant-id, milestone-index: milestone-index })
)

(define-read-only (get-disbursement-record (disbursement-id uint))
  (map-get? disbursement-history disbursement-id)
)

(define-read-only (get-contract-stats)
  {
    total-disasters: (var-get disaster-nonce),
    total-grants: (var-get grant-nonce),
    total-milestones: (var-get milestone-nonce),
    total-disbursements: (var-get disbursement-nonce),
    fund-pool: (var-get total-fund-pool),
    allocated-funds: (var-get total-allocated-funds),
    disbursed-funds: (var-get total-disbursed-funds)
  }
)

;; Private functions
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

;; Public functions
(define-public (add-validator (validator principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set validators validator true))
  )
)

(define-public (remove-validator (validator principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (map-set validators validator false))
  )
)

(define-public (deposit-to-fund-pool (amount uint))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set total-fund-pool (+ (var-get total-fund-pool) amount))
    (ok true)
  )
)

(define-public (register-disaster 
    (location (string-ascii 100))
    (disaster-type (string-ascii 50))
    (severity-level uint)
    (affected-population uint)
    (estimated-damage uint)
  )
  (let
    (
      (disaster-id (+ (var-get disaster-nonce) u1))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> severity-level u0) err-invalid-amount)
    (asserts! (> estimated-damage u0) err-invalid-amount)
    (map-set disasters disaster-id
      {
        location: location,
        disaster-type: disaster-type,
        severity-level: severity-level,
        affected-population: affected-population,
        estimated-damage: estimated-damage,
        registered-at: stacks-block-height,
        status: status-registered,
        registered-by: tx-sender
      }
    )
    (var-set disaster-nonce disaster-id)
    (ok disaster-id)
  )
)

(define-public (update-disaster-status (disaster-id uint) (new-status uint))
  (let
    (
      (disaster (unwrap! (map-get? disasters disaster-id) err-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (<= new-status status-completed) err-invalid-status)
    (map-set disasters disaster-id
      (merge disaster { status: new-status })
    )
    (ok true)
  )
)

(define-public (allocate-grant 
    (disaster-id uint)
    (recipient principal)
    (total-amount uint)
  )
  (let
    (
      (grant-id (+ (var-get grant-nonce) u1))
      (disaster (unwrap! (map-get? disasters disaster-id) err-not-found))
      (available-funds (- (var-get total-fund-pool) (var-get total-allocated-funds)))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> total-amount u0) err-invalid-amount)
    (asserts! (>= available-funds total-amount) err-insufficient-funds)
    (map-set grants grant-id
      {
        disaster-id: disaster-id,
        recipient: recipient,
        total-amount: total-amount,
        disbursed-amount: u0,
        milestone-count: u0,
        validated-milestones: u0,
        allocated-at: stacks-block-height,
        status: u1
      }
    )
    (var-set grant-nonce grant-id)
    (var-set total-allocated-funds (+ (var-get total-allocated-funds) total-amount))
    (ok grant-id)
  )
)

(define-public (add-milestone
    (grant-id uint)
    (description (string-ascii 200))
    (required-amount uint)
  )
  (let
    (
      (milestone-id (+ (var-get milestone-nonce) u1))
      (grant (unwrap! (map-get? grants grant-id) err-not-found))
      (new-milestone-count (+ (get milestone-count grant) u1))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> required-amount u0) err-invalid-amount)
    (map-set milestones milestone-id
      {
        grant-id: grant-id,
        description: description,
        required-amount: required-amount,
        validation-required: true,
        validated: false,
        validated-by: none,
        validated-at: none,
        disbursed: false,
        disbursed-at: none,
        sequence-number: new-milestone-count
      }
    )
    (map-set grant-milestones 
      { grant-id: grant-id, milestone-index: new-milestone-count }
      milestone-id
    )
    (map-set grants grant-id
      (merge grant { milestone-count: new-milestone-count })
    )
    (var-set milestone-nonce milestone-id)
    (ok milestone-id)
  )
)

(define-public (validate-milestone (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones milestone-id) err-not-found))
      (grant (unwrap! (map-get? grants (get grant-id milestone)) err-not-found))
      (new-validated-count (+ (get validated-milestones grant) u1))
    )
    (asserts! (or (is-contract-owner) (is-validator tx-sender)) err-unauthorized)
    (asserts! (not (get validated milestone)) err-already-validated)
    (map-set milestones milestone-id
      (merge milestone {
        validated: true,
        validated-by: (some tx-sender),
        validated-at: (some stacks-block-height)
      })
    )
    (map-set grants (get grant-id milestone)
      (merge grant { validated-milestones: new-validated-count })
    )
    (ok true)
  )
)

(define-public (release-funds (milestone-id uint))
  (let
    (
      (milestone (unwrap! (map-get? milestones milestone-id) err-not-found))
      (grant (unwrap! (map-get? grants (get grant-id milestone)) err-not-found))
      (disbursement-id (+ (var-get disbursement-nonce) u1))
      (amount (get required-amount milestone))
      (recipient (get recipient grant))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (get validated milestone) err-milestone-not-validated)
    (asserts! (not (get disbursed milestone)) err-already-disbursed)
    (asserts! (<= (+ (get disbursed-amount grant) amount) (get total-amount grant)) err-insufficient-funds)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (map-set milestones milestone-id
      (merge milestone {
        disbursed: true,
        disbursed-at: (some stacks-block-height)
      })
    )
    (map-set grants (get grant-id milestone)
      (merge grant {
        disbursed-amount: (+ (get disbursed-amount grant) amount)
      })
    )
    (map-set disbursement-history disbursement-id
      {
        grant-id: (get grant-id milestone),
        milestone-id: milestone-id,
        amount: amount,
        recipient: recipient,
        disbursed-at: stacks-block-height,
        disbursed-by: tx-sender
      }
    )
    (var-set disbursement-nonce disbursement-id)
    (var-set total-disbursed-funds (+ (var-get total-disbursed-funds) amount))
    (ok true)
  )
)

;; title: rebuilding-grants
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

