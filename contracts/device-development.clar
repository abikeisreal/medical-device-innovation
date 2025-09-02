;; Medical Device Development Smart Contract
;; This contract manages the complete lifecycle of medical device development,
;; including device registration, development tracking, validation, and stakeholder management.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED u100)
(define-constant ERR_DEVICE_NOT_FOUND u101)
(define-constant ERR_INVALID_STAGE u102)
(define-constant ERR_ALREADY_EXISTS u103)
(define-constant ERR_INVALID_DATA u104)
(define-constant ERR_STAKEHOLDER_NOT_FOUND u105)
(define-constant ERR_INVALID_VALIDATION u106)

;; Device Development Stages
(define-constant STAGE_CONCEPT u0)
(define-constant STAGE_DESIGN u1)
(define-constant STAGE_PROTOTYPE u2)
(define-constant STAGE_TESTING u3)
(define-constant STAGE_VALIDATION u4)
(define-constant STAGE_APPROVED u5)
(define-constant STAGE_MARKET_READY u6)

;; Device Categories
(define-constant CATEGORY_CLASS_I u1)
(define-constant CATEGORY_CLASS_II u2)
(define-constant CATEGORY_CLASS_III u3)

;; Data Maps

;; Device Information Map
(define-map devices
    { device-id: uint }
    {
        name: (string-ascii 100),
        description: (string-ascii 500),
        category: uint,
        manufacturer: principal,
        stage: uint,
        created-at: uint,
        updated-at: uint,
        version: uint,
        is-active: bool
    }
)

;; Device Specifications Map
(define-map device-specifications
    { device-id: uint }
    {
        technical-specs: (string-ascii 1000),
        intended-use: (string-ascii 500),
        target-population: (string-ascii 200),
        contraindications: (string-ascii 300),
        expected-performance: (string-ascii 400)
    }
)

;; Development Milestones Map
(define-map device-milestones
    { device-id: uint, milestone-id: uint }
    {
        title: (string-ascii 100),
        description: (string-ascii 300),
        target-date: uint,
        completion-date: (optional uint),
        status: uint, ;; 0=pending, 1=in-progress, 2=completed, 3=failed
        responsible-party: principal
    }
)

;; Stakeholder Management Map
(define-map stakeholders
    { stakeholder-id: principal }
    {
        name: (string-ascii 100),
        role: (string-ascii 50),
        organization: (string-ascii 100),
        credentials: (string-ascii 200),
        authorization-level: uint,
        is-active: bool
    }
)

;; Device Stakeholder Assignments
(define-map device-stakeholders
    { device-id: uint, stakeholder: principal }
    {
        role-in-project: (string-ascii 50),
        assigned-date: uint,
        is-lead: bool
    }
)

;; Validation Records Map
(define-map validation-records
    { device-id: uint, validation-id: uint }
    {
        validation-type: (string-ascii 50),
        methodology: (string-ascii 200),
        results: (string-ascii 500),
        validator: principal,
        validation-date: uint,
        passed: bool,
        notes: (string-ascii 300)
    }
)

;; Performance Metrics Map
(define-map performance-metrics
    { device-id: uint, metric-id: uint }
    {
        metric-name: (string-ascii 50),
        target-value: (string-ascii 50),
        actual-value: (optional (string-ascii 50)),
        unit: (string-ascii 20),
        measurement-date: (optional uint),
        meets-target: (optional bool)
    }
)

;; Data Variables
(define-data-var next-device-id uint u1)
(define-data-var next-milestone-id uint u1)
(define-data-var next-validation-id uint u1)
(define-data-var next-metric-id uint u1)

;; Authorization Management
(define-map authorized-users principal bool)

;; Private Functions

;; Check if user is authorized
(define-private (is-authorized (user principal))
    (or 
        (is-eq user CONTRACT_OWNER)
        (default-to false (map-get? authorized-users user))
    )
)

;; Validate device stage transition
(define-private (valid-stage-transition (current-stage uint) (new-stage uint))
    (or 
        (is-eq new-stage (+ current-stage u1))
        (is-eq current-stage new-stage)
    )
)

;; Public Functions

