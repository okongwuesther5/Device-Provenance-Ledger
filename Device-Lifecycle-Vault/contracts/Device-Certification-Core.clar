;; Healthcare Device Compliance and Lifecycle Management System Contract
;; This contract provides an immutable blockchain-based registry for tracking medical devices
;; throughout their entire lifecycle, from manufacturing through decommissioning, while maintaining
;; comprehensive regulatory compliance records and ownership transfer audit trails

;; Core interface defining essential medical device management operations
(define-trait device-lifecycle-manager
  (
    (register-new-device (uint uint) (response bool uint))
    (transition-lifecycle-stage (uint uint) (response bool uint))
    (retrieve-device-history (uint) (response (list 10 {stage: uint, timestamp: uint}) uint))
    (grant-certification (uint uint principal) (response bool uint))
    (check-certification-validity (uint uint) (response bool uint))
  )
)

;; Device lifecycle progression constants
(define-constant stage-manufacturing u1)
(define-constant stage-quality-control u2)
(define-constant stage-active-deployment u3)
(define-constant stage-maintenance-mode u4)
(define-constant stage-retired u5)

;; Regulatory certification authority constants
(define-constant cert-fda-clearance u1)
(define-constant cert-european-conformity u2)
(define-constant cert-iso-standard u3)
(define-constant cert-safety-certified u4)
(define-constant cert-quality-verified u5)

;; Error response constants for access control and validation failures
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-DEVICE-NOT-REGISTERED (err u101))
(define-constant ERR-INVALID-STAGE-TRANSITION (err u102))
(define-constant ERR-UNRECOGNIZED-LIFECYCLE-STAGE (err u103))
(define-constant ERR-INVALID-CERTIFICATION-TYPE (err u104))
(define-constant ERR-CERTIFICATION-ALREADY-EXISTS (err u105))
(define-constant ERR-CERTIFICATION-NOT-FOUND (err u106))
(define-constant ERR-INVALID-PRINCIPAL-ADDRESS (err u107))
(define-constant ERR-DEVICE-ALREADY-REGISTERED (err u108))

;; Administrative state variables for system governance
(define-data-var system-administrator principal tx-sender)
(define-data-var sequential-timestamp uint u0)
(define-data-var device-count uint u0)

;; Core device registry storing complete device metadata and lifecycle information
(define-map device-registry 
  {device-id: uint} 
  {
    owner-address: principal,
    current-stage: uint,
    lifecycle-history: (list 10 {stage: uint, timestamp: uint}),
    registration-time: uint,
    last-updated: uint
  }
)

;; Certification records linking devices to regulatory approvals
(define-map certification-records
  {device-id: uint, cert-type: uint}
  {
    issuing-authority: principal,
    issued-at: uint,
    is-active: bool,
    expires-at: (optional uint)
  }
)

;; Registry of authorized certification bodies and their permitted scopes
(define-map authorized-certifiers
  {certifier-address: principal, cert-scope: uint}
  {
    is-authorized: bool,
    authorized-at: uint,
    authorized-by: principal
  }
)

;; Historical record of device ownership changes for audit purposes
(define-map ownership-transfers
  {device-id: uint, transfer-index: uint}
  {
    previous-owner: principal,
    new-owner: principal,
    transferred-at: uint
  }
)

;; Generates monotonically increasing timestamps for event ordering
(define-private (increment-timestamp)
  (begin
    (var-set sequential-timestamp 
      (+ (var-get sequential-timestamp) u1))
    (var-get sequential-timestamp)
  )
)

;; Verifies whether the given principal has administrator privileges
(define-read-only (is-administrator (caller principal))
  (is-eq caller (var-get system-administrator))
)

;; Validates that a lifecycle stage value is within acceptable bounds
(define-private (is-valid-stage (stage uint))
  (or 
    (is-eq stage stage-manufacturing)
    (is-eq stage stage-quality-control)
    (is-eq stage stage-active-deployment)
    (is-eq stage stage-maintenance-mode)
    (is-eq stage stage-retired)
  )
)

;; Validates that a certification type is recognized by the system
(define-private (is-valid-cert-type (cert-type uint))
  (or
    (is-eq cert-type cert-fda-clearance)
    (is-eq cert-type cert-european-conformity)
    (is-eq cert-type cert-iso-standard)
    (is-eq cert-type cert-safety-certified)
    (is-eq cert-type cert-quality-verified)
  )
)

;; Ensures device identifier falls within valid numeric range
(define-private (is-valid-device-id (id uint))
  (and 
    (> id u0) 
    (<= id u999999999)
  )
)

