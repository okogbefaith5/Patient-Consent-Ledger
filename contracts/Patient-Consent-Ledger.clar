(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PATIENT_NOT_FOUND (err u101))
(define-constant ERR_PROVIDER_NOT_FOUND (err u102))
(define-constant ERR_CONSENT_NOT_FOUND (err u103))
(define-constant ERR_INVALID_EXPIRY (err u104))
(define-constant ERR_CONSENT_EXPIRED (err u105))
(define-constant ERR_ALREADY_EXISTS (err u106))
(define-constant ERR_INVALID_SCOPE (err u107))

(define-constant ERR_TEMPLATE_NOT_FOUND (err u108))
(define-constant ERR_TEMPLATE_ALREADY_EXISTS (err u109))
(define-constant ERR_INVALID_TEMPLATE (err u110))

(define-constant ERR_EMERGENCY_CONTACT_EXISTS (err u111))
(define-constant ERR_EMERGENCY_CONTACT_NOT_FOUND (err u112))
(define-constant ERR_EMERGENCY_ACCESS_EXPIRED (err u113))

(define-constant ERR_DELEGATE_NOT_FOUND (err u116))
(define-constant ERR_DELEGATE_ALREADY_EXISTS (err u117))
(define-constant ERR_INSUFFICIENT_APPROVALS (err u118))
(define-constant ERR_PENDING_CONSENT_NOT_FOUND (err u119))

(define-constant ERR_RATE_LIMIT_EXCEEDED (err u114))
(define-constant ERR_RATE_LIMIT_NOT_FOUND (err u115))

(define-constant ERR_CONSENT_NOT_ELIGIBLE (err u120))
(define-constant ERR_AUTO_RENEWAL_DISABLED (err u121))

(define-map patients
  { patient-id: principal }
  {
    name: (string-ascii 100),
    email: (string-ascii 100),
    phone: (string-ascii 20),
    registered-at: uint,
    active: bool
  }
)

(define-map healthcare-providers
  { provider-id: principal }
  {
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    specialty: (string-ascii 100),
    registered-at: uint,
    verified: bool
  }
)

(define-map consent-records
  { patient-id: principal, provider-id: principal, consent-id: uint }
  {
    scope: (string-ascii 200),
    granted-at: uint,
    expires-at: uint,
    revoked: bool,
    revoked-at: (optional uint),
    purpose: (string-ascii 300),
    data-types: (list 10 (string-ascii 50))
  }
)

(define-map consent-counter
  { patient-id: principal }
  { count: uint }
)

(define-data-var total-patients uint u0)
(define-data-var total-providers uint u0)
(define-data-var total-consents uint u0)

(define-public (register-patient (name (string-ascii 100)) (email (string-ascii 100)) (phone (string-ascii 20)))
  (let ((patient-id tx-sender))
    (asserts! (is-none (map-get? patients { patient-id: patient-id })) ERR_ALREADY_EXISTS)
    (map-set patients
      { patient-id: patient-id }
      {
        name: name,
        email: email,
        phone: phone,
        registered-at: stacks-block-height,
        active: true
      }
    )
    (map-set consent-counter { patient-id: patient-id } { count: u0 })
    (var-set total-patients (+ (var-get total-patients) u1))
    (ok patient-id)
  )
)

(define-public (register-healthcare-provider (name (string-ascii 100)) (license-number (string-ascii 50)) (specialty (string-ascii 100)))
  (let ((provider-id tx-sender))
    (asserts! (is-none (map-get? healthcare-providers { provider-id: provider-id })) ERR_ALREADY_EXISTS)
    (map-set healthcare-providers
      { provider-id: provider-id }
      {
        name: name,
        license-number: license-number,
        specialty: specialty,
        registered-at: stacks-block-height,
        verified: false
      }
    )
    (var-set total-providers (+ (var-get total-providers) u1))
    (ok provider-id)
  )
)

