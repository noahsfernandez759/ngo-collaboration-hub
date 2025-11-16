;; NGO Collaboration Hub Smart Contract
;; Enables transparent collaboration between NGOs on joint projects

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-project-not-active (err u105))
(define-constant err-milestone-not-pending (err u106))
(define-constant err-already-validated (err u107))
(define-constant err-not-partner (err u108))
(define-constant err-insufficient-validations (err u109))
(define-constant err-already-completed (err u110))

;; Data Variables
(define-data-var organization-counter uint u0)
(define-data-var project-counter uint u0)
(define-data-var milestone-counter uint u0)
(define-data-var data-submission-counter uint u0)

;; Data Maps

;; Organization registry
(define-map organizations
  { org-id: uint }
  {
    wallet: principal,
    name: (string-ascii 100),
    mission: (string-utf8 500),
    registration-block: uint,
    reputation-score: uint,
    active-projects: uint,
    completed-projects: uint,
    total-contributions: uint,
    is-active: bool
  }
)

;; Reverse lookup for organization by wallet
(define-map wallet-to-org-id
  { wallet: principal }
  { org-id: uint }
)

;; Project registry
(define-map projects
  { project-id: uint }
  {
    title: (string-utf8 200),
    description: (string-utf8 1000),
    lead-org-id: uint,
    created-block: uint,
    start-block: uint,
    end-block: uint,
    total-budget: uint,
    funds-allocated: uint,
    partner-count: uint,
    milestone-count: uint,
    completed-milestones: uint,
    status: (string-ascii 20),
    impact-score: uint
  }
)

;; Project partnerships
(define-map project-partners
  { project-id: uint, org-id: uint }
  {
    joined-block: uint,
    contribution-amount: uint,
    role: (string-ascii 50),
    is-active: bool
  }
)

;; Milestone tracking
(define-map milestones
  { milestone-id: uint }
  {
    project-id: uint,
    title: (string-utf8 200),
    description: (string-utf8 500),
    target-date: uint,
    budget-allocation: uint,
    created-by: uint,
    validation-threshold: uint,
    current-validations: uint,
    status: (string-ascii 20),
    completion-block: uint
  }
)

;; Milestone validations
(define-map milestone-validations
  { milestone-id: uint, org-id: uint }
  {
    validated: bool,
    validation-block: uint,
    comments: (string-utf8 300)
  }
)

;; Data submissions
(define-map data-submissions
  { submission-id: uint }
  {
    project-id: uint,
    org-id: uint,
    milestone-id: uint,
    data-hash: (buff 32),
    submission-block: uint,
    data-type: (string-ascii 50),
    verified: bool,
    verifier-org-id: uint
  }
)

;; Resource contributions
(define-map resource-contributions
  { project-id: uint, org-id: uint, resource-type: (string-ascii 30) }
  {
    amount: uint,
    unit: (string-ascii 20),
    recorded-block: uint,
    description: (string-utf8 200)
  }
)

;; Read-only functions

(define-read-only (get-organization (org-id uint))
  (map-get? organizations { org-id: org-id })
)

(define-read-only (get-org-id-by-wallet (wallet principal))
  (map-get? wallet-to-org-id { wallet: wallet })
)

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-project-partner (project-id uint) (org-id uint))
  (map-get? project-partners { project-id: project-id, org-id: org-id })
)

(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones { milestone-id: milestone-id })
)

(define-read-only (get-milestone-validation (milestone-id uint) (org-id uint))
  (map-get? milestone-validations { milestone-id: milestone-id, org-id: org-id })
)

(define-read-only (get-data-submission (submission-id uint))
  (map-get? data-submissions { submission-id: submission-id })
)

(define-read-only (get-resource-contribution (project-id uint) (org-id uint) (resource-type (string-ascii 30)))
  (map-get? resource-contributions { project-id: project-id, org-id: org-id, resource-type: resource-type })
)

(define-read-only (get-organization-counter)
  (var-get organization-counter)
)

(define-read-only (get-project-counter)
  (var-get project-counter)
)

(define-read-only (get-milestone-counter)
  (var-get milestone-counter)
)

(define-read-only (get-data-submission-counter)
  (var-get data-submission-counter)
)

