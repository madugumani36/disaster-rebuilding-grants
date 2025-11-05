;; Tokenized Disaster Rebuilding Grants System
;; Funds released progressively as rebuilding progress is confirmed by validators

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-invalid-stage (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-insufficient-funds (err u106))
(define-constant err-stage-not-approved (err u107))
(define-constant err-already-validated (err u108))
(define-constant err-not-validator (err u109))
(define-constant err-project-completed (err u110))
(define-constant err-project-cancelled (err u111))
(define-constant err-invalid-percentage (err u112))
(define-constant err-minimum-validators (err u113))
(define-constant err-already-voted (err u114))

;; Data Variables
(define-data-var next-project-id uint u1)
(define-data-var next-validator-id uint u1)
(define-data-var total-grants-distributed uint u0)
(define-data-var active-projects-count uint u0)
(define-data-var minimum-validators-required uint u3)

;; Project status enum
(define-constant status-pending u0)
(define-constant status-active u1)
(define-constant status-completed u2)
(define-constant status-cancelled u3)

;; Rebuilding stage types
(define-constant stage-foundation u0)
(define-constant stage-structure u1)
(define-constant stage-roofing u2)
(define-constant stage-utilities u3)
(define-constant stage-finishing u4)
(define-constant stage-inspection u5)

;; Data Maps
(define-map projects
  { project-id: uint }
  {
    applicant: principal,
    location: (string-ascii 100),
    disaster-type: (string-ascii 50),
    total-grant-amount: uint,
    released-amount: uint,
    current-stage: uint,
    status: uint,
    application-timestamp: uint,
    completion-timestamp: uint,
    description: (string-utf8 500)
  }
)

(define-map project-stages
  { project-id: uint, stage: uint }
  {
    stage-name: (string-ascii 50),
    allocated-amount: uint,
    disbursed-amount: uint,
    percentage: uint,
    is-approved: bool,
    approval-count: uint,
    approval-timestamp: uint,
    completion-evidence: (string-utf8 200)
  }
)

(define-map validators
  { validator-id: uint }
  {
    validator-address: principal,
    total-validations: uint,
    reputation-score: uint,
    is-active: bool,
    registered-timestamp: uint,
    specialization: (string-ascii 50)
  }
)

(define-map validator-votes
  { project-id: uint, stage: uint, validator: principal }
  {
    approved: bool,
    vote-timestamp: uint,
    notes: (string-utf8 200)
  }
)

(define-map project-validators
  { project-id: uint, validator: principal }
  { assigned: bool, assignment-timestamp: uint }
)

(define-map applicant-projects
  { applicant: principal }
  { project-count: uint, total-received: uint }
)

(define-map grant-pool
  { pool-id: uint }
  { available-balance: uint, total-deposited: uint }
)

;; Initialize grant pool
(map-set grant-pool { pool-id: u0 } { available-balance: u0, total-deposited: u0 })

;; Read-only functions
(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-project-stage (project-id uint) (stage uint))
  (map-get? project-stages { project-id: project-id, stage: stage })
)

(define-read-only (get-validator (validator-id uint))
  (map-get? validators { validator-id: validator-id })
)

(define-read-only (get-validator-vote (project-id uint) (stage uint) (validator principal))
  (map-get? validator-votes { project-id: project-id, stage: stage, validator: validator })
)

(define-read-only (is-project-validator (project-id uint) (validator principal))
  (default-to false
    (get assigned (map-get? project-validators { project-id: project-id, validator: validator }))
  )
)

(define-read-only (get-applicant-stats (applicant principal))
  (map-get? applicant-projects { applicant: applicant })
)

(define-read-only (get-grant-pool-balance)
  (get available-balance (unwrap! (map-get? grant-pool { pool-id: u0 }) u0))
)

(define-read-only (get-total-grants-distributed)
  (var-get total-grants-distributed)
)

(define-read-only (get-active-projects-count)
  (var-get active-projects-count)
)

(define-read-only (get-next-project-id)
  (var-get next-project-id)
)

(define-read-only (calculate-stage-amount (total-amount uint) (percentage uint))
  (/ (* total-amount percentage) u100)
)

;; Public functions

;; Deposit funds into grant pool (owner only)
(define-public (deposit-to-grant-pool (amount uint))
  (let
    (
      (current-pool (unwrap! (map-get? grant-pool { pool-id: u0 }) err-not-found))
      (new-balance (+ (get available-balance current-pool) amount))
      (new-total (+ (get total-deposited current-pool) amount))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set grant-pool
      { pool-id: u0 }
      { available-balance: new-balance, total-deposited: new-total }
    )
    (ok new-balance)
  )
)

