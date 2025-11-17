;; WorkerX Registry - Blockchain Relief Worker Verification System
;; This contract manages the registration, verification, and tracking of relief workers
;; in emergency and humanitarian operations.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-admin-only (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-invalid-auth-level (err u106))
(define-constant err-worker-suspended (err u107))
(define-constant err-invalid-date (err u108))
(define-constant err-empty-string (err u109))
(define-constant err-invalid-deployment (err u110))

;; Authorization levels
(define-constant auth-level-basic u1)
(define-constant auth-level-advanced u2)
(define-constant auth-level-expert u3)
(define-constant auth-level-supervisor u4)

;; Worker status
(define-constant status-active u1)
(define-constant status-inactive u2)
(define-constant status-deployed u3)
(define-constant status-suspended u4)

;; Data Variables
(define-data-var total-workers uint u0)
(define-data-var active-workers uint u0)
(define-data-var total-deployments uint u0)
(define-data-var total-certifications uint u0)

;; Data Maps

;; Admin management
(define-map admins principal bool)

;; Worker profiles
(define-map workers
  principal
  {
    worker-id: uint,
    full-name: (string-ascii 100),
    organization: (string-ascii 100),
    auth-level: uint,
    status: uint,
    registration-height: uint,
    last-updated: uint,
    total-deployments: uint,
    contact-info: (string-ascii 200)
  }
)

;; Worker certifications
(define-map certifications
  { worker: principal, cert-id: uint }
  {
    cert-type: (string-ascii 100),
    issuing-authority: (string-ascii 100),
    issue-date: uint,
    expiration-date: uint,
    is-verified: bool
  }
)

;; Track certification count per worker
(define-map worker-cert-count principal uint)

;; Deployment records
(define-map deployments
  { worker: principal, deployment-id: uint }
  {
    location: (string-ascii 100),
    operation-name: (string-ascii 100),
    role: (string-ascii 100),
    start-date: uint,
    end-date: uint,
    is-active: bool,
    completion-status: (string-ascii 50)
  }
)

;; Track deployment count per worker
(define-map worker-deployment-count principal uint)

;; Skill sets
(define-map worker-skills
  { worker: principal, skill-id: uint }
  (string-ascii 100)
)

;; Track skill count per worker
(define-map worker-skill-count principal uint)

;; Initialize contract owner as admin
(map-set admins contract-owner true)

;; Private Functions

(define-private (is-admin (account principal))
  (default-to false (map-get? admins account))
)

(define-private (is-valid-status (status-code uint))
  (or (is-eq status-code status-active)
      (or (is-eq status-code status-inactive)
          (or (is-eq status-code status-deployed)
              (is-eq status-code status-suspended))))
)

(define-private (is-valid-auth-level (level uint))
  (or (is-eq level auth-level-basic)
      (or (is-eq level auth-level-advanced)
          (or (is-eq level auth-level-expert)
              (is-eq level auth-level-supervisor))))
)

;; Read-Only Functions

(define-read-only (get-worker-details (worker principal))
  (ok (map-get? workers worker))
)

(define-read-only (get-worker-status (worker principal))
  (match (map-get? workers worker)
    worker-data (ok (get status worker-data))
    err-not-found
  )
)

(define-read-only (get-certification (worker principal) (cert-id uint))
  (ok (map-get? certifications { worker: worker, cert-id: cert-id }))
)

(define-read-only (get-worker-cert-count (worker principal))
  (ok (default-to u0 (map-get? worker-cert-count worker)))
)

(define-read-only (get-deployment (worker principal) (deployment-id uint))
  (ok (map-get? deployments { worker: worker, deployment-id: deployment-id }))
)

(define-read-only (get-worker-deployment-count (worker principal))
  (ok (default-to u0 (map-get? worker-deployment-count worker)))
)

(define-read-only (is-worker-authorized (worker principal) (required-level uint))
  (match (map-get? workers worker)
    worker-data (ok (>= (get auth-level worker-data) required-level))
    err-not-found
  )
)

(define-read-only (get-active-workers-count)
  (ok (var-get active-workers))
)

(define-read-only (get-total-workers)
  (ok (var-get total-workers))
)

(define-read-only (get-total-deployments)
  (ok (var-get total-deployments))
)

(define-read-only (get-total-certifications)
  (ok (var-get total-certifications))
)

(define-read-only (is-worker-active (worker principal))
  (match (map-get? workers worker)
    worker-data (ok (is-eq (get status worker-data) status-active))
    err-not-found
  )
)