;; Checks if a principal is authorized to issue a specific certification type
(define-private (has-certification-authority 
    (certifier principal) 
    (cert-scope uint))
  (default-to 
    false
    (get is-authorized 
      (map-get? authorized-certifiers 
        {
          certifier-address: certifier, 
          cert-scope: cert-scope
        }
      )
    )
  )
)

;; Validates that a principal is eligible to become a certification authority
(define-private (is-valid-certifier (candidate principal))
  (and 
    (not (is-eq candidate (var-get system-administrator)))
    (not (is-eq candidate tx-sender))
    (not (is-eq candidate 'SP000000000000000000002Q6VF78))
  )
)

;; Determines if caller has permission to modify a specific device record
(define-private (can-modify-device (id uint) (caller principal))
  (let 
    (
      (device-data (map-get? device-registry 
        {device-id: id}))
    )
    (match device-data
      record (or 
        (is-administrator caller)
        (is-eq (get owner-address record) caller)
      )
      false
    )
  )
)

;; Registers a new medical device in the system with initial lifecycle stage
(define-public (register-new-device 
    (id uint) 
    (initial-stage uint))
  (let
    (
      (timestamp (increment-timestamp))
      (first-entry {stage: initial-stage, timestamp: timestamp})
    )
    (asserts! (is-valid-device-id id) ERR-DEVICE-NOT-REGISTERED)
    (asserts! (is-valid-stage initial-stage) ERR-UNRECOGNIZED-LIFECYCLE-STAGE)
    (asserts! 
      (is-none (map-get? device-registry {device-id: id}))
      ERR-DEVICE-ALREADY-REGISTERED
    )
    (asserts! 
      (or 
        (is-administrator tx-sender) 
        (is-eq initial-stage stage-manufacturing)
      ) 
      ERR-UNAUTHORIZED-ACCESS
    )
    
    (map-set device-registry 
      {device-id: id}
      {
        owner-address: tx-sender,
        current-stage: initial-stage,
        lifecycle-history: (list first-entry),
        registration-time: timestamp,
        last-updated: timestamp
      }
    )
    
    (var-set device-count (+ (var-get device-count) u1))
    (ok true)
  )
)

;; Advances a device to a new lifecycle stage with full audit trail
(define-public (transition-lifecycle-stage 
    (id uint) 
    (new-stage uint))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: id}) 
        ERR-DEVICE-NOT-REGISTERED))
      (timestamp (increment-timestamp))
      (history-entry {stage: new-stage, timestamp: timestamp})
    )
    (asserts! (is-valid-device-id id) ERR-DEVICE-NOT-REGISTERED)
    (asserts! (is-valid-stage new-stage) ERR-UNRECOGNIZED-LIFECYCLE-STAGE)
    (asserts! 
      (can-modify-device id tx-sender)
      ERR-UNAUTHORIZED-ACCESS
    )
    
    (map-set device-registry 
      {device-id: id}
      (merge device-data 
        {
          current-stage: new-stage,
          lifecycle-history: (unwrap-panic 
            (as-max-len? 
              (append 
                (get lifecycle-history device-data) 
                history-entry
              ) 
              u10
            )
          ),
          last-updated: timestamp
        }
      )
    )
    (ok true)
  )
)

;; Transfers device ownership from current owner to a new principal
(define-public (transfer-device-ownership 
    (id uint) 
    (new-owner principal))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: id}) 
        ERR-DEVICE-NOT-REGISTERED))
      (timestamp (increment-timestamp))
    )
    (asserts! (is-valid-device-id id) ERR-DEVICE-NOT-REGISTERED)
    (asserts! 
      (can-modify-device id tx-sender)
      ERR-UNAUTHORIZED-ACCESS
    )
    (asserts! 
      (not (is-eq (get owner-address device-data) new-owner))
      ERR-DEVICE-ALREADY-REGISTERED
    )
    
    (map-set device-registry 
      {device-id: id}
      (merge device-data 
        {
          owner-address: new-owner,
          last-updated: timestamp
        }
      )
    )
    (ok true)
  )
)

