(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PATIENT_NOT_FOUND (err u101))
(define-constant ERR_PROVIDER_NOT_FOUND (err u102))
(define-constant ERR_CONSENT_NOT_FOUND (err u103))
(define-constant ERR_INVALID_EXPIRY (err u104))
(define-constant ERR_CONSENT_EXPIRED (err u105))
(define-constant ERR_ALREADY_EXISTS (err u106))
(define-constant ERR_INVALID_SCOPE (err u107))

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
