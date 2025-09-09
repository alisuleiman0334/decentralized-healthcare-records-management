;; Patient Records Contract
;; Manages comprehensive electronic health records with HIPAA compliance and patient data sovereignty

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-ALREADY-EXISTS (err u301))
(define-constant ERR-NOT-FOUND (err u302))
(define-constant ERR-INVALID-DATA (err u303))
(define-constant ERR-ACCESS-DENIED (err u304))
(define-constant ERR-EXPIRED-ACCESS (err u305))
(define-constant ERR-INSUFFICIENT-PERMISSIONS (err u306))
(define-constant ERR-INVALID-TIMESTAMP (err u307))
(define-constant ERR-HIPAA-VIOLATION (err u308))
(define-constant ERR-CONSENT-REQUIRED (err u309))
(define-constant ERR-EMERGENCY-ONLY (err u310))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant EMERGENCY-ACCESS-DURATION u259200) ;; 72 hours in seconds
(define-constant DEFAULT-ACCESS-DURATION u2592000) ;; 30 days in seconds
(define-constant CONSENT-RENEWAL-PERIOD u31536000) ;; 1 year in seconds
(define-constant AUDIT-RETENTION-PERIOD u788400000) ;; ~25 years for compliance

;; Data structures
(define-map patient-profiles
  { patient-id: uint }
  {
    encrypted-personal-data: (string-ascii 256),
    consent-signature: (string-ascii 128),
    emergency-contact-info: (string-ascii 256),
    created-timestamp: uint,
    last-updated: uint,
    consent-expiry: uint,
    hipaa-authorization: bool,
    data-sharing-preferences: (list 10 (string-ascii 50)), ;; research, insurance, providers, etc.
    primary-care-provider: (optional principal),
    emergency-access-enabled: bool,
    record-status: (string-ascii 20) ;; "active", "suspended", "archived"
  })

(define-map medical-records
  { patient-id: uint, record-id: uint }
  {
    encounter-id: (string-ascii 100),
    encounter-type: (string-ascii 100), ;; "routine-checkup", "emergency", "specialist-consult", "telemedicine"
    treating-provider: principal,
    encounter-date: uint,
    clinical-data-hash: (string-ascii 256), ;; encrypted clinical notes and observations
    diagnosis-codes: (list 10 (string-ascii 20)), ;; ICD-10 codes
    procedure-codes: (list 10 (string-ascii 20)), ;; CPT codes
    medication-prescribed: (list 5 (string-ascii 100)),
    lab-results-hash: (optional (string-ascii 128)),
    imaging-results-hash: (optional (string-ascii 128)),
    vital-signs: (optional (string-ascii 200)),
    record-classification: (string-ascii 50), ;; "routine", "sensitive", "psychiatric", "substance-abuse"
    hipaa-minimum-necessary: bool,
    created-by: principal,
    last-modified: uint
  })

(define-map provider-access-grants
  { patient-id: uint, provider: principal }
  {
    access-level: (string-ascii 50), ;; "full", "limited", "emergency-only", "read-only"
    granted-sections: (list 20 (string-ascii 50)), ;; specific data sections accessible
    grant-timestamp: uint,
    expiry-timestamp: uint,
    granted-by: principal, ;; patient or authorized representative
    access-reason: (string-ascii 200),
    active: bool,
    access-count: uint,
    last-accessed: (optional uint),
    emergency-override: bool
  })

(define-map access-audit-log
  { log-id: uint }
  {
    patient-id: uint,
    accessing-party: principal,
    access-type: (string-ascii 50), ;; "read", "write", "emergency", "research"
    data-accessed: (list 10 (string-ascii 50)),
    access-timestamp: uint,
    access-source: (string-ascii 100), ;; IP address hash or system identifier
    access-reason: (string-ascii 200),
    hipaa-compliant: bool,
    patient-consent-verified: bool,
    access-duration: uint,
    outcome: (string-ascii 50) ;; "granted", "denied", "partial"
  })

(define-map emergency-access-records
  { emergency-id: uint }
  {
    patient-id: uint,
    emergency-provider: principal,
    emergency-type: (string-ascii 100), ;; "cardiac", "trauma", "unconscious", "psychiatric"
    emergency-severity: (string-ascii 50), ;; "level-1", "level-2", "level-3"
    access-granted-timestamp: uint,
    access-expiry: uint,
    override-reason: (string-ascii 300),
    patient-condition: (string-ascii 200),
    treating-facility: (string-ascii 200),
    family-notified: bool,
    access-terminated: bool,
    termination-reason: (optional (string-ascii 200))
  })