(define-public (verify-provider (provider-id principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (match (map-get? healthcare-providers { provider-id: provider-id })
      provider-data
      (begin
        (map-set healthcare-providers
          { provider-id: provider-id }
          (merge provider-data { verified: true })
        )
        (ok true)
      )
      ERR_PROVIDER_NOT_FOUND
    )
  )
)

(define-public (grant-consent 
  (provider-id principal) 
  (scope (string-ascii 200)) 
  (expires-in-blocks uint) 
  (purpose (string-ascii 300))
  (data-types (list 10 (string-ascii 50)))
)
  (let (
    (patient-id tx-sender)
    (current-count (default-to u0 (get count (map-get? consent-counter { patient-id: patient-id }))))
    (consent-id (+ current-count u1))
    (expires-at (+ stacks-block-height expires-in-blocks))
  )
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (asserts! (is-some (map-get? healthcare-providers { provider-id: provider-id })) ERR_PROVIDER_NOT_FOUND)
    (asserts! (> expires-in-blocks u0) ERR_INVALID_EXPIRY)
    (asserts! (> (len scope) u0) ERR_INVALID_SCOPE)
    
    (map-set consent-records
      { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }
      {
        scope: scope,
        granted-at: stacks-block-height,
        expires-at: expires-at,
        revoked: false,
        revoked-at: none,
        purpose: purpose,
        data-types: data-types
      }
    )
    (map-set consent-counter { patient-id: patient-id } { count: consent-id })
    (var-set total-consents (+ (var-get total-consents) u1))
    (ok consent-id)
  )
)

(define-public (revoke-consent (provider-id principal) (consent-id uint))
  (let ((patient-id tx-sender))
    (match (map-get? consent-records { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id })
      consent-data
      (begin
        (asserts! (not (get revoked consent-data)) ERR_CONSENT_NOT_FOUND)
        (map-set consent-records
          { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }
          (merge consent-data { 
            revoked: true, 
            revoked-at: (some stacks-block-height) 
          })
        )
        (ok true)
      )
      ERR_CONSENT_NOT_FOUND
    )
  )
)

(define-public (update-patient-info (name (string-ascii 100)) (email (string-ascii 100)) (phone (string-ascii 20)))
  (let ((patient-id tx-sender))
    (match (map-get? patients { patient-id: patient-id })
      patient-data
      (begin
        (map-set patients
          { patient-id: patient-id }
          (merge patient-data {
            name: name,
            email: email,
            phone: phone
          })
        )
        (ok true)
      )
      ERR_PATIENT_NOT_FOUND
    )
  )
)

(define-public (deactivate-patient)
  (let ((patient-id tx-sender))
    (match (map-get? patients { patient-id: patient-id })
      patient-data
      (begin
        (map-set patients
          { patient-id: patient-id }
          (merge patient-data { active: false })
        )
        (ok true)
      )
      ERR_PATIENT_NOT_FOUND
    )
  )
)

(define-read-only (check-consent-validity (patient-id principal) (provider-id principal) (consent-id uint))
  (match (map-get? consent-records { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id })
    consent-data
    (let (
      (is-expired (>= stacks-block-height (get expires-at consent-data)))
      (is-revoked (get revoked consent-data))
    )
      (ok {
        valid: (and (not is-expired) (not is-revoked)),
        expired: is-expired,
        revoked: is-revoked,
        expires-at: (get expires-at consent-data),
        granted-at: (get granted-at consent-data)
      })
    )
    ERR_CONSENT_NOT_FOUND
  )
)

(define-read-only (get-patient-info (patient-id principal))
  (map-get? patients { patient-id: patient-id })
)

(define-read-only (get-provider-info (provider-id principal))
  (map-get? healthcare-providers { provider-id: provider-id })
)

(define-read-only (get-consent-details (patient-id principal) (provider-id principal) (consent-id uint))
  (map-get? consent-records { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id })
)

(define-read-only (get-patient-consent-count (patient-id principal))
  (default-to u0 (get count (map-get? consent-counter { patient-id: patient-id })))
)

(define-read-only (get-contract-stats)
  (ok {
    total-patients: (var-get total-patients),
    total-providers: (var-get total-providers),
    total-consents: (var-get total-consents),
    contract-owner: CONTRACT_OWNER
  })
)

(define-read-only (is-provider-verified (provider-id principal))
  (match (map-get? healthcare-providers { provider-id: provider-id })
    provider-data (get verified provider-data)
    false
  )
)

(define-read-only (can-access-data (patient-id principal) (provider-id principal) (consent-id uint))
  (match (map-get? consent-records { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id })
    consent-data
    (let (
      (is-expired (>= stacks-block-height (get expires-at consent-data)))
      (is-revoked (get revoked consent-data))
      (provider-verified (is-provider-verified provider-id))
    )
      (and (not is-expired) (not is-revoked) provider-verified)
    )
    false
  )
)

(define-map consent-templates
  { provider-id: principal, template-id: uint }
  {
    name: (string-ascii 100),
    scope: (string-ascii 200),
    purpose: (string-ascii 300),
    data-types: (list 10 (string-ascii 50)),
    default-duration: uint,
    created-at: uint,
    active: bool
  }
)

(define-map template-counter
  { provider-id: principal }
  { count: uint }
)

(define-data-var total-templates uint u0)

(define-public (create-consent-template 
  (name (string-ascii 100))
  (scope (string-ascii 200))
  (purpose (string-ascii 300))
  (data-types (list 10 (string-ascii 50)))
  (default-duration uint)
)
  (let (
    (provider-id tx-sender)
    (current-count (default-to u0 (get count (map-get? template-counter { provider-id: provider-id }))))
    (template-id (+ current-count u1))
  )
    (asserts! (is-some (map-get? healthcare-providers { provider-id: provider-id })) ERR_PROVIDER_NOT_FOUND)
    (asserts! (> (len name) u0) ERR_INVALID_TEMPLATE)
    (asserts! (> (len scope) u0) ERR_INVALID_TEMPLATE)
    (asserts! (> default-duration u0) ERR_INVALID_TEMPLATE)
    
    (map-set consent-templates
      { provider-id: provider-id, template-id: template-id }
      {
        name: name,
        scope: scope,
        purpose: purpose,
        data-types: data-types,
        default-duration: default-duration,
        created-at: stacks-block-height,
        active: true
      }
    )
    (map-set template-counter { provider-id: provider-id } { count: template-id })
    (var-set total-templates (+ (var-get total-templates) u1))
    (ok template-id)
  )
)

(define-public (grant-consent-from-template (provider-id principal) (template-id uint) (custom-duration (optional uint)))
  (let (
    (patient-id tx-sender)
    (template-data (unwrap! (map-get? consent-templates { provider-id: provider-id, template-id: template-id }) ERR_TEMPLATE_NOT_FOUND))
    (duration (default-to (get default-duration template-data) custom-duration))
    (current-count (default-to u0 (get count (map-get? consent-counter { patient-id: patient-id }))))
    (consent-id (+ current-count u1))
  )
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (asserts! (get active template-data) ERR_TEMPLATE_NOT_FOUND)
    (asserts! (> duration u0) ERR_INVALID_EXPIRY)
    
    (map-set consent-records
      { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }
      {
        scope: (get scope template-data),
        granted-at: stacks-block-height,
        expires-at: (+ stacks-block-height duration),
        revoked: false,
        revoked-at: none,
        purpose: (get purpose template-data),
        data-types: (get data-types template-data)
      }
    )
    (map-set consent-counter { patient-id: patient-id } { count: consent-id })
    (var-set total-consents (+ (var-get total-consents) u1))
    (ok consent-id)
  )
)

(define-read-only (get-template-details (provider-id principal) (template-id uint))
  (map-get? consent-templates { provider-id: provider-id, template-id: template-id })
)

(define-read-only (get-provider-template-count (provider-id principal))
  (default-to u0 (get count (map-get? template-counter { provider-id: provider-id })))
)


(define-map emergency-contacts
  { patient-id: principal, contact-address: principal }
  {
    contact-name: (string-ascii 100),
    relationship: (string-ascii 50),
    phone: (string-ascii 20),
    authorized-data-types: (list 5 (string-ascii 50)),
    registered-at: uint,
    active: bool
  }
)

(define-map emergency-access-log
  { patient-id: principal, provider-id: principal, access-id: uint }
  {
    contact-address: principal,
    accessed-at: uint,
    data-accessed: (string-ascii 200),
    justification: (string-ascii 300)
  }
)

(define-map emergency-access-counter
  { patient-id: principal }
  { count: uint }
)

(define-public (register-emergency-contact 
  (contact-address principal)
  (contact-name (string-ascii 100))
  (relationship (string-ascii 50))
  (phone (string-ascii 20))
  (authorized-data-types (list 5 (string-ascii 50)))
)
  (let ((patient-id tx-sender))
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (asserts! (is-none (map-get? emergency-contacts { patient-id: patient-id, contact-address: contact-address })) ERR_EMERGENCY_CONTACT_EXISTS)
    (map-set emergency-contacts
      { patient-id: patient-id, contact-address: contact-address }
      {
        contact-name: contact-name,
        relationship: relationship,
        phone: phone,
        authorized-data-types: authorized-data-types,
        registered-at: stacks-block-height,
        active: true
      }
    )
    (ok true)
  )
)

(define-public (emergency-data-access 
  (patient-id principal)
  (contact-address principal)
  (data-accessed (string-ascii 200))
  (justification (string-ascii 300))
)
  (let (
    (provider-id tx-sender)
    (current-count (default-to u0 (get count (map-get? emergency-access-counter { patient-id: patient-id }))))
    (access-id (+ current-count u1))
  )
    (asserts! (is-some (map-get? healthcare-providers { provider-id: provider-id })) ERR_PROVIDER_NOT_FOUND)
    (asserts! (is-provider-verified provider-id) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? emergency-contacts { patient-id: patient-id, contact-address: contact-address })) ERR_EMERGENCY_CONTACT_NOT_FOUND)
    (map-set emergency-access-log
      { patient-id: patient-id, provider-id: provider-id, access-id: access-id }
      {
        contact-address: contact-address,
        accessed-at: stacks-block-height,
        data-accessed: data-accessed,
        justification: justification
      }
    )
    (map-set emergency-access-counter { patient-id: patient-id } { count: access-id })
    (ok access-id)
  )
)

