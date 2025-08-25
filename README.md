# Industrial Property Leasing and Tenant Coordination System

A comprehensive Clarity smart contract system for managing industrial property leasing, tenant coordination, and facility management.

## System Overview

This system provides a complete solution for industrial property management through five interconnected smart contracts:

1. **Tenant Management Contract** - Handles tenant qualification, credit assessment, and registration
2. **Lease Management Contract** - Manages lease agreements, terms, and contract lifecycle
3. **Utility Management Contract** - Monitors utility usage and handles cost allocation
4. **Maintenance Management Contract** - Coordinates maintenance requests and facility management
5. **Environmental Compliance Contract** - Tracks environmental compliance and safety monitoring

## Key Features

### Tenant Qualification & Credit Assessment
- Automated tenant registration and verification
- Credit score tracking and assessment
- Financial qualification validation
- Tenant status management

### Lease Negotiation & Contract Management
- Digital lease agreement creation
- Automated rent collection and tracking
- Lease term management and renewals
- Security deposit handling

### Utility Usage Monitoring & Cost Allocation
- Real-time utility consumption tracking
- Automated cost calculation and allocation
- Multi-tenant utility sharing
- Usage reporting and analytics

### Maintenance Coordination & Facility Management
- Maintenance request submission and tracking
- Service provider coordination
- Cost allocation and billing
- Facility status monitoring

### Environmental Compliance & Safety Monitoring
- Compliance checklist management
- Safety incident reporting
- Environmental metric tracking
- Regulatory requirement monitoring

## Contract Architecture

Each contract is designed to be independent while maintaining data consistency across the system. The contracts use standardized data structures and error handling patterns.

## Data Types

- **Tenant**: Registration info, credit score, status, contact details
- **Lease**: Property ID, tenant ID, terms, rent amount, dates
- **Utility**: Usage data, costs, allocation rules, billing periods
- **Maintenance**: Request details, status, costs, service providers
- **Compliance**: Requirements, status, deadlines, certifications

## Getting Started

1. Deploy contracts in the following order:
    - tenant-management.clar
    - lease-management.clar
    - utility-management.clar
    - maintenance-management.clar
    - environmental-compliance.clar

2. Initialize system parameters
3. Register initial tenants and properties
4. Begin normal operations

## Testing

Run the test suite with:
\`\`\`bash
npm test
\`\`\`

Tests cover all contract functions, error conditions, and integration scenarios.

## Security Considerations

- All contracts implement proper access controls
- Input validation on all public functions
- State consistency checks
- Error handling for edge cases
  \`\`\`

```clar file="contracts/tenant-management.clar"
;; Tenant Management Contract
;; Handles tenant qualification, credit assessment, and registration

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-TENANT-NOT-FOUND (err u101))
(define-constant ERR-TENANT-EXISTS (err u102))
(define-constant ERR-INVALID-CREDIT-SCORE (err u103))
(define-constant ERR-INVALID-INPUT (err u104))

;; Data Variables
(define-data-var next-tenant-id uint u1)

;; Data Maps
(define-map tenants
  { tenant-id: uint }
  {
    name: (string-ascii 100),
    contact-email: (string-ascii 100),
    phone: (string-ascii 20),
    credit-score: uint,
    annual-income: uint,
    status: (string-ascii 20),
    registration-date: uint,
    last-updated: uint
  }
)

(define-map tenant-qualifications
  { tenant-id: uint }
  {
    qualified: bool,
    qualification-date: uint,
    notes: (string-ascii 500)
  }
)

;; Private Functions
(define-private (is-valid-credit-score (score uint))
  (and (>= score u300) (&lt;= score u850))
)

(define-private (calculate-qualification (credit-score uint) (annual-income uint))
  (and (>= credit-score u650) (>= annual-income u50000))
)

;; Public Functions
(define-public (register-tenant 
  (name (string-ascii 100))
  (contact-email (string-ascii 100))
  (phone (string-ascii 20))
  (credit-score uint)
  (annual-income uint))
  (let ((tenant-id (var-get next-tenant-id)))
    (asserts! (is-valid-credit-score credit-score) ERR-INVALID-CREDIT-SCORE)
    (asserts! (> annual-income u0) ERR-INVALID-INPUT)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    
    (map-set tenants
      { tenant-id: tenant-id }
      {
        name: name,
        contact-email: contact-email,
        phone: phone,
        credit-score: credit-score,
        annual-income: annual-income,
        status: "pending",
        registration-date: block-height,
        last-updated: block-height
      }
    )
    
    (let ((qualified (calculate-qualification credit-score annual-income)))
      (map-set tenant-qualifications
        { tenant-id: tenant-id }
        {
          qualified: qualified,
          qualification-date: block-height,
          notes: (if qualified "Meets qualification criteria" "Does not meet minimum requirements")
        }
      )
    )
    
    (var-set next-tenant-id (+ tenant-id u1))
    (ok tenant-id)
  )
)

(define-public (update-tenant-status (tenant-id uint) (new-status (string-ascii 20)))
  (let ((tenant (unwrap! (map-get? tenants { tenant-id: tenant-id }) ERR-TENANT-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    (map-set tenants
      { tenant-id: tenant-id }
      (merge tenant { status: new-status, last-updated: block-height })
    )
    (ok true)
  )
)

(define-public (update-credit-score (tenant-id uint) (new-score uint))
  (let ((tenant (unwrap! (map-get? tenants { tenant-id: tenant-id }) ERR-TENANT-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-credit-score new-score) ERR-INVALID-CREDIT-SCORE)
    
    (map-set tenants
      { tenant-id: tenant-id }
      (merge tenant { credit-score: new-score, last-updated: block-height })
    )
    
    (let ((qualified (calculate-qualification new-score (get annual-income tenant))))
      (map-set tenant-qualifications
        { tenant-id: tenant-id }
        {
          qualified: qualified,
          qualification-date: block-height,
          notes: (if qualified "Updated - meets qualification criteria" "Updated - does not meet minimum requirements")
        }
      )
    )
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-tenant (tenant-id uint))
  (map-get? tenants { tenant-id: tenant-id })
)

(define-read-only (get-tenant-qualification (tenant-id uint))
  (map-get? tenant-qualifications { tenant-id: tenant-id })
)

(define-read-only (is-tenant-qualified (tenant-id uint))
  (match (map-get? tenant-qualifications { tenant-id: tenant-id })
    qualification (get qualified qualification)
    false
  )
)

(define-read-only (get-next-tenant-id)
  (var-get next-tenant-id)
)