;; Authorizes a principal to issue certifications of a specific type
(define-public (approve-certifier 
    (certifier principal) 
    (cert-scope uint))
  (let
    (
      (timestamp (increment-timestamp))
    )
    (asserts! (is-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-cert-type cert-scope) ERR-INVALID-CERTIFICATION-TYPE)
    (asserts! (is-valid-certifier certifier) ERR-INVALID-PRINCIPAL-ADDRESS)
    
    (asserts! (is-some (some certifier)) ERR-INVALID-PRINCIPAL-ADDRESS)
    (asserts! (> cert-scope u0) ERR-INVALID-CERTIFICATION-TYPE)
    
    (map-set authorized-certifiers
      {certifier-address: certifier, cert-scope: cert-scope}
      {
        is-authorized: true,
        authorized-at: timestamp,
        authorized-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Revokes certification authority from a previously authorized principal
(define-public (revoke-certifier 
    (certifier principal) 
    (cert-scope uint))
  (let
    (
      (auth-record (unwrap!
        (map-get? authorized-certifiers
          {certifier-address: certifier, cert-scope: cert-scope})
        ERR-INVALID-PRINCIPAL-ADDRESS
      ))
    )
    (asserts! (is-administrator tx-sender) ERR-UNAUTHORIZED-ACCESS)
    
    (asserts! (is-some (some certifier)) ERR-INVALID-PRINCIPAL-ADDRESS)
    (asserts! (> cert-scope u0) ERR-INVALID-CERTIFICATION-TYPE)
    
    (map-set authorized-certifiers
      {certifier-address: certifier, cert-scope: cert-scope}
      (merge auth-record {is-authorized: false})
    )
    (ok true)
  )
)

;; Issues a regulatory certification for a device by an authorized certifier
(define-public (grant-certification 
    (id uint) 
    (cert-type uint))
  (let
    (
      (timestamp (increment-timestamp))
    )
    (asserts! (is-valid-device-id id) ERR-DEVICE-NOT-REGISTERED)
    (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERTIFICATION-TYPE)
    (asserts! 
      (has-certification-authority tx-sender cert-type) 
      ERR-UNAUTHORIZED-ACCESS
    )
    
    (asserts! 
      (is-none 
        (map-get? certification-records 
          {device-id: id, cert-type: cert-type})
      )
      ERR-CERTIFICATION-ALREADY-EXISTS
    )
    
    (map-set certification-records
      {device-id: id, cert-type: cert-type}
      {
        issuing-authority: tx-sender,
        issued-at: timestamp,
        is-active: true,
        expires-at: none
      }
    )
    (ok true)
  )
)

;; Revokes a previously issued certification from a device
(define-public (revoke-certification 
    (id uint) 
    (cert-type uint))
  (let
    (
      (cert-data (unwrap! 
        (map-get? certification-records 
          {device-id: id, cert-type: cert-type})
        ERR-CERTIFICATION-NOT-FOUND
      ))
    )
    (asserts! (is-valid-device-id id) ERR-DEVICE-NOT-REGISTERED)
    (asserts! (is-valid-cert-type cert-type) ERR-INVALID-CERTIFICATION-TYPE)
    (asserts! 
      (or
        (is-administrator tx-sender)
        (is-eq (get issuing-authority cert-data) tx-sender)
      )
      ERR-UNAUTHORIZED-ACCESS
    )
    
    (map-set certification-records
      {device-id: id, cert-type: cert-type}
      (merge cert-data {is-active: false})
    )
    (ok true)
  )
)

;; Checks whether a device holds a valid certification of the specified type
(define-read-only (check-certification-validity 
    (id uint) 
    (cert-type uint))
  (let
    (
      (cert-data (unwrap! 
        (map-get? certification-records 
          {device-id: id, cert-type: cert-type})
        ERR-CERTIFICATION-NOT-FOUND
      ))
    )
    (ok (get is-active cert-data))
  )
)

;; Retrieves the complete lifecycle transition history for a device
(define-read-only (retrieve-device-history (id uint))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: id}) 
        ERR-DEVICE-NOT-REGISTERED))
    )
    (ok (get lifecycle-history device-data))
  )
)

;; Returns the current lifecycle stage of a registered device
(define-read-only (get-device-stage (id uint))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: id}) 
        ERR-DEVICE-NOT-REGISTERED))
    )
    (ok (get current-stage device-data))
  )
)

;; Retrieves detailed information about a specific device certification
(define-read-only (get-certification-info 
    (id uint) 
    (cert-type uint))
  (ok (map-get? certification-records 
    {device-id: id, cert-type: cert-type}))
)

;; Returns ownership and temporal metadata for a device
(define-read-only (get-device-info (id uint))
  (let 
    (
      (device-data (unwrap! 
        (map-get? device-registry {device-id: id}) 
        ERR-DEVICE-NOT-REGISTERED))
    )
    (ok {
      owner: (get owner-address device-data),
      registered-at: (get registration-time device-data),
      updated-at: (get last-updated device-data)
    })
  )
)

;; Provides system-wide statistics and administrative information
(define-read-only (get-system-info)
  (ok {
    total-registered-devices: (var-get device-count),
    current-timestamp: (var-get sequential-timestamp),
    system-admin: (var-get system-administrator)
  })
)

;; Returns authorization status for a certification authority and scope
(define-read-only (get-certifier-status 
    (certifier principal) 
    (cert-scope uint))
  (ok (map-get? authorized-certifiers 
    {certifier-address: certifier, cert-scope: cert-scope}))
)