;; Register a new medical device
(define-public (register-device 
    (name (string-ascii 100))
    (description (string-ascii 500))
    (category uint)
    (technical-specs (string-ascii 1000))
    (intended-use (string-ascii 500))
    (target-population (string-ascii 200))
)
    (let
        (
            (device-id (var-get next-device-id))
            (current-time u1)
        )
        (asserts! (is-authorized tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (and (>= category u1) (<= category u3)) (err ERR_INVALID_DATA))
        (asserts! (> (len name) u0) (err ERR_INVALID_DATA))
        
        (map-set devices
            { device-id: device-id }
            {
                name: name,
                description: description,
                category: category,
                manufacturer: tx-sender,
                stage: STAGE_CONCEPT,
                created-at: current-time,
                updated-at: current-time,
                version: u1,
                is-active: true
            }
        )
        
        (map-set device-specifications
            { device-id: device-id }
            {
                technical-specs: technical-specs,
                intended-use: intended-use,
                target-population: target-population,
                contraindications: "",
                expected-performance: ""
            }
        )
        
        (var-set next-device-id (+ device-id u1))
        (ok device-id)
    )
)

;; Update device stage
(define-public (update-device-stage (device-id uint) (new-stage uint))
    (let
        (
            (device-data (unwrap! (map-get? devices { device-id: device-id }) (err ERR_DEVICE_NOT_FOUND)))
            (current-stage (get stage device-data))
        )
        (asserts! (is-authorized tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (<= new-stage STAGE_MARKET_READY) (err ERR_INVALID_STAGE))
        (asserts! (valid-stage-transition current-stage new-stage) (err ERR_INVALID_STAGE))
        
        (map-set devices
            { device-id: device-id }
            (merge device-data {
                stage: new-stage,
                updated-at: u1
            })
        )
        (ok true)
    )
)

;; Add development milestone
(define-public (add-milestone
    (device-id uint)
    (title (string-ascii 100))
    (description (string-ascii 300))
    (target-date uint)
    (responsible-party principal)
)
    (let
        (
            (milestone-id (var-get next-milestone-id))
        )
        (asserts! (is-authorized tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (is-some (map-get? devices { device-id: device-id })) (err ERR_DEVICE_NOT_FOUND))
        (asserts! (> (len title) u0) (err ERR_INVALID_DATA))
        
        (map-set device-milestones
            { device-id: device-id, milestone-id: milestone-id }
            {
                title: title,
                description: description,
                target-date: target-date,
                completion-date: none,
                status: u0,
                responsible-party: responsible-party
            }
        )
        
        (var-set next-milestone-id (+ milestone-id u1))
        (ok milestone-id)
    )
)

;; Complete milestone
(define-public (complete-milestone (device-id uint) (milestone-id uint))
    (let
        (
            (milestone-data (unwrap! (map-get? device-milestones { device-id: device-id, milestone-id: milestone-id }) (err ERR_DEVICE_NOT_FOUND)))
        )
        (asserts! (is-authorized tx-sender) (err ERR_NOT_AUTHORIZED))
        
        (map-set device-milestones
            { device-id: device-id, milestone-id: milestone-id }
            (merge milestone-data {
                completion-date: (some u1),
                status: u2
            })
        )
        (ok true)
    )
)

;; Register stakeholder
(define-public (register-stakeholder
    (stakeholder principal)
    (name (string-ascii 100))
    (role (string-ascii 50))
    (organization (string-ascii 100))
    (credentials (string-ascii 200))
    (authorization-level uint)
)
    (begin
        (asserts! (is-authorized tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (> (len name) u0) (err ERR_INVALID_DATA))
        
        (map-set stakeholders
            { stakeholder-id: stakeholder }
            {
                name: name,
                role: role,
                organization: organization,
                credentials: credentials,
                authorization-level: authorization-level,
                is-active: true
            }
        )
        (ok true)
    )
)

;; Assign stakeholder to device
(define-public (assign-stakeholder-to-device
    (device-id uint)
    (stakeholder principal)
    (role-in-project (string-ascii 50))
    (is-lead bool)
)
    (begin
        (asserts! (is-authorized tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (is-some (map-get? devices { device-id: device-id })) (err ERR_DEVICE_NOT_FOUND))
        (asserts! (is-some (map-get? stakeholders { stakeholder-id: stakeholder })) (err ERR_STAKEHOLDER_NOT_FOUND))
        
        (map-set device-stakeholders
            { device-id: device-id, stakeholder: stakeholder }
            {
                role-in-project: role-in-project,
                assigned-date: u1,
                is-lead: is-lead
            }
        )
        (ok true)
    )
)

;; Add validation record
(define-public (add-validation-record
    (device-id uint)
    (validation-type (string-ascii 50))
    (methodology (string-ascii 200))
    (results (string-ascii 500))
    (passed bool)
    (notes (string-ascii 300))
)
    (let
        (
            (validation-id (var-get next-validation-id))
        )
        (asserts! (is-authorized tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (is-some (map-get? devices { device-id: device-id })) (err ERR_DEVICE_NOT_FOUND))
        
        (map-set validation-records
            { device-id: device-id, validation-id: validation-id }
            {
                validation-type: validation-type,
                methodology: methodology,
                results: results,
                validator: tx-sender,
                validation-date: u1,
                passed: passed,
                notes: notes
            }
        )
        
        (var-set next-validation-id (+ validation-id u1))
        (ok validation-id)
    )
)

;; Add performance metric
(define-public (add-performance-metric
    (device-id uint)
    (metric-name (string-ascii 50))
    (target-value (string-ascii 50))
    (unit (string-ascii 20))
)
    (let
        (
            (metric-id (var-get next-metric-id))
        )
        (asserts! (is-authorized tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (is-some (map-get? devices { device-id: device-id })) (err ERR_DEVICE_NOT_FOUND))
        
        (map-set performance-metrics
            { device-id: device-id, metric-id: metric-id }
            {
                metric-name: metric-name,
                target-value: target-value,
                actual-value: none,
                unit: unit,
                measurement-date: none,
                meets-target: none
            }
        )
        
        (var-set next-metric-id (+ metric-id u1))
        (ok metric-id)
    )
)

;; Update performance metric with actual value
(define-public (update-performance-metric
    (device-id uint)
    (metric-id uint)
    (actual-value (string-ascii 50))
    (meets-target bool)
)
    (let
        (
            (metric-data (unwrap! (map-get? performance-metrics { device-id: device-id, metric-id: metric-id }) (err ERR_DEVICE_NOT_FOUND)))
        )
        (asserts! (is-authorized tx-sender) (err ERR_NOT_AUTHORIZED))
        
        (map-set performance-metrics
            { device-id: device-id, metric-id: metric-id }
            (merge metric-data {
                actual-value: (some actual-value),
                measurement-date: (some u1),
                meets-target: (some meets-target)
            })
        )
        (ok true)
    )
)

;; Authorize user
(define-public (authorize-user (user principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
        (map-set authorized-users user true)
        (ok true)
    )
)

;; Revoke user authorization
(define-public (revoke-user-authorization (user principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
        (map-delete authorized-users user)
        (ok true)
    )
)

;; Read-only Functions

;; Get device information
(define-read-only (get-device (device-id uint))
    (map-get? devices { device-id: device-id })
)

;; Get device specifications
(define-read-only (get-device-specifications (device-id uint))
    (map-get? device-specifications { device-id: device-id })
)

;; Get milestone information
(define-read-only (get-milestone (device-id uint) (milestone-id uint))
    (map-get? device-milestones { device-id: device-id, milestone-id: milestone-id })
)

;; Get stakeholder information
(define-read-only (get-stakeholder (stakeholder principal))
    (map-get? stakeholders { stakeholder-id: stakeholder })
)

;; Get device stakeholder assignment
(define-read-only (get-device-stakeholder (device-id uint) (stakeholder principal))
    (map-get? device-stakeholders { device-id: device-id, stakeholder: stakeholder })
)

;; Get validation record
(define-read-only (get-validation-record (device-id uint) (validation-id uint))
    (map-get? validation-records { device-id: device-id, validation-id: validation-id })
)

;; Get performance metric
(define-read-only (get-performance-metric (device-id uint) (metric-id uint))
    (map-get? performance-metrics { device-id: device-id, metric-id: metric-id })
)

;; Check if user is authorized
(define-read-only (is-user-authorized (user principal))
    (is-authorized user)
)

;; Get next device ID
(define-read-only (get-next-device-id)
    (var-get next-device-id)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT_OWNER
)