(define-read-only (check-admin (account principal))
  (ok (is-admin account))
)

(define-read-only (get-worker-skill (worker principal) (skill-id uint))
  (ok (map-get? worker-skills { worker: worker, skill-id: skill-id }))
)

(define-read-only (get-worker-skill-count (worker principal))
  (ok (default-to u0 (map-get? worker-skill-count worker)))
)

;; Public Functions

;; Admin Management
(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set admins new-admin true))
  )
)

(define-public (remove-admin (admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq admin contract-owner)) err-unauthorized)
    (ok (map-delete admins admin))
  )
)

;; Worker Registration
(define-public (register-worker
    (worker principal)
    (full-name (string-ascii 100))
    (organization (string-ascii 100))
    (auth-level uint)
    (contact-info (string-ascii 200))
  )
  (let
    (
      (worker-id (+ (var-get total-workers) u1))
    )
    (asserts! (is-admin tx-sender) err-admin-only)
    (asserts! (is-none (map-get? workers worker)) err-already-exists)
    (asserts! (is-valid-auth-level auth-level) err-invalid-auth-level)
    (asserts! (> (len full-name) u0) err-empty-string)
    (asserts! (> (len organization) u0) err-empty-string)
    
    (map-set workers worker {
      worker-id: worker-id,
      full-name: full-name,
      organization: organization,
      auth-level: auth-level,
      status: status-active,
      registration-height: burn-block-height,
      last-updated: burn-block-height,
      total-deployments: u0,
      contact-info: contact-info
    })
    
    (var-set total-workers worker-id)
    (var-set active-workers (+ (var-get active-workers) u1))
    (ok worker-id)
  )
)

;; Update worker status
(define-public (update-worker-status (worker principal) (new-status uint))
  (let
    (
      (worker-data (unwrap! (map-get? workers worker) err-not-found))
      (old-status (get status worker-data))
    )
    (asserts! (is-admin tx-sender) err-admin-only)
    (asserts! (is-valid-status new-status) err-invalid-status)
    
    ;; Update active workers count
    (if (and (is-eq old-status status-active) (not (is-eq new-status status-active)))
      (var-set active-workers (- (var-get active-workers) u1))
      true
    )
    
    (if (and (not (is-eq old-status status-active)) (is-eq new-status status-active))
      (var-set active-workers (+ (var-get active-workers) u1))
      true
    )
    
    (ok (map-set workers worker (merge worker-data {
      status: new-status,
      last-updated: burn-block-height
    })))
  )
)

;; Add certification
(define-public (add-certification
    (worker principal)
    (cert-type (string-ascii 100))
    (issuing-authority (string-ascii 100))
    (issue-date uint)
    (expiration-date uint)
  )
  (let
    (
      (cert-count (default-to u0 (map-get? worker-cert-count worker)))
      (new-cert-id (+ cert-count u1))
    )
    (asserts! (is-admin tx-sender) err-admin-only)
    (asserts! (is-some (map-get? workers worker)) err-not-found)
    (asserts! (> expiration-date issue-date) err-invalid-date)
    (asserts! (> (len cert-type) u0) err-empty-string)
    
    (map-set certifications { worker: worker, cert-id: new-cert-id } {
      cert-type: cert-type,
      issuing-authority: issuing-authority,
      issue-date: issue-date,
      expiration-date: expiration-date,
      is-verified: true
    })
    
    (map-set worker-cert-count worker new-cert-id)
    (var-set total-certifications (+ (var-get total-certifications) u1))
    (ok new-cert-id)
  )
)

;; Deploy worker
(define-public (deploy-worker
    (worker principal)
    (location (string-ascii 100))
    (operation-name (string-ascii 100))
    (role (string-ascii 100))
    (start-date uint)
  )
  (let
    (
      (worker-data (unwrap! (map-get? workers worker) err-not-found))
      (deployment-count (default-to u0 (map-get? worker-deployment-count worker)))
      (new-deployment-id (+ deployment-count u1))
    )
    (asserts! (is-admin tx-sender) err-admin-only)
    (asserts! (not (is-eq (get status worker-data) status-suspended)) err-worker-suspended)
    (asserts! (> (len location) u0) err-empty-string)
    (asserts! (> (len operation-name) u0) err-empty-string)
    
    (map-set deployments { worker: worker, deployment-id: new-deployment-id } {
      location: location,
      operation-name: operation-name,
      role: role,
      start-date: start-date,
      end-date: u0,
      is-active: true,
      completion-status: "ongoing"
    })
    
    (map-set worker-deployment-count worker new-deployment-id)
    (map-set workers worker (merge worker-data {
      status: status-deployed,
      total-deployments: new-deployment-id,
      last-updated: burn-block-height
    }))
    
    (var-set total-deployments (+ (var-get total-deployments) u1))
    (ok new-deployment-id)
  )
)