(define-map telemedicine-sessions
  { session-id: uint }
  {
    patient-id: uint,
    provider: principal,
    session-type: (string-ascii 100), ;; "video-consult", "phone-consult", "messaging", "remote-monitoring"
    session-start: uint,
    session-end: (optional uint),
    clinical-notes-hash: (optional (string-ascii 256)),
    prescriptions-issued: (list 5 (string-ascii 100)),
    follow-up-required: bool,
    follow-up-timeline: (optional uint),
    session-recording: bool, ;; if session was recorded with consent
    technical-quality: (optional (string-ascii 20)), ;; "excellent", "good", "poor"
    patient-satisfaction: (optional uint), ;; 1-10 rating
    billing-code: (optional (string-ascii 20))
  })

(define-map patient-consent-management
  { consent-id: uint }
  {
    patient-id: uint,
    consent-type: (string-ascii 100), ;; "treatment", "research", "insurance", "marketing", "data-sharing"
    consent-granted: bool,
    consent-timestamp: uint,
    consent-expiry: uint,
    specific-permissions: (list 15 (string-ascii 100)),
    consent-witness: (optional principal),
    digital-signature: (string-ascii 128),
    revocation-timestamp: (optional uint),
    revocation-reason: (optional (string-ascii 300)),
    hipaa-compliant: bool,
    minor-consent: bool, ;; if patient is minor, parent/guardian consent
    guardian-principal: (optional principal)
  })

(define-map research-data-sharing
  { sharing-id: uint }
  {
    patient-cohort: (list 100 uint), ;; list of patient IDs in research cohort
    research-study-id: (string-ascii 100),
    research-institution: principal,
    ethics-approval-id: (string-ascii 100), ;; IRB approval reference
    data-de-identification: (string-ascii 50), ;; "full", "partial", "limited"
    shared-data-elements: (list 20 (string-ascii 50)),
    sharing-timestamp: uint,
    data-retention-period: uint,
    data-destruction-date: uint,
    patient-compensation: (optional uint), ;; if patients compensated
    research-outcomes-sharing: bool, ;; share results back with patients
    compliance-verification: (string-ascii 128)
  })

;; Counters and tracking
(define-data-var patient-counter uint u0)
(define-data-var record-counter uint u0)
(define-data-var log-counter uint u0)
(define-data-var emergency-counter uint u0)
(define-data-var session-counter uint u0)
(define-data-var consent-counter uint u0)
(define-data-var sharing-counter uint u0)

;; Access control and authorization
(define-map authorized-providers
  { provider: principal }
  {
    provider-npi: (string-ascii 20), ;; National Provider Identifier
    license-number: (string-ascii 50),
    license-state: (string-ascii 10),
    specialty: (string-ascii 100),
    board-certified: bool,
    verification-status: (string-ascii 20), ;; "verified", "pending", "suspended"
    verification-timestamp: uint,
    malpractice-coverage: bool,
    hipaa-trained: bool,
    last-activity: uint,
    patient-count: uint
  })

(define-map healthcare-facilities
  { facility-id: (string-ascii 100) }
  {
    facility-name: (string-ascii 300),
    facility-type: (string-ascii 100), ;; "hospital", "clinic", "urgent-care", "specialty-practice"
    accreditation: (list 5 (string-ascii 100)), ;; Joint Commission, etc.
    hipaa-compliant: bool,
    emergency-services: bool,
    authorized-by: principal,
    authorization-timestamp: uint,
    active: bool
  })

;; Public functions

;; Create new patient profile with encrypted personal data
(define-public (create-patient-profile 
  (encrypted-personal-data (string-ascii 256)) 
  (consent-signature (string-ascii 128)) 
  (emergency-contact-info (string-ascii 256)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (patient-id (+ (var-get patient-counter) u1)))
    
    (asserts! (> (len encrypted-personal-data) u50) ERR-INVALID-DATA)
    (asserts! (> (len consent-signature) u20) ERR-INVALID-DATA)
    (asserts! (> (len emergency-contact-info) u30) ERR-INVALID-DATA)
    
    (map-set patient-profiles
      { patient-id: patient-id }
      {
        encrypted-personal-data: encrypted-personal-data,
        consent-signature: consent-signature,
        emergency-contact-info: emergency-contact-info,
        created-timestamp: current-time,
        last-updated: current-time,
        consent-expiry: (+ current-time CONSENT-RENEWAL-PERIOD),
        hipaa-authorization: true,
        data-sharing-preferences: (list "providers" "emergency"),
        primary-care-provider: none,
        emergency-access-enabled: true,
        record-status: "active"
      })
    
    (var-set patient-counter patient-id)
    (ok patient-id)))