(define-read-only (is-organization-registered (wallet principal))
  (is-some (map-get? wallet-to-org-id { wallet: wallet }))
)

(define-read-only (is-project-partner (project-id uint) (org-id uint))
  (match (map-get? project-partners { project-id: project-id, org-id: org-id })
    partner (get is-active partner)
    false
  )
)

;; Public functions

;; Register a new organization
(define-public (register-organization (name (string-ascii 100)) (mission (string-utf8 500)))
  (let
    (
      (new-org-id (+ (var-get organization-counter) u1))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> (len mission) u0) err-invalid-input)
    (asserts! (is-none (map-get? wallet-to-org-id { wallet: tx-sender })) err-already-exists)
    
    (map-set organizations
      { org-id: new-org-id }
      {
        wallet: tx-sender,
        name: name,
        mission: mission,
        registration-block: stacks-block-height,
        reputation-score: u100,
        active-projects: u0,
        completed-projects: u0,
        total-contributions: u0,
        is-active: true
      }
    )
    
    (map-set wallet-to-org-id
      { wallet: tx-sender }
      { org-id: new-org-id }
    )
    
    (var-set organization-counter new-org-id)
    (ok new-org-id)
  )
)

;; Update organization profile
(define-public (update-organization-profile (mission (string-utf8 500)))
  (let
    (
      (org-lookup (unwrap! (map-get? wallet-to-org-id { wallet: tx-sender }) err-not-found))
      (org-id (get org-id org-lookup))
      (org-data (unwrap! (map-get? organizations { org-id: org-id }) err-not-found))
    )
    (asserts! (get is-active org-data) err-unauthorized)
    (asserts! (> (len mission) u0) err-invalid-input)
    
    (map-set organizations
      { org-id: org-id }
      (merge org-data { mission: mission })
    )
    (ok true)
  )
)

;; Create a new collaborative project
(define-public (create-project 
    (title (string-utf8 200))
    (description (string-utf8 1000))
    (start-block uint)
    (end-block uint)
    (total-budget uint)
  )
  (let
    (
      (org-lookup (unwrap! (map-get? wallet-to-org-id { wallet: tx-sender }) err-not-found))
      (org-id (get org-id org-lookup))
      (org-data (unwrap! (map-get? organizations { org-id: org-id }) err-not-found))
      (new-project-id (+ (var-get project-counter) u1))
    )
    (asserts! (get is-active org-data) err-unauthorized)
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> end-block start-block) err-invalid-input)
    (asserts! (>= start-block stacks-block-height) err-invalid-input)
    
    (map-set projects
      { project-id: new-project-id }
      {
        title: title,
        description: description,
        lead-org-id: org-id,
        created-block: stacks-block-height,
        start-block: start-block,
        end-block: end-block,
        total-budget: total-budget,
        funds-allocated: u0,
        partner-count: u1,
        milestone-count: u0,
        completed-milestones: u0,
        status: "active",
        impact-score: u0
      }
    )
    
    (map-set project-partners
      { project-id: new-project-id, org-id: org-id }
      {
        joined-block: stacks-block-height,
        contribution-amount: u0,
        role: "lead",
        is-active: true
      }
    )
    
    (map-set organizations
      { org-id: org-id }
      (merge org-data { active-projects: (+ (get active-projects org-data) u1) })
    )
    
    (var-set project-counter new-project-id)
    (ok new-project-id)
  )
)

;; Join an existing project as a partner
(define-public (join-project (project-id uint) (role (string-ascii 50)))
  (let
    (
      (org-lookup (unwrap! (map-get? wallet-to-org-id { wallet: tx-sender }) err-not-found))
      (org-id (get org-id org-lookup))
      (org-data (unwrap! (map-get? organizations { org-id: org-id }) err-not-found))
      (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (get is-active org-data) err-unauthorized)
    (asserts! (is-eq (get status project-data) "active") err-project-not-active)
    (asserts! (is-none (map-get? project-partners { project-id: project-id, org-id: org-id })) err-already-exists)
    (asserts! (> (len role) u0) err-invalid-input)
    
    (map-set project-partners
      { project-id: project-id, org-id: org-id }
      {
        joined-block: stacks-block-height,
        contribution-amount: u0,
        role: role,
        is-active: true
      }
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project-data { partner-count: (+ (get partner-count project-data) u1) })
    )
    
    (map-set organizations
      { org-id: org-id }
      (merge org-data { active-projects: (+ (get active-projects org-data) u1) })
    )
    
    (ok true)
  )
)