(define-read-only (get-emergency-contact (patient-id principal) (contact-address principal))
  (map-get? emergency-contacts { patient-id: patient-id, contact-address: contact-address })
)

(define-read-only (get-emergency-access-log (patient-id principal) (provider-id principal) (access-id uint))
  (map-get? emergency-access-log { patient-id: patient-id, provider-id: provider-id, access-id: access-id })
)


(define-map provider-rate-limits
  { provider-id: principal }
  {
    max-accesses-per-period: uint,
    period-blocks: uint,
    set-at: uint,
    active: bool
  }
)

(define-map consent-access-log
  { patient-id: principal, provider-id: principal, consent-id: uint, period-start: uint }
  {
    access-count: uint,
    last-access: uint,
    first-access: uint
  }
)

(define-data-var default-rate-limit uint u100)
(define-data-var default-period-blocks uint u144)

(define-public (set-provider-rate-limit 
  (provider-id principal) 
  (max-accesses uint) 
  (period-blocks uint)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? healthcare-providers { provider-id: provider-id })) ERR_PROVIDER_NOT_FOUND)
    (asserts! (> max-accesses u0) ERR_INVALID_SCOPE)
    (asserts! (> period-blocks u0) ERR_INVALID_SCOPE)
    (map-set provider-rate-limits
      { provider-id: provider-id }
      {
        max-accesses-per-period: max-accesses,
        period-blocks: period-blocks,
        set-at: stacks-block-height,
        active: true
      }
    )
    (ok true)
  )
)

