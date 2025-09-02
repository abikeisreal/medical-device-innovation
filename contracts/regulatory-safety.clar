;; Regulatory and Safety Monitoring Smart Contract
;; This contract manages regulatory approvals, post-market surveillance,
;; safety incident reporting, and compliance tracking for medical devices.

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED u200)
(define-constant ERR_DEVICE_NOT_FOUND u201)
(define-constant ERR_INVALID_STATUS u202)
(define-constant ERR_ALREADY_EXISTS u203)
(define-constant ERR_INVALID_DATA u204)
(define-constant ERR_INVALID_SEVERITY u205)
(define-constant ERR_REPORT_NOT_FOUND u206)

;; Regulatory Status Constants
(define-constant STATUS_PENDING u0)
(define-constant STATUS_UNDER_REVIEW u1)
(define-constant STATUS_APPROVED u2)
(define-constant STATUS_REJECTED u3)
(define-constant STATUS_SUSPENDED u4)
(define-constant STATUS_WITHDRAWN u5)

;; Safety Incident Severity Levels
(define-constant SEVERITY_LOW u1)
(define-constant SEVERITY_MEDIUM u2)
(define-constant SEVERITY_HIGH u3)
(define-constant SEVERITY_CRITICAL u4)

;; Compliance Status
(define-constant COMPLIANCE_COMPLIANT u1)
(define-constant COMPLIANCE_NON_COMPLIANT u2)
(define-constant COMPLIANCE_UNDER_REVIEW u3)

;; Data Maps

;; Regulatory Approvals Map
(define-map regulatory-approvals
    { device-id: uint, approval-id: uint }
    {
        approval-type: (string-ascii 50),
        regulatory-body: (string-ascii 100),
        status: uint,
        submission-date: uint,
        review-date: (optional uint),
        approval-date: (optional uint),
        expiry-date: (optional uint),
        conditions: (string-ascii 500),
        reviewer: (optional principal),
        notes: (string-ascii 300)
    }
)

;; Safety Incident Reports Map
(define-map safety-reports
    { report-id: uint }
    {
        device-id: uint,
        incident-type: (string-ascii 100),
        severity: uint,
        description: (string-ascii 1000),
        location: (string-ascii 200),
        reporter: principal,
        reported-date: uint,
        incident-date: uint,
        patient-impact: (string-ascii 300),
        immediate-action: (string-ascii 500),
        investigation-status: uint,
        resolution: (optional (string-ascii 500))
    }
)

;; Post-Market Surveillance Map
(define-map surveillance-data
    { device-id: uint, surveillance-id: uint }
    {
        surveillance-type: (string-ascii 50),
        data-collected: (string-ascii 1000),
        collection-date: uint,
        collector: principal,
        findings: (string-ascii 500),
        risk-level: uint,
        action-required: bool,
        follow-up-date: (optional uint)
    }
)

;; Compliance Records Map
(define-map compliance-records
    { device-id: uint, compliance-id: uint }
    {
        standard: (string-ascii 100),
        requirement: (string-ascii 300),
        status: uint,
        assessment-date: uint,
        assessor: principal,
        evidence: (string-ascii 500),
        gaps: (string-ascii 300),
        corrective-actions: (string-ascii 500),
        due-date: (optional uint)
    }
)

;; Regulatory Agencies Map
(define-map regulatory-agencies
    { agency-id: (string-ascii 20) }
    {
        name: (string-ascii 100),
        jurisdiction: (string-ascii 50),
        contact-info: (string-ascii 200),
        specialization: (string-ascii 100),
        is-active: bool
    }
)

;; Audit Trail Map
(define-map audit-trail
    { audit-id: uint }
    {
        device-id: uint,
        action-type: (string-ascii 50),
        action-details: (string-ascii 300),
        performed-by: principal,
        timestamp: uint,
        related-entity-id: (optional uint),
        impact-level: uint
    }
)

;; Market Authorization Map
(define-map market-authorizations
    { device-id: uint, authorization-id: uint }
    {
        market: (string-ascii 50),
        authorization-number: (string-ascii 100),
        granted-date: uint,
        valid-until: uint,
        conditions: (string-ascii 400),
        status: uint
    }
)