;; Create a project milestone
(define-public (create-milestone
    (project-id uint)
    (title (string-utf8 200))
    (description (string-utf8 500))
    (target-date uint)
    (budget-allocation uint)
    (validation-threshold uint)
  )
  (let
    (
      (org-lookup (unwrap! (map-get? wallet-to-org-id { wallet: tx-sender }) err-not-found))
      (org-id (get org-id org-lookup))
      (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (partner-data (unwrap! (map-get? project-partners { project-id: project-id, org-id: org-id }) err-not-partner))
      (new-milestone-id (+ (var-get milestone-counter) u1))
    )
    (asserts! (get is-active partner-data) err-unauthorized)
    (asserts! (is-eq (get status project-data) "active") err-project-not-active)
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (>= target-date stacks-block-height) err-invalid-input)
    (asserts! (> validation-threshold u0) err-invalid-input)
    
    (map-set milestones
      { milestone-id: new-milestone-id }
      {
        project-id: project-id,
        title: title,
        description: description,
        target-date: target-date,
        budget-allocation: budget-allocation,
        created-by: org-id,
        validation-threshold: validation-threshold,
        current-validations: u0,
        status: "pending",
        completion-block: u0
      }
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project-data { 
        milestone-count: (+ (get milestone-count project-data) u1),
        funds-allocated: (+ (get funds-allocated project-data) budget-allocation)
      })
    )
    
    (var-set milestone-counter new-milestone-id)
    (ok new-milestone-id)
  )
)