(define-public (track-consent-access (patient-id principal) (provider-id principal) (consent-id uint))
  (let (
    (current-block stacks-block-height)
    (rate-limit-data (map-get? provider-rate-limits { provider-id: provider-id }))
    (period-blocks (match rate-limit-data 
      limit-info (get period-blocks limit-info)
      (var-get default-period-blocks)))
    (max-accesses (match rate-limit-data
      limit-info (get max-accesses-per-period limit-info)
      (var-get default-rate-limit)))
    (period-start (- current-block (mod current-block period-blocks)))
    (access-key { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id, period-start: period-start })
    (existing-access (map-get? consent-access-log access-key))
  )
    (asserts! (is-some (map-get? healthcare-providers { provider-id: provider-id })) ERR_PROVIDER_NOT_FOUND)
    (match existing-access
      access-data
      (let ((new-count (+ (get access-count access-data) u1)))
        (asserts! (<= new-count max-accesses) ERR_RATE_LIMIT_EXCEEDED)
        (map-set consent-access-log access-key
          (merge access-data {
            access-count: new-count,
            last-access: current-block
          })
        )
      )
      (map-set consent-access-log access-key
        {
          access-count: u1,
          last-access: current-block,
          first-access: current-block
        }
      )
    )
    (ok true)
  )
)