;; Complete deployment
(define-public (complete-deployment
    (worker principal)
    (deployment-id uint)
    (end-date uint)
    (completion-status (string-ascii 50))
  )
  (let
    (
      (deployment-data (unwrap! (map-get? deployments { worker: worker, deployment-id: deployment-id }) err-not-found))
      (worker-data (unwrap! (map-get? workers worker) err-not-found))
    )
    (asserts! (is-admin tx-sender) err-admin-only)
    (asserts! (get is-active deployment-data) err-invalid-deployment)
    (asserts! (> end-date (get start-date deployment-data)) err-invalid-date)
    
    (map-set deployments { worker: worker, deployment-id: deployment-id } (merge deployment-data {
      end-date: end-date,
      is-active: false,
      completion-status: completion-status
    }))
    
    (ok (map-set workers worker (merge worker-data {
      status: status-active,
      last-updated: burn-block-height
    })))
  )
)

;; Update contact info
(define-public (update-contact-info (worker principal) (new-contact (string-ascii 200)))
  (let
    (
      (worker-data (unwrap! (map-get? workers worker) err-not-found))
    )
    (asserts! (or (is-eq tx-sender worker) (is-admin tx-sender)) err-unauthorized)
    (asserts! (> (len new-contact) u0) err-empty-string)
    
    (ok (map-set workers worker (merge worker-data {
      contact-info: new-contact,
      last-updated: burn-block-height
    })))
  )
)

;; Update authorization level
(define-public (update-auth-level (worker principal) (new-level uint))
  (let
    (
      (worker-data (unwrap! (map-get? workers worker) err-not-found))
    )
    (asserts! (is-admin tx-sender) err-admin-only)
    (asserts! (is-valid-auth-level new-level) err-invalid-auth-level)
    
    (ok (map-set workers worker (merge worker-data {
      auth-level: new-level,
      last-updated: burn-block-height
    })))
  )
)

;; Suspend worker
(define-public (suspend-worker (worker principal))
  (let
    (
      (worker-data (unwrap! (map-get? workers worker) err-not-found))
    )
    (asserts! (is-admin tx-sender) err-admin-only)
    
    (if (is-eq (get status worker-data) status-active)
      (var-set active-workers (- (var-get active-workers) u1))
      true
    )
    
    (ok (map-set workers worker (merge worker-data {
      status: status-suspended,
      last-updated: burn-block-height
    })))
  )
)

;; Reactivate worker
(define-public (reactivate-worker (worker principal))
  (let
    (
      (worker-data (unwrap! (map-get? workers worker) err-not-found))
    )
    (asserts! (is-admin tx-sender) err-admin-only)
    (asserts! (is-eq (get status worker-data) status-suspended) err-invalid-status)
    
    (var-set active-workers (+ (var-get active-workers) u1))
    
    (ok (map-set workers worker (merge worker-data {
      status: status-active,
      last-updated: burn-block-height
    })))
  )
)

;; Add skill to worker
(define-public (add-worker-skill (worker principal) (skill (string-ascii 100)))
  (let
    (
      (skill-count (default-to u0 (map-get? worker-skill-count worker)))
      (new-skill-id (+ skill-count u1))
    )
    (asserts! (is-admin tx-sender) err-admin-only)
    (asserts! (is-some (map-get? workers worker)) err-not-found)
    (asserts! (> (len skill) u0) err-empty-string)
    
    (map-set worker-skills { worker: worker, skill-id: new-skill-id } skill)
    (map-set worker-skill-count worker new-skill-id)
    (ok new-skill-id)
  )
)

;; Verify worker credentials (public verification)
(define-public (verify-worker (worker principal))
  (let
    (
      (worker-data (unwrap! (map-get? workers worker) err-not-found))
    )
    (ok {
      is-registered: true,
      status: (get status worker-data),
      auth-level: (get auth-level worker-data),
      organization: (get organization worker-data),
      is-active: (is-eq (get status worker-data) status-active)
    })
  )
)

;; title: relief-worker-registry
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