;; Validate a milestone completion
(define-public (validate-milestone (milestone-id uint) (comments (string-utf8 300)))
  (let
    (
      (org-lookup (unwrap! (map-get? wallet-to-org-id { wallet: tx-sender }) err-not-found))
      (org-id (get org-id org-lookup))
      (milestone-data (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project-id (get project-id milestone-data))
      (partner-data (unwrap! (map-get? project-partners { project-id: project-id, org-id: org-id }) err-not-partner))
    )
    (asserts! (get is-active partner-data) err-unauthorized)
    (asserts! (is-eq (get status milestone-data) "pending") err-milestone-not-pending)
    (asserts! (is-none (map-get? milestone-validations { milestone-id: milestone-id, org-id: org-id })) err-already-validated)
    
    (map-set milestone-validations
      { milestone-id: milestone-id, org-id: org-id }
      {
        validated: true,
        validation-block: stacks-block-height,
        comments: comments
      }
    )
    
    (let
      (
        (new-validation-count (+ (get current-validations milestone-data) u1))
      )
      (map-set milestones
        { milestone-id: milestone-id }
        (merge milestone-data { current-validations: new-validation-count })
      )
      
      (if (>= new-validation-count (get validation-threshold milestone-data))
        (try! (complete-milestone milestone-id))
        true
      )
    )
    
    (ok true)
  )
)

;; Internal function to complete milestone
(define-private (complete-milestone (milestone-id uint))
  (let
    (
      (milestone-data (unwrap! (map-get? milestones { milestone-id: milestone-id }) err-not-found))
      (project-id (get project-id milestone-data))
      (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (map-set milestones
      { milestone-id: milestone-id }
      (merge milestone-data { 
        status: "completed",
        completion-block: stacks-block-height
      })
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project-data { 
        completed-milestones: (+ (get completed-milestones project-data) u1),
        impact-score: (+ (get impact-score project-data) u10)
      })
    )
    
    (ok true)
  )
)

;; Submit project data
(define-public (submit-project-data
    (project-id uint)
    (milestone-id uint)
    (data-hash (buff 32))
    (data-type (string-ascii 50))
  )
  (let
    (
      (org-lookup (unwrap! (map-get? wallet-to-org-id { wallet: tx-sender }) err-not-found))
      (org-id (get org-id org-lookup))
      (partner-data (unwrap! (map-get? project-partners { project-id: project-id, org-id: org-id }) err-not-partner))
      (new-submission-id (+ (var-get data-submission-counter) u1))
    )
    (asserts! (get is-active partner-data) err-unauthorized)
    (asserts! (> (len data-type) u0) err-invalid-input)
    
    (map-set data-submissions
      { submission-id: new-submission-id }
      {
        project-id: project-id,
        org-id: org-id,
        milestone-id: milestone-id,
        data-hash: data-hash,
        submission-block: stacks-block-height,
        data-type: data-type,
        verified: false,
        verifier-org-id: u0
      }
    )
    
    (var-set data-submission-counter new-submission-id)
    (ok new-submission-id)
  )
)

;; Verify submitted data
(define-public (verify-data-submission (submission-id uint))
  (let
    (
      (org-lookup (unwrap! (map-get? wallet-to-org-id { wallet: tx-sender }) err-not-found))
      (org-id (get org-id org-lookup))
      (submission-data (unwrap! (map-get? data-submissions { submission-id: submission-id }) err-not-found))
      (project-id (get project-id submission-data))
      (partner-data (unwrap! (map-get? project-partners { project-id: project-id, org-id: org-id }) err-not-partner))
    )
    (asserts! (get is-active partner-data) err-unauthorized)
    (asserts! (not (is-eq org-id (get org-id submission-data))) err-invalid-input)
    (asserts! (not (get verified submission-data)) err-already-validated)
    
    (map-set data-submissions
      { submission-id: submission-id }
      (merge submission-data {
        verified: true,
        verifier-org-id: org-id
      })
    )
    
    (ok true)
  )
)

;; Record resource contribution
(define-public (record-resource-contribution
    (project-id uint)
    (resource-type (string-ascii 30))
    (amount uint)
    (unit (string-ascii 20))
    (description (string-utf8 200))
  )
  (let
    (
      (org-lookup (unwrap! (map-get? wallet-to-org-id { wallet: tx-sender }) err-not-found))
      (org-id (get org-id org-lookup))
      (partner-data (unwrap! (map-get? project-partners { project-id: project-id, org-id: org-id }) err-not-partner))
      (org-data (unwrap! (map-get? organizations { org-id: org-id }) err-not-found))
    )
    (asserts! (get is-active partner-data) err-unauthorized)
    (asserts! (> amount u0) err-invalid-input)
    (asserts! (> (len resource-type) u0) err-invalid-input)
    
    (map-set resource-contributions
      { project-id: project-id, org-id: org-id, resource-type: resource-type }
      {
        amount: amount,
        unit: unit,
        recorded-block: stacks-block-height,
        description: description
      }
    )
    
    (map-set project-partners
      { project-id: project-id, org-id: org-id }
      (merge partner-data { contribution-amount: (+ (get contribution-amount partner-data) amount) })
    )
    
    (map-set organizations
      { org-id: org-id }
      (merge org-data { total-contributions: (+ (get total-contributions org-data) amount) })
    )
    
    (ok true)
  )
)

;; Update organization reputation
(define-public (update-reputation (org-id uint) (score-change int))
  (let
    (
      (org-data (unwrap! (map-get? organizations { org-id: org-id }) err-not-found))
      (current-score (get reputation-score org-data))
      (new-score (if (>= score-change 0)
        (+ current-score (to-uint score-change))
        (if (>= current-score (to-uint (* score-change -1)))
          (- current-score (to-uint (* score-change -1)))
          u0
        )
      ))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set organizations
      { org-id: org-id }
      (merge org-data { reputation-score: new-score })
    )
    
    (ok new-score)
  )
)

;; Complete a project
(define-public (complete-project (project-id uint))
  (let
    (
      (org-lookup (unwrap! (map-get? wallet-to-org-id { wallet: tx-sender }) err-not-found))
      (org-id (get org-id org-lookup))
      (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq org-id (get lead-org-id project-data)) err-unauthorized)
    (asserts! (is-eq (get status project-data) "active") err-already-completed)
    (asserts! (>= (get completed-milestones project-data) (get milestone-count project-data)) err-insufficient-validations)
    
    (map-set projects
      { project-id: project-id }
      (merge project-data { status: "completed" })
    )
    
    (ok true)
  )
)

;; title: ngo-hub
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