(define-read-only (get-access-analytics (patient-id principal) (provider-id principal) (consent-id uint))
  (let (
    (current-block stacks-block-height)
    (rate-limit-data (map-get? provider-rate-limits { provider-id: provider-id }))
    (period-blocks (match rate-limit-data 
      limit-info (get period-blocks limit-info)
      (var-get default-period-blocks)))
    (period-start (- current-block (mod current-block period-blocks)))
    (access-key { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id, period-start: period-start })
  )
    (match (map-get? consent-access-log access-key)
      access-data (ok access-data)
      (ok { access-count: u0, last-access: u0, first-access: u0 })
    )
  )
)

(define-read-only (get-provider-rate-limit (provider-id principal))
  (map-get? provider-rate-limits { provider-id: provider-id })
)

(define-read-only (check-rate-limit-status (patient-id principal) (provider-id principal) (consent-id uint))
  (let (
    (current-block stacks-block-height)
    (rate-limit-data (map-get? provider-rate-limits { provider-id: provider-id }))
    (period-blocks (match rate-limit-data 
      limit-info (get period-blocks limit-info)
      (var-get default-period-blocks)))
    (max-accesses (match rate-limit-data
      limit-info (get max-accesses-per-period limit-info)
      (var-get default-rate-limit)))
    (period-start (- current-block (mod current-block period-blocks)))
    (access-key { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id, period-start: period-start })
    (current-count (match (map-get? consent-access-log access-key)
      access-data (get access-count access-data)
      u0))
  )
    (ok {
      current-accesses: current-count,
      max-accesses: max-accesses,
      remaining-accesses: (if (>= current-count max-accesses) u0 (- max-accesses current-count)),
      period-end-block: (+ period-start period-blocks),
      rate-limited: (>= current-count max-accesses)
    })
  )
)


(define-map consent-delegates
  { patient-id: principal, delegate-address: principal }
  {
    delegate-name: (string-ascii 100),
    relationship: (string-ascii 50),
    authorized-at: uint,
    min-approvals-required: uint,
    active: bool
  }
)

(define-map pending-consents
  { patient-id: principal, pending-id: uint }
  {
    provider-id: principal,
    scope: (string-ascii 200),
    expires-in-blocks: uint,
    purpose: (string-ascii 300),
    data-types: (list 10 (string-ascii 50)),
    created-by: principal,
    created-at: uint,
    approval-count: uint,
    min-approvals: uint,
    finalized: bool
  }
)

(define-map delegate-approval-log
  { patient-id: principal, pending-id: uint, delegate-address: principal }
  {
    approved: bool,
    approved-at: uint
  }
)

(define-map pending-consent-counter
  { patient-id: principal }
  { count: uint }
)

(define-public (authorize-delegate 
  (delegate-address principal)
  (delegate-name (string-ascii 100))
  (relationship (string-ascii 50))
  (min-approvals-required uint)
)
  (let ((patient-id tx-sender))
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (asserts! (is-none (map-get? consent-delegates { patient-id: patient-id, delegate-address: delegate-address })) ERR_DELEGATE_ALREADY_EXISTS)
    (asserts! (> min-approvals-required u0) ERR_INVALID_SCOPE)
    (map-set consent-delegates
      { patient-id: patient-id, delegate-address: delegate-address }
      {
        delegate-name: delegate-name,
        relationship: relationship,
        authorized-at: stacks-block-height,
        min-approvals-required: min-approvals-required,
        active: true
      }
    )
    (map-set pending-consent-counter { patient-id: patient-id } { count: u0 })
    (ok true)
  )
)