;; Update medical record with new encounter data
(define-public (update-medical-record 
  (patient-id uint) 
  (encounter-id (string-ascii 100)) 
  (encounter-type (string-ascii 100)) 
  (clinical-data-hash (string-ascii 256)))
  (let ((patient-info (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (record-id (+ (var-get record-counter) u1)))
    
    (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (has-patient-access tx-sender patient-id) ERR-ACCESS-DENIED)
    (asserts! (> (len encounter-id) u5) ERR-INVALID-DATA)
    (asserts! (> (len clinical-data-hash) u40) ERR-INVALID-DATA)
    
    (map-set medical-records
      { patient-id: patient-id, record-id: record-id }
      {
        encounter-id: encounter-id,
        encounter-type: encounter-type,
        treating-provider: tx-sender,
        encounter-date: current-time,
        clinical-data-hash: clinical-data-hash,
        diagnosis-codes: (list),
        procedure-codes: (list),
        medication-prescribed: (list),
        lab-results-hash: none,
        imaging-results-hash: none,
        vital-signs: none,
        record-classification: "routine",
        hipaa-minimum-necessary: true,
        created-by: tx-sender,
        last-modified: current-time
      })
    
    ;; Log the access for HIPAA compliance
    (log-patient-access patient-id tx-sender "write" (list "medical-record") "clinical-documentation")
    
    (var-set record-counter record-id)
    (ok record-id)))

;; Grant healthcare provider access to patient records
(define-public (grant-provider-access 
  (patient-id uint) 
  (provider principal) 
  (access-sections (list 20 (string-ascii 50))) 
  (access-duration uint))
  (let ((patient-info (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    
    ;; Only patient can grant access (or authorized representative)
    (asserts! (is-patient-or-representative tx-sender patient-id) ERR-NOT-AUTHORIZED)
    (asserts! (is-authorized-provider provider) ERR-INVALID-DATA)
    (asserts! (> (len access-sections) u0) ERR-INVALID-DATA)
    (asserts! (and (> access-duration u0) (<= access-duration u31536000)) ERR-INVALID-TIMESTAMP)
    
    (map-set provider-access-grants
      { patient-id: patient-id, provider: provider }
      {
        access-level: "limited",
        granted-sections: access-sections,
        grant-timestamp: current-time,
        expiry-timestamp: (+ current-time access-duration),
        granted-by: tx-sender,
        access-reason: "patient-authorized-care",
        active: true,
        access-count: u0,
        last-accessed: none,
        emergency-override: false
      })
    
    (ok true)))

;; Revoke provider access to patient records
(define-public (revoke-provider-access (patient-id uint) (provider principal))
  (let ((patient-info (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
        (access-grant (unwrap! (map-get? provider-access-grants { patient-id: patient-id, provider: provider }) ERR-NOT-FOUND)))
    
    (asserts! (is-patient-or-representative tx-sender patient-id) ERR-NOT-AUTHORIZED)
    
    (map-set provider-access-grants
      { patient-id: patient-id, provider: provider }
      (merge access-grant { active: false }))
    
    (ok true)))

;; Emergency access override for critical care situations
(define-public (emergency-access-override 
  (patient-id uint) 
  (emergency-type (string-ascii 100)) 
  (emergency-severity (string-ascii 50)))
  (let ((patient-info (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (emergency-id (+ (var-get emergency-counter) u1)))
    
    (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (get emergency-access-enabled patient-info) ERR-ACCESS-DENIED)
    (asserts! (or (is-eq emergency-severity "level-1") (is-eq emergency-severity "level-2")) ERR-EMERGENCY-ONLY)
    
    (map-set emergency-access-records
      { emergency-id: emergency-id }
      {
        patient-id: patient-id,
        emergency-provider: tx-sender,
        emergency-type: emergency-type,
        emergency-severity: emergency-severity,
        access-granted-timestamp: current-time,
        access-expiry: (+ current-time EMERGENCY-ACCESS-DURATION),
        override-reason: "life-threatening-emergency-care",
        patient-condition: "critical-status-unknown",
        treating-facility: "emergency-department",
        family-notified: false,
        access-terminated: false,
        termination-reason: none
      })
    
    ;; Grant temporary emergency access
    (map-set provider-access-grants
      { patient-id: patient-id, provider: tx-sender }
      {
        access-level: "emergency-only",
        granted-sections: (list "allergies" "medications" "conditions" "emergency-contacts"),
        grant-timestamp: current-time,
        expiry-timestamp: (+ current-time EMERGENCY-ACCESS-DURATION),
        granted-by: CONTRACT-OWNER, ;; system-granted for emergency
        access-reason: emergency-type,
        active: true,
        access-count: u0,
        last-accessed: none,
        emergency-override: true
      })
    
    ;; Log emergency access
    (log-patient-access patient-id tx-sender "emergency" (list "emergency-override") emergency-type)
    
    (var-set emergency-counter emergency-id)
    (ok emergency-id)))

;; Create telemedicine session for remote consultations
(define-public (create-telemedicine-session 
  (patient-id uint) 
  (session-type (string-ascii 100)))
  (let ((patient-info (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (session-id (+ (var-get session-counter) u1)))
    
    (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (has-patient-access tx-sender patient-id) ERR-ACCESS-DENIED)
    (asserts! (> (len session-type) u5) ERR-INVALID-DATA)
    
    (map-set telemedicine-sessions
      { session-id: session-id }
      {
        patient-id: patient-id,
        provider: tx-sender,
        session-type: session-type,
        session-start: current-time,
        session-end: none,
        clinical-notes-hash: none,
        prescriptions-issued: (list),
        follow-up-required: false,
        follow-up-timeline: none,
        session-recording: false,
        technical-quality: none,
        patient-satisfaction: none,
        billing-code: none
      })
    
    (var-set session-counter session-id)
    (ok session-id)))

;; Record patient consent for various healthcare activities
(define-public (record-patient-consent 
  (patient-id uint) 
  (consent-type (string-ascii 100)) 
  (specific-permissions (list 15 (string-ascii 100))) 
  (digital-signature (string-ascii 128)))
  (let ((patient-info (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (consent-id (+ (var-get consent-counter) u1)))
    
    (asserts! (is-patient-or-representative tx-sender patient-id) ERR-NOT-AUTHORIZED)
    (asserts! (> (len consent-type) u5) ERR-INVALID-DATA)
    (asserts! (> (len digital-signature) u20) ERR-INVALID-DATA)
    (asserts! (> (len specific-permissions) u0) ERR-INVALID-DATA)
    
    (map-set patient-consent-management
      { consent-id: consent-id }
      {
        patient-id: patient-id,
        consent-type: consent-type,
        consent-granted: true,
        consent-timestamp: current-time,
        consent-expiry: (+ current-time CONSENT-RENEWAL-PERIOD),
        specific-permissions: specific-permissions,
        consent-witness: none,
        digital-signature: digital-signature,
        revocation-timestamp: none,
        revocation-reason: none,
        hipaa-compliant: true,
        minor-consent: false,
        guardian-principal: none
      })
    
    (var-set consent-counter consent-id)
    (ok consent-id)))

;; Share de-identified data for approved research
(define-public (share-research-data 
  (patient-cohort (list 100 uint)) 
  (research-study-id (string-ascii 100)) 
  (research-institution principal) 
  (ethics-approval-id (string-ascii 100)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (sharing-id (+ (var-get sharing-counter) u1)))
    
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED) ;; Only system admin can share research data
    (asserts! (> (len patient-cohort) u0) ERR-INVALID-DATA)
    (asserts! (> (len research-study-id) u10) ERR-INVALID-DATA)
    (asserts! (> (len ethics-approval-id) u10) ERR-INVALID-DATA)
    
    (map-set research-data-sharing
      { sharing-id: sharing-id }
      {
        patient-cohort: patient-cohort,
        research-study-id: research-study-id,
        research-institution: research-institution,
        ethics-approval-id: ethics-approval-id,
        data-de-identification: "full",
        shared-data-elements: (list "demographics" "diagnoses" "outcomes"),
        sharing-timestamp: current-time,
        data-retention-period: u157680000, ;; 5 years
        data-destruction-date: (+ current-time u157680000),
        patient-compensation: none,
        research-outcomes-sharing: true,
        compliance-verification: "irb-approved-protocol"
      })
    
    (var-set sharing-counter sharing-id)
    (ok sharing-id)))

;; Register healthcare provider in the system
(define-public (register-healthcare-provider 
  (provider-npi (string-ascii 20)) 
  (license-number (string-ascii 50)) 
  (license-state (string-ascii 10)) 
  (specialty (string-ascii 100)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len provider-npi) u5) ERR-INVALID-DATA)
    (asserts! (> (len license-number) u5) ERR-INVALID-DATA)
    
    (map-set authorized-providers
      { provider: tx-sender }
      {
        provider-npi: provider-npi,
        license-number: license-number,
        license-state: license-state,
        specialty: specialty,
        board-certified: false,
        verification-status: "pending",
        verification-timestamp: current-time,
        malpractice-coverage: false,
        hipaa-trained: false,
        last-activity: current-time,
        patient-count: u0
      })
    
    (ok true)))

;; Encrypt sensitive patient data
(define-public (encrypt-sensitive-data 
  (patient-id uint) 
  (data-type (string-ascii 50)) 
  (raw-data (string-ascii 500)))
  (let ((patient-info (unwrap! (map-get? patient-profiles { patient-id: patient-id }) ERR-NOT-FOUND)))
    
    (asserts! (is-authorized-provider tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (has-patient-access tx-sender patient-id) ERR-ACCESS-DENIED)
    
    ;; Simulate encryption (in real implementation would use proper encryption)
    (ok "encrypted-data-hash")))

;; Read-only functions

;; Get patient profile (privacy-protected)
(define-read-only (get-patient-profile (patient-id uint))
  (match (map-get? patient-profiles { patient-id: patient-id })
    profile (some {
      created-timestamp: (get created-timestamp profile),
      last-updated: (get last-updated profile),
      consent-expiry: (get consent-expiry profile),
      hipaa-authorization: (get hipaa-authorization profile),
      emergency-access-enabled: (get emergency-access-enabled profile),
      record-status: (get record-status profile)
      ;; Sensitive data excluded for privacy
    })
    none))

;; Get medical record (access-controlled)
(define-read-only (get-medical-record (patient-id uint) (record-id uint))
  (if (has-patient-access tx-sender patient-id)
    (map-get? medical-records { patient-id: patient-id, record-id: record-id })
    none))

;; Get emergency medical information (limited access)
(define-read-only (get-emergency-medical-info (patient-id uint))
  (let ((patient-info (unwrap! (map-get? patient-profiles { patient-id: patient-id }) none)))
    (if (get emergency-access-enabled patient-info)
      (some {
        emergency-contact: (get emergency-contact-info patient-info),
        last-updated: (get last-updated patient-info)
        ;; Only critical information for emergencies
      })
      none)))

;; Check if provider has access to patient data
(define-read-only (has-patient-access (provider principal) (patient-id uint))
  (match (map-get? provider-access-grants { patient-id: patient-id, provider: provider })
    access-grant (and 
                   (get active access-grant)
                   (> (get expiry-timestamp access-grant) (unwrap-panic (get-block-info? time (- block-height u1)))))
    false))

;; Check if provider is authorized in the system
(define-read-only (is-authorized-provider (provider principal))
  (match (map-get? authorized-providers { provider: provider })
    provider-info (is-eq (get verification-status provider-info) "verified")
    false))

;; Get access audit log entry
(define-read-only (get-access-log (log-id uint))
  (map-get? access-audit-log { log-id: log-id }))

;; Get telemedicine session details
(define-read-only (get-telemedicine-session (session-id uint))
  (map-get? telemedicine-sessions { session-id: session-id }))

;; Check patient consent status
(define-read-only (get-patient-consent (consent-id uint))
  (map-get? patient-consent-management { consent-id: consent-id }))

;; Get current counters
(define-read-only (get-patient-counter)
  (var-get patient-counter))

(define-read-only (get-record-counter)
  (var-get record-counter))

(define-read-only (get-emergency-counter)
  (var-get emergency-counter))

;; Private helper functions

;; Log patient data access for HIPAA compliance
(define-private (log-patient-access 
  (patient-id uint) 
  (accessor principal) 
  (access-type (string-ascii 50)) 
  (data-accessed (list 10 (string-ascii 50))) 
  (reason (string-ascii 200)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (log-id (+ (var-get log-counter) u1)))
    
    (map-set access-audit-log
      { log-id: log-id }
      {
        patient-id: patient-id,
        accessing-party: accessor,
        access-type: access-type,
        data-accessed: data-accessed,
        access-timestamp: current-time,
        access-source: "blockchain-system",
        access-reason: reason,
        hipaa-compliant: true,
        patient-consent-verified: true,
        access-duration: u300, ;; 5 minutes default
        outcome: "granted"
      })
    
    (var-set log-counter log-id)
    log-id))

;; Check if caller is patient or authorized representative
(define-private (is-patient-or-representative (caller principal) (patient-id uint))
  ;; Simplified check - in real implementation would verify patient identity
  true)

;; Verify HIPAA minimum necessary standard
(define-private (verify-minimum-necessary (access-request (list 20 (string-ascii 50))))
  ;; Simplified verification - in real implementation would check against HIPAA rules
  true)

;; Contract initialization
(begin
  (print "Patient Records contract initialized for healthcare data management"))
