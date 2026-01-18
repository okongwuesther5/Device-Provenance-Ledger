# Healthcare Device Compliance and Lifecycle Management System

## Overview

This smart contract provides an immutable blockchain-based registry for tracking medical devices throughout their entire lifecycle, from manufacturing through decommissioning. It maintains comprehensive regulatory compliance records and ownership transfer audit trails on the Stacks blockchain using Clarity.

## Features

- Complete device lifecycle tracking from manufacturing to retirement
- Regulatory certification management with multiple authority types
- Ownership transfer audit trails
- Granular access control for device modifications
- Certification authority management
- Comprehensive historical records for compliance auditing

## Device Lifecycle Stages

The system supports five distinct lifecycle stages:

1. **Manufacturing** (stage-manufacturing): Initial production phase
2. **Quality Control** (stage-quality-control): Testing and validation phase
3. **Active Deployment** (stage-active-deployment): In-use operational phase
4. **Maintenance Mode** (stage-maintenance-mode): Service and repair phase
5. **Retired** (stage-retired): Decommissioned and removed from service

## Certification Types

The contract supports five regulatory certification types:

1. **FDA Clearance** (cert-fda-clearance): US Food and Drug Administration approval
2. **European Conformity** (cert-european-conformity): CE marking compliance
3. **ISO Standard** (cert-iso-standard): International Organization for Standardization compliance
4. **Safety Certified** (cert-safety-certified): General safety certifications
5. **Quality Verified** (cert-quality-verified): Quality management system certifications

## Core Functions

### Device Registration and Management

#### register-new-device
```clarity
(register-new-device (id uint) (initial-stage uint))
```
Registers a new medical device in the system with an initial lifecycle stage. Only administrators can register devices in stages other than manufacturing.

**Parameters:**
- `id`: Unique device identifier (1 to 999999999)
- `initial-stage`: Initial lifecycle stage constant

**Returns:** `(response bool uint)`

#### transition-lifecycle-stage
```clarity
(transition-lifecycle-stage (id uint) (new-stage uint))
```
Advances a device to a new lifecycle stage with full audit trail. Only device owners or administrators can perform transitions.

**Parameters:**
- `id`: Device identifier
- `new-stage`: Target lifecycle stage constant

**Returns:** `(response bool uint)`

#### transfer-device-ownership
```clarity
(transfer-device-ownership (id uint) (new-owner principal))
```
Transfers device ownership from the current owner to a new principal. Only current owners or administrators can initiate transfers.

**Parameters:**
- `id`: Device identifier
- `new-owner`: Principal address of new owner

**Returns:** `(response bool uint)`

### Certification Authority Management

#### approve-certifier
```clarity
(approve-certifier (certifier principal) (cert-scope uint))
```
Authorizes a principal to issue certifications of a specific type. Administrator-only function.

**Parameters:**
- `certifier`: Principal to be authorized
- `cert-scope`: Certification type constant

**Returns:** `(response bool uint)`

#### revoke-certifier
```clarity
(revoke-certifier (certifier principal) (cert-scope uint))
```
Revokes certification authority from a previously authorized principal. Administrator-only function.

**Parameters:**
- `certifier`: Principal to be revoked
- `cert-scope`: Certification type constant

**Returns:** `(response bool uint)`

### Certification Management

#### grant-certification
```clarity
(grant-certification (id uint) (cert-type uint))
```
Issues a regulatory certification for a device. Only authorized certifiers for the specific certification type can grant certifications.

**Parameters:**
- `id`: Device identifier
- `cert-type`: Certification type constant

**Returns:** `(response bool uint)`

#### revoke-certification
```clarity
(revoke-certification (id uint) (cert-type uint))
```
Revokes a previously issued certification. Only the issuing authority or system administrator can revoke certifications.

**Parameters:**
- `id`: Device identifier
- `cert-type`: Certification type constant

**Returns:** `(response bool uint)`

### Read-Only Functions

#### retrieve-device-history
```clarity
(retrieve-device-history (id uint))
```
Returns the complete lifecycle transition history for a device, including timestamps.

**Returns:** `(response (list 10 {stage: uint, timestamp: uint}) uint)`

#### get-device-stage
```clarity
(get-device-stage (id uint))
```
Returns the current lifecycle stage of a registered device.

**Returns:** `(response uint uint)`

#### get-device-info
```clarity
(get-device-info (id uint))
```
Returns ownership and temporal metadata for a device.

**Returns:** `(response {owner: principal, registered-at: uint, updated-at: uint} uint)`

#### check-certification-validity
```clarity
(check-certification-validity (id uint) (cert-type uint))
```
Checks whether a device holds a valid certification of the specified type.

**Returns:** `(response bool uint)`

#### get-certification-info
```clarity
(get-certification-info (id uint) (cert-type uint))
```
Retrieves detailed information about a specific device certification.

**Returns:** `(response (optional {...}) uint)`

#### get-certifier-status
```clarity
(get-certifier-status (certifier principal) (cert-scope uint))
```
Returns authorization status for a certification authority and scope.

**Returns:** `(response (optional {...}) uint)`

#### get-system-info
```clarity
(get-system-info)
```
Provides system-wide statistics including total registered devices and current timestamp.

**Returns:** `(response {...} uint)`

## Error Codes

- **u100**: ERR-UNAUTHORIZED-ACCESS - Caller lacks required permissions
- **u101**: ERR-DEVICE-NOT-REGISTERED - Device ID not found in registry
- **u102**: ERR-INVALID-STAGE-TRANSITION - Invalid lifecycle stage transition
- **u103**: ERR-UNRECOGNIZED-LIFECYCLE-STAGE - Invalid lifecycle stage value
- **u104**: ERR-INVALID-CERTIFICATION-TYPE - Invalid certification type value
- **u105**: ERR-CERTIFICATION-ALREADY-EXISTS - Certification already issued
- **u106**: ERR-CERTIFICATION-NOT-FOUND - Certification record not found
- **u107**: ERR-INVALID-PRINCIPAL-ADDRESS - Invalid principal address
- **u108**: ERR-DEVICE-ALREADY-REGISTERED - Device ID already exists

## Access Control

The contract implements a role-based access control system:

- **System Administrator**: Can register devices at any stage, authorize/revoke certifiers, and perform all device operations
- **Device Owners**: Can transition lifecycle stages and transfer ownership of their devices
- **Authorized Certifiers**: Can grant and revoke certifications within their authorized scope
- **General Users**: Can register new devices in manufacturing stage and read public data

## Data Storage

### Device Registry
Stores complete device metadata including owner, current stage, lifecycle history (up to 10 transitions), registration time, and last update timestamp.

### Certification Records
Links devices to regulatory approvals with issuing authority, issuance timestamp, active status, and optional expiration.

### Authorized Certifiers
Maintains registry of principals authorized to issue specific certification types.

### Ownership Transfers
Historical record of all ownership changes for comprehensive audit trails.

## Usage Example

```clarity
;; Register a new device in manufacturing stage
(contract-call? .device-lifecycle register-new-device u1001 stage-manufacturing)

;; Transition device to quality control
(contract-call? .device-lifecycle transition-lifecycle-stage u1001 stage-quality-control)

;; Authorize a certifier for FDA clearance
(contract-call? .device-lifecycle approve-certifier 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 cert-fda-clearance)

;; Grant FDA certification
(contract-call? .device-lifecycle grant-certification u1001 cert-fda-clearance)

;; Check device history
(contract-call? .device-lifecycle retrieve-device-history u1001)
```