(define-public (propose-consent-on-behalf
  (patient-id principal)
  (provider-id principal)
  (scope (string-ascii 200))
  (expires-in-blocks uint)
  (purpose (string-ascii 300))
  (data-types (list 10 (string-ascii 50)))
)
  (let (
    (delegate-address tx-sender)
    (delegate-data (unwrap! (map-get? consent-delegates { patient-id: patient-id, delegate-address: delegate-address }) ERR_DELEGATE_NOT_FOUND))
    (current-count (default-to u0 (get count (map-get? pending-consent-counter { patient-id: patient-id }))))
    (pending-id (+ current-count u1))
    (min-approvals (get min-approvals-required delegate-data))
  )
    (asserts! (get active delegate-data) ERR_UNAUTHORIZED)
    (asserts! (is-some (map-get? patients { patient-id: patient-id })) ERR_PATIENT_NOT_FOUND)
    (asserts! (is-some (map-get? healthcare-providers { provider-id: provider-id })) ERR_PROVIDER_NOT_FOUND)
    (map-set pending-consents
      { patient-id: patient-id, pending-id: pending-id }
      {
        provider-id: provider-id,
        scope: scope,
        expires-in-blocks: expires-in-blocks,
        purpose: purpose,
        data-types: data-types,
        created-by: delegate-address,
        created-at: stacks-block-height,
        approval-count: u1,
        min-approvals: min-approvals,
        finalized: false
      }
    )
    (map-set delegate-approval-log
      { patient-id: patient-id, pending-id: pending-id, delegate-address: delegate-address }
      { approved: true, approved-at: stacks-block-height }
    )
    (map-set pending-consent-counter { patient-id: patient-id } { count: pending-id })
    (if (is-eq min-approvals u1)
      (finalize-delegated-consent patient-id pending-id)
      (ok pending-id)
    )
  )
)

(define-public (approve-pending-consent (patient-id principal) (pending-id uint))
  (let (
    (delegate-address tx-sender)
    (pending-data (unwrap! (map-get? pending-consents { patient-id: patient-id, pending-id: pending-id }) ERR_PENDING_CONSENT_NOT_FOUND))
    (delegate-data (unwrap! (map-get? consent-delegates { patient-id: patient-id, delegate-address: delegate-address }) ERR_DELEGATE_NOT_FOUND))
    (new-approval-count (+ (get approval-count pending-data) u1))
  )
    (asserts! (get active delegate-data) ERR_UNAUTHORIZED)
    (asserts! (not (get finalized pending-data)) ERR_CONSENT_NOT_FOUND)
    (asserts! (is-none (map-get? delegate-approval-log { patient-id: patient-id, pending-id: pending-id, delegate-address: delegate-address })) ERR_ALREADY_EXISTS)
    (map-set delegate-approval-log
      { patient-id: patient-id, pending-id: pending-id, delegate-address: delegate-address }
      { approved: true, approved-at: stacks-block-height }
    )
    (map-set pending-consents
      { patient-id: patient-id, pending-id: pending-id }
      (merge pending-data { approval-count: new-approval-count })
    )
    (if (>= new-approval-count (get min-approvals pending-data))
      (finalize-delegated-consent patient-id pending-id)
      (ok pending-id)
    )
  )
)

(define-private (finalize-delegated-consent (patient-id principal) (pending-id uint))
  (let (
    (pending-data (unwrap! (map-get? pending-consents { patient-id: patient-id, pending-id: pending-id }) ERR_PENDING_CONSENT_NOT_FOUND))
    (current-count (default-to u0 (get count (map-get? consent-counter { patient-id: patient-id }))))
    (consent-id (+ current-count u1))
  )
    (map-set consent-records
      { patient-id: patient-id, provider-id: (get provider-id pending-data), consent-id: consent-id }
      {
        scope: (get scope pending-data),
        granted-at: stacks-block-height,
        expires-at: (+ stacks-block-height (get expires-in-blocks pending-data)),
        revoked: false,
        revoked-at: none,
        purpose: (get purpose pending-data),
        data-types: (get data-types pending-data)
      }
    )
    (map-set consent-counter { patient-id: patient-id } { count: consent-id })
    (map-set pending-consents
      { patient-id: patient-id, pending-id: pending-id }
      (merge pending-data { finalized: true })
    )
    (var-set total-consents (+ (var-get total-consents) u1))
    (ok consent-id)
  )
)

(define-read-only (get-delegate-info (patient-id principal) (delegate-address principal))
  (map-get? consent-delegates { patient-id: patient-id, delegate-address: delegate-address })
)

(define-read-only (get-pending-consent (patient-id principal) (pending-id uint))
  (map-get? pending-consents { patient-id: patient-id, pending-id: pending-id })
)

(define-map consent-renewals
  { patient-id: principal, provider-id: principal, consent-id: uint, renewal-id: uint }
  {
    renewed-at: uint,
    previous-expiry: uint,
    new-expiry: uint,
    renewed-by: principal
  }
)

(define-map renewal-counter
  { patient-id: principal, provider-id: principal, consent-id: uint }
  { count: uint }
)