;; Register a new validator
(define-public (register-validator (validator-address principal) (specialization (string-ascii 50)))
  (let
    ((validator-id (var-get next-validator-id)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set validators
      { validator-id: validator-id }
      {
        validator-address: validator-address,
        total-validations: u0,
        reputation-score: u100,
        is-active: true,
        registered-timestamp: stacks-block-height,
        specialization: specialization
      }
    )
    (var-set next-validator-id (+ validator-id u1))
    (ok validator-id)
  )
)

;; Apply for disaster rebuilding grant
(define-public (apply-for-grant
  (location (string-ascii 100))
  (disaster-type (string-ascii 50))
  (total-amount uint)
  (description (string-utf8 500))
)
  (let
    (
      (project-id (var-get next-project-id))
      (pool-balance (get-grant-pool-balance))
    )
    (asserts! (> total-amount u0) err-invalid-amount)
    (asserts! (<= total-amount pool-balance) err-insufficient-funds)
    (map-set projects
      { project-id: project-id }
      {
        applicant: tx-sender,
        location: location,
        disaster-type: disaster-type,
        total-grant-amount: total-amount,
        released-amount: u0,
        current-stage: u0,
        status: status-pending,
        application-timestamp: stacks-block-height,
        completion-timestamp: u0,
        description: description
      }
    )
    (var-set next-project-id (+ project-id u1))
    (ok project-id)
  )
)

;; Approve project and initialize stages (owner only)
(define-public (approve-project-with-stages
  (project-id uint)
  (stage-percentages (list 6 uint))
)
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (total-amount (get total-grant-amount project))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status project) status-pending) err-invalid-stage)
    (asserts! (is-eq (len stage-percentages) u6) err-invalid-percentage)
    (asserts! (is-eq (fold + stage-percentages u0) u100) err-invalid-percentage)
    
    ;; Initialize all stages
    (map-set project-stages
      { project-id: project-id, stage: stage-foundation }
      {
        stage-name: "Foundation",
        allocated-amount: (calculate-stage-amount total-amount (unwrap-panic (element-at stage-percentages u0))),
        disbursed-amount: u0,
        percentage: (unwrap-panic (element-at stage-percentages u0)),
        is-approved: false,
        approval-count: u0,
        approval-timestamp: u0,
        completion-evidence: u""
      }
    )
    (map-set project-stages
      { project-id: project-id, stage: stage-structure }
      {
        stage-name: "Structure",
        allocated-amount: (calculate-stage-amount total-amount (unwrap-panic (element-at stage-percentages u1))),
        disbursed-amount: u0,
        percentage: (unwrap-panic (element-at stage-percentages u1)),
        is-approved: false,
        approval-count: u0,
        approval-timestamp: u0,
        completion-evidence: u""
      }
    )
    (map-set project-stages
      { project-id: project-id, stage: stage-roofing }
      {
        stage-name: "Roofing",
        allocated-amount: (calculate-stage-amount total-amount (unwrap-panic (element-at stage-percentages u2))),
        disbursed-amount: u0,
        percentage: (unwrap-panic (element-at stage-percentages u2)),
        is-approved: false,
        approval-count: u0,
        approval-timestamp: u0,
        completion-evidence: u""
      }
    )
    (map-set project-stages
      { project-id: project-id, stage: stage-utilities }
      {
        stage-name: "Utilities",
        allocated-amount: (calculate-stage-amount total-amount (unwrap-panic (element-at stage-percentages u3))),
        disbursed-amount: u0,
        percentage: (unwrap-panic (element-at stage-percentages u3)),
        is-approved: false,
        approval-count: u0,
        approval-timestamp: u0,
        completion-evidence: u""
      }
    )
    (map-set project-stages
      { project-id: project-id, stage: stage-finishing }
      {
        stage-name: "Finishing",
        allocated-amount: (calculate-stage-amount total-amount (unwrap-panic (element-at stage-percentages u4))),
        disbursed-amount: u0,
        percentage: (unwrap-panic (element-at stage-percentages u4)),
        is-approved: false,
        approval-count: u0,
        approval-timestamp: u0,
        completion-evidence: u""
      }
    )
    (map-set project-stages
      { project-id: project-id, stage: stage-inspection }
      {
        stage-name: "Inspection",
        allocated-amount: (calculate-stage-amount total-amount (unwrap-panic (element-at stage-percentages u5))),
        disbursed-amount: u0,
        percentage: (unwrap-panic (element-at stage-percentages u5)),
        is-approved: false,
        approval-count: u0,
        approval-timestamp: u0,
        completion-evidence: u""
      }
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project { status: status-active })
    )
    (var-set active-projects-count (+ (var-get active-projects-count) u1))
    (ok true)
  )
)

;; Assign validator to project
(define-public (assign-validator-to-project (project-id uint) (validator principal))
  (let
    ((project (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status project) status-active) err-invalid-stage)
    (map-set project-validators
      { project-id: project-id, validator: validator }
      { assigned: true, assignment-timestamp: stacks-block-height }
    )
    (ok true)
  )
)