;; Data Variables
(define-data-var next-approval-id uint u1)
(define-data-var next-report-id uint u1)
(define-data-var next-surveillance-id uint u1)
(define-data-var next-compliance-id uint u1)
(define-data-var next-audit-id uint u1)
(define-data-var next-authorization-id uint u1)

;; Authorization Management
(define-map authorized-regulators principal bool)
(define-map authorized-inspectors principal bool)
(define-map authorized-reporters principal bool)

;; Private Functions

;; Check if user has regulatory authority
(define-private (is-regulatory-authority (user principal))
    (or 
        (is-eq user CONTRACT_OWNER)
        (default-to false (map-get? authorized-regulators user))
    )
)

;; Check if user is authorized inspector
(define-private (is-authorized-inspector (user principal))
    (or 
        (is-regulatory-authority user)
        (default-to false (map-get? authorized-inspectors user))
    )
)

;; Check if user can report incidents
(define-private (is-authorized-reporter (user principal))
    (or 
        (is-authorized-inspector user)
        (default-to false (map-get? authorized-reporters user))
    )
)

;; Validate severity level
(define-private (valid-severity (severity uint))
    (and (>= severity SEVERITY_LOW) (<= severity SEVERITY_CRITICAL))
)

;; Create audit record
(define-private (create-audit-record 
    (device-id uint)
    (action-type (string-ascii 50))
    (action-details (string-ascii 300))
    (related-entity-id (optional uint))
    (impact-level uint)
)
    (let
        (
            (audit-id (var-get next-audit-id))
        )
        (map-set audit-trail
            { audit-id: audit-id }
            {
                device-id: device-id,
                action-type: action-type,
                action-details: action-details,
                performed-by: tx-sender,
                timestamp: u1,
                related-entity-id: related-entity-id,
                impact-level: impact-level
            }
        )
        (var-set next-audit-id (+ audit-id u1))
        audit-id
    )
)

;; Public Functions