(define-map auto-renewal-preferences
  { patient-id: principal, provider-id: principal, consent-id: uint }
  {
    auto-renew-enabled: bool,
    renewal-duration: uint,
    max-renewals: uint,
    renewals-executed: uint,
    set-at: uint
  }
)

(define-public (renew-consent (provider-id principal) (consent-id uint) (new-duration uint))
  (let (
    (patient-id tx-sender)
    (consent-data (unwrap! (map-get? consent-records { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }) ERR_CONSENT_NOT_FOUND))
    (current-renewal-count (default-to u0 (get count (map-get? renewal-counter { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }))))
    (renewal-id (+ current-renewal-count u1))
    (previous-expiry (get expires-at consent-data))
    (new-expiry (+ stacks-block-height new-duration))
  )
    (asserts! (not (get revoked consent-data)) ERR_CONSENT_NOT_FOUND)
    (asserts! (> new-duration u0) ERR_INVALID_EXPIRY)
    (map-set consent-records
      { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }
      (merge consent-data { expires-at: new-expiry })
    )
    (map-set consent-renewals
      { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id, renewal-id: renewal-id }
      {
        renewed-at: stacks-block-height,
        previous-expiry: previous-expiry,
        new-expiry: new-expiry,
        renewed-by: patient-id
      }
    )
    (map-set renewal-counter { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id } { count: renewal-id })
    (ok renewal-id)
  )
)

(define-public (set-auto-renewal-preference (provider-id principal) (consent-id uint) (enabled bool) (duration uint) (max-renewals uint))
  (let ((patient-id tx-sender))
    (asserts! (is-some (map-get? consent-records { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id })) ERR_CONSENT_NOT_FOUND)
    (asserts! (or (not enabled) (> duration u0)) ERR_INVALID_EXPIRY)
    (map-set auto-renewal-preferences
      { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }
      {
        auto-renew-enabled: enabled,
        renewal-duration: duration,
        max-renewals: max-renewals,
        renewals-executed: u0,
        set-at: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (execute-auto-renewal (patient-id principal) (provider-id principal) (consent-id uint))
  (let (
    (consent-data (unwrap! (map-get? consent-records { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }) ERR_CONSENT_NOT_FOUND))
    (auto-pref (unwrap! (map-get? auto-renewal-preferences { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }) ERR_AUTO_RENEWAL_DISABLED))
    (current-renewal-count (default-to u0 (get count (map-get? renewal-counter { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }))))
    (renewal-id (+ current-renewal-count u1))
    (renewals-done (get renewals-executed auto-pref))
  )
    (asserts! (get auto-renew-enabled auto-pref) ERR_AUTO_RENEWAL_DISABLED)
    (asserts! (< renewals-done (get max-renewals auto-pref)) ERR_CONSENT_NOT_ELIGIBLE)
    (asserts! (not (get revoked consent-data)) ERR_CONSENT_NOT_FOUND)
    (asserts! (>= stacks-block-height (get expires-at consent-data)) ERR_CONSENT_NOT_ELIGIBLE)
    (map-set consent-records
      { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }
      (merge consent-data { expires-at: (+ stacks-block-height (get renewal-duration auto-pref)) })
    )
    (map-set consent-renewals
      { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id, renewal-id: renewal-id }
      {
        renewed-at: stacks-block-height,
        previous-expiry: (get expires-at consent-data),
        new-expiry: (+ stacks-block-height (get renewal-duration auto-pref)),
        renewed-by: tx-sender
      }
    )
    (map-set auto-renewal-preferences
      { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id }
      (merge auto-pref { renewals-executed: (+ renewals-done u1) })
    )
    (map-set renewal-counter { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id } { count: renewal-id })
    (ok renewal-id)
  )
)

(define-read-only (get-renewal-history (patient-id principal) (provider-id principal) (consent-id uint) (renewal-id uint))
  (map-get? consent-renewals { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id, renewal-id: renewal-id })
)

(define-read-only (get-auto-renewal-preference (patient-id principal) (provider-id principal) (consent-id uint))
  (map-get? auto-renewal-preferences { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id })
)

(define-read-only (is-eligible-for-renewal (patient-id principal) (provider-id principal) (consent-id uint))
  (match (map-get? consent-records { patient-id: patient-id, provider-id: provider-id, consent-id: consent-id })
    consent-data (ok (not (get revoked consent-data)))
    ERR_CONSENT_NOT_FOUND
  )
)