;; Submit stage completion evidence
(define-public (submit-stage-completion
  (project-id uint)
  (stage uint)
  (evidence (string-utf8 200))
)
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (stage-data (unwrap! (map-get? project-stages { project-id: project-id, stage: stage }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get applicant project)) err-unauthorized)
    (asserts! (is-eq (get status project) status-active) err-project-completed)
    (asserts! (is-eq (get current-stage project) stage) err-invalid-stage)
    (map-set project-stages
      { project-id: project-id, stage: stage }
      (merge stage-data { completion-evidence: evidence })
    )
    (ok true)
  )
)

;; Validator votes on stage completion
(define-public (vote-stage-completion
  (project-id uint)
  (stage uint)
  (approved bool)
  (notes (string-utf8 200))
)
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (stage-data (unwrap! (map-get? project-stages { project-id: project-id, stage: stage }) err-not-found))
      (existing-vote (map-get? validator-votes { project-id: project-id, stage: stage, validator: tx-sender }))
    )
    (asserts! (is-project-validator project-id tx-sender) err-not-validator)
    (asserts! (is-eq (get status project) status-active) err-project-completed)
    (asserts! (is-none existing-vote) err-already-voted)
    (asserts! (> (len (get completion-evidence stage-data)) u0) err-stage-not-approved)
    
    (map-set validator-votes
      { project-id: project-id, stage: stage, validator: tx-sender }
      {
        approved: approved,
        vote-timestamp: stacks-block-height,
        notes: notes
      }
    )
    
    (if approved
      (map-set project-stages
        { project-id: project-id, stage: stage }
        (merge stage-data { approval-count: (+ (get approval-count stage-data) u1) })
      )
      true
    )
    (ok true)
  )
)

;; Disburse funds for approved stage
(define-public (disburse-stage-funds (project-id uint) (stage uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (stage-data (unwrap! (map-get? project-stages { project-id: project-id, stage: stage }) err-not-found))
      (pool (unwrap! (map-get? grant-pool { pool-id: u0 }) err-not-found))
      (disburse-amount (get allocated-amount stage-data))
      (min-validators (var-get minimum-validators-required))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status project) status-active) err-project-completed)
    (asserts! (is-eq (get current-stage project) stage) err-invalid-stage)
    (asserts! (>= (get approval-count stage-data) min-validators) err-minimum-validators)
    (asserts! (is-eq (get disbursed-amount stage-data) u0) err-already-validated)
    (asserts! (>= (get available-balance pool) disburse-amount) err-insufficient-funds)
    
    ;; Transfer funds
    (try! (as-contract (stx-transfer? disburse-amount tx-sender (get applicant project))))
    
    ;; Update stage
    (map-set project-stages
      { project-id: project-id, stage: stage }
      (merge stage-data {
        disbursed-amount: disburse-amount,
        is-approved: true,
        approval-timestamp: stacks-block-height
      })
    )
    
    ;; Update project
    (map-set projects
      { project-id: project-id }
      (merge project {
        released-amount: (+ (get released-amount project) disburse-amount),
        current-stage: (+ stage u1)
      })
    )
    
    ;; Update pool
    (map-set grant-pool
      { pool-id: u0 }
      { available-balance: (- (get available-balance pool) disburse-amount),
        total-deposited: (get total-deposited pool) }
    )
    
    ;; Update statistics
    (var-set total-grants-distributed (+ (var-get total-grants-distributed) disburse-amount))
    
    ;; Update applicant stats
    (match (map-get? applicant-projects { applicant: (get applicant project) })
      stats (map-set applicant-projects
              { applicant: (get applicant project) }
              { project-count: (get project-count stats),
                total-received: (+ (get total-received stats) disburse-amount) })
      (map-set applicant-projects
        { applicant: (get applicant project) }
        { project-count: u1, total-received: disburse-amount })
    )
    
    ;; Check if project is complete
    (if (is-eq (+ stage u1) u6)
      (begin
        (map-set projects
          { project-id: project-id }
          (merge project {
            status: status-completed,
            completion-timestamp: stacks-block-height
          })
        )
        (var-set active-projects-count (- (var-get active-projects-count) u1))
      )
      true
    )
    (ok disburse-amount)
  )
)

;; Cancel project (owner only)
(define-public (cancel-project (project-id uint) (reason (string-utf8 200)))
  (let
    ((project (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status project) status-active) err-project-completed)
    (map-set projects
      { project-id: project-id }
      (merge project { status: status-cancelled })
    )
    (var-set active-projects-count (- (var-get active-projects-count) u1))
    (ok true)
  )
)

;; Update minimum validators required
(define-public (set-minimum-validators (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-minimum u0) err-invalid-amount)
    (var-set minimum-validators-required new-minimum)
    (ok true)
  )
)

;; title: disaster-grant-system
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