;; Submit regulatory approval application
(define-public (submit-regulatory-approval
    (device-id uint)
    (approval-type (string-ascii 50))
    (regulatory-body (string-ascii 100))
    (conditions (string-ascii 500))
)
    (let
        (
            (approval-id (var-get next-approval-id))
        )
        (asserts! (is-authorized-reporter tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (> (len approval-type) u0) (err ERR_INVALID_DATA))
        
        (map-set regulatory-approvals
            { device-id: device-id, approval-id: approval-id }
            {
                approval-type: approval-type,
                regulatory-body: regulatory-body,
                status: STATUS_PENDING,
                submission-date: u1,
                review-date: none,
                approval-date: none,
                expiry-date: none,
                conditions: conditions,
                reviewer: none,
                notes: ""
            }
        )
        
        (create-audit-record device-id "REGULATORY_SUBMISSION" "New regulatory approval submitted" (some approval-id) u2)
        (var-set next-approval-id (+ approval-id u1))
        (ok approval-id)
    )
)

;; Update regulatory approval status
(define-public (update-approval-status
    (device-id uint)
    (approval-id uint)
    (new-status uint)
    (notes (string-ascii 300))
    (expiry-date (optional uint))
)
    (let
        (
            (approval-data (unwrap! (map-get? regulatory-approvals { device-id: device-id, approval-id: approval-id }) (err ERR_DEVICE_NOT_FOUND)))
        )
        (asserts! (is-regulatory-authority tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (<= new-status STATUS_WITHDRAWN) (err ERR_INVALID_STATUS))
        
        (map-set regulatory-approvals
            { device-id: device-id, approval-id: approval-id }
            (merge approval-data {
                status: new-status,
                review-date: (some u1),
                approval-date: (if (is-eq new-status STATUS_APPROVED) (some u1) none),
                expiry-date: expiry-date,
                reviewer: (some tx-sender),
                notes: notes
            })
        )
        
        (create-audit-record device-id "REGULATORY_UPDATE" "Approval status updated" (some approval-id) u3)
        (ok true)
    )
)

;; Report safety incident
(define-public (report-safety-incident
    (device-id uint)
    (incident-type (string-ascii 100))
    (severity uint)
    (description (string-ascii 1000))
    (location (string-ascii 200))
    (incident-date uint)
    (patient-impact (string-ascii 300))
    (immediate-action (string-ascii 500))
)
    (let
        (
            (report-id (var-get next-report-id))
        )
        (asserts! (is-authorized-reporter tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (valid-severity severity) (err ERR_INVALID_SEVERITY))
        (asserts! (> (len incident-type) u0) (err ERR_INVALID_DATA))
        
        (map-set safety-reports
            { report-id: report-id }
            {
                device-id: device-id,
                incident-type: incident-type,
                severity: severity,
                description: description,
                location: location,
                reporter: tx-sender,
                reported-date: u1,
                incident-date: incident-date,
                patient-impact: patient-impact,
                immediate-action: immediate-action,
                investigation-status: STATUS_PENDING,
                resolution: none
            }
        )
        
        (create-audit-record device-id "SAFETY_INCIDENT" "Safety incident reported" (some report-id) severity)
        (var-set next-report-id (+ report-id u1))
        (ok report-id)
    )
)

;; Update safety incident investigation
(define-public (update-incident-investigation
    (report-id uint)
    (investigation-status uint)
    (resolution (optional (string-ascii 500)))
)
    (let
        (
            (report-data (unwrap! (map-get? safety-reports { report-id: report-id }) (err ERR_REPORT_NOT_FOUND)))
            (device-id (get device-id report-data))
        )
        (asserts! (is-authorized-inspector tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (<= investigation-status STATUS_WITHDRAWN) (err ERR_INVALID_STATUS))
        
        (map-set safety-reports
            { report-id: report-id }
            (merge report-data {
                investigation-status: investigation-status,
                resolution: resolution
            })
        )
        
        (create-audit-record device-id "INVESTIGATION_UPDATE" "Incident investigation updated" (some report-id) u2)
        (ok true)
    )
)

;; Add post-market surveillance data
(define-public (add-surveillance-data
    (device-id uint)
    (surveillance-type (string-ascii 50))
    (data-collected (string-ascii 1000))
    (findings (string-ascii 500))
    (risk-level uint)
    (action-required bool)
    (follow-up-date (optional uint))
)
    (let
        (
            (surveillance-id (var-get next-surveillance-id))
        )
        (asserts! (is-authorized-inspector tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (> (len surveillance-type) u0) (err ERR_INVALID_DATA))
        
        (map-set surveillance-data
            { device-id: device-id, surveillance-id: surveillance-id }
            {
                surveillance-type: surveillance-type,
                data-collected: data-collected,
                collection-date: u1,
                collector: tx-sender,
                findings: findings,
                risk-level: risk-level,
                action-required: action-required,
                follow-up-date: follow-up-date
            }
        )
        
        (create-audit-record device-id "SURVEILLANCE_DATA" "Post-market surveillance data added" (some surveillance-id) risk-level)
        (var-set next-surveillance-id (+ surveillance-id u1))
        (ok surveillance-id)
    )
)

;; Record compliance assessment
(define-public (record-compliance-assessment
    (device-id uint)
    (standard (string-ascii 100))
    (requirement (string-ascii 300))
    (status uint)
    (evidence (string-ascii 500))
    (gaps (string-ascii 300))
    (corrective-actions (string-ascii 500))
    (due-date (optional uint))
)
    (let
        (
            (compliance-id (var-get next-compliance-id))
        )
        (asserts! (is-authorized-inspector tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (<= status COMPLIANCE_UNDER_REVIEW) (err ERR_INVALID_STATUS))
        (asserts! (> (len standard) u0) (err ERR_INVALID_DATA))
        
        (map-set compliance-records
            { device-id: device-id, compliance-id: compliance-id }
            {
                standard: standard,
                requirement: requirement,
                status: status,
                assessment-date: u1,
                assessor: tx-sender,
                evidence: evidence,
                gaps: gaps,
                corrective-actions: corrective-actions,
                due-date: due-date
            }
        )
        
        (create-audit-record device-id "COMPLIANCE_ASSESSMENT" "Compliance assessment recorded" (some compliance-id) u2)
        (var-set next-compliance-id (+ compliance-id u1))
        (ok compliance-id)
    )
)

;; Register regulatory agency
(define-public (register-regulatory-agency
    (agency-id (string-ascii 20))
    (name (string-ascii 100))
    (jurisdiction (string-ascii 50))
    (contact-info (string-ascii 200))
    (specialization (string-ascii 100))
)
    (begin
        (asserts! (is-regulatory-authority tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (is-none (map-get? regulatory-agencies { agency-id: agency-id })) (err ERR_ALREADY_EXISTS))
        
        (map-set regulatory-agencies
            { agency-id: agency-id }
            {
                name: name,
                jurisdiction: jurisdiction,
                contact-info: contact-info,
                specialization: specialization,
                is-active: true
            }
        )
        (ok true)
    )
)

;; Grant market authorization
(define-public (grant-market-authorization
    (device-id uint)
    (market (string-ascii 50))
    (authorization-number (string-ascii 100))
    (valid-until uint)
    (conditions (string-ascii 400))
)
    (let
        (
            (authorization-id (var-get next-authorization-id))
        )
        (asserts! (is-regulatory-authority tx-sender) (err ERR_NOT_AUTHORIZED))
        (asserts! (> (len authorization-number) u0) (err ERR_INVALID_DATA))
        
        (map-set market-authorizations
            { device-id: device-id, authorization-id: authorization-id }
            {
                market: market,
                authorization-number: authorization-number,
                granted-date: u1,
                valid-until: valid-until,
                conditions: conditions,
                status: STATUS_APPROVED
            }
        )
        
        (create-audit-record device-id "MARKET_AUTHORIZATION" "Market authorization granted" (some authorization-id) u3)
        (var-set next-authorization-id (+ authorization-id u1))
        (ok authorization-id)
    )
)

;; Authorization Management Functions

;; Authorize regulator
(define-public (authorize-regulator (user principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) (err ERR_NOT_AUTHORIZED))
        (map-set authorized-regulators user true)
        (ok true)
    )
)

;; Authorize inspector
(define-public (authorize-inspector (user principal))
    (begin
        (asserts! (is-regulatory-authority tx-sender) (err ERR_NOT_AUTHORIZED))
        (map-set authorized-inspectors user true)
        (ok true)
    )
)

;; Authorize reporter
(define-public (authorize-reporter (user principal))
    (begin
        (asserts! (is-authorized-inspector tx-sender) (err ERR_NOT_AUTHORIZED))
        (map-set authorized-reporters user true)
        (ok true)
    )
)

;; Read-only Functions

;; Get regulatory approval
(define-read-only (get-regulatory-approval (device-id uint) (approval-id uint))
    (map-get? regulatory-approvals { device-id: device-id, approval-id: approval-id })
)

;; Get safety report
(define-read-only (get-safety-report (report-id uint))
    (map-get? safety-reports { report-id: report-id })
)

;; Get surveillance data
(define-read-only (get-surveillance-data (device-id uint) (surveillance-id uint))
    (map-get? surveillance-data { device-id: device-id, surveillance-id: surveillance-id })
)

;; Get compliance record
(define-read-only (get-compliance-record (device-id uint) (compliance-id uint))
    (map-get? compliance-records { device-id: device-id, compliance-id: compliance-id })
)

;; Get regulatory agency
(define-read-only (get-regulatory-agency (agency-id (string-ascii 20)))
    (map-get? regulatory-agencies { agency-id: agency-id })
)

;; Get market authorization
(define-read-only (get-market-authorization (device-id uint) (authorization-id uint))
    (map-get? market-authorizations { device-id: device-id, authorization-id: authorization-id })
)

;; Get audit record
(define-read-only (get-audit-record (audit-id uint))
    (map-get? audit-trail { audit-id: audit-id })
)

;; Check user permissions
(define-read-only (is-regulator-authorized (user principal))
    (is-regulatory-authority user)
)

(define-read-only (is-inspector-authorized (user principal))
    (is-authorized-inspector user)
)

(define-read-only (is-reporter-authorized (user principal))
    (is-authorized-reporter user)
)

;; Get next IDs
(define-read-only (get-next-report-id)
    (var-get next-report-id)
)

(define-read-only (get-next-approval-id)
    (var-get next-approval-id)
)

;; Get contract owner
(define-read-only (get-contract-owner)
    CONTRACT_OWNER
)
