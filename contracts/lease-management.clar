;; Lease Management Contract
;; Manages lease agreements, terms, and contract lifecycle

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-LEASE-NOT-FOUND (err u201))
(define-constant ERR-LEASE-EXISTS (err u202))
(define-constant ERR-INVALID-DATES (err u203))
(define-constant ERR-INVALID-AMOUNT (err u204))
(define-constant ERR-LEASE-EXPIRED (err u205))

;; Data Variables
(define-data-var next-lease-id uint u1)

;; Data Maps
(define-map leases
  { lease-id: uint }
  {
    property-id: uint,
    tenant-id: uint,
    monthly-rent: uint,
    security-deposit: uint,
    start-date: uint,
    end-date: uint,
    status: (string-ascii 20),
    created-date: uint,
    last-updated: uint
  }
)

(define-map lease-payments
  { lease-id: uint, payment-period: uint }
  {
    amount-due: uint,
    amount-paid: uint,
    due-date: uint,
    paid-date: (optional uint),
    status: (string-ascii 20)
  }
)

(define-map lease-terms
  { lease-id: uint }
  {
    square-footage: uint,
    utilities-included: bool,
    maintenance-responsibility: (string-ascii 50),
    special-terms: (string-ascii 500)
  }
)

;; Private Functions
(define-private (is-valid-date-range (start-date uint) (end-date uint))
  (and (> start-date block-height) (> end-date start-date))
)

(define-private (calculate-payment-period (current-height uint) (start-date uint))
  (if (>= current-height start-date)
    (/ (- current-height start-date) u4320) ;; Assuming ~30 days per period
    u0
  )
)

;; Public Functions
(define-public (create-lease
  (property-id uint)
  (tenant-id uint)
  (monthly-rent uint)
  (security-deposit uint)
  (start-date uint)
  (end-date uint)
  (square-footage uint)
  (utilities-included bool)
  (maintenance-responsibility (string-ascii 50)))
  (let ((lease-id (var-get next-lease-id)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-date-range start-date end-date) ERR-INVALID-DATES)
    (asserts! (> monthly-rent u0) ERR-INVALID-AMOUNT)
    (asserts! (> square-footage u0) ERR-INVALID-AMOUNT)

    (map-set leases
      { lease-id: lease-id }
      {
        property-id: property-id,
        tenant-id: tenant-id,
        monthly-rent: monthly-rent,
        security-deposit: security-deposit,
        start-date: start-date,
        end-date: end-date,
        status: "active",
        created-date: block-height,
        last-updated: block-height
      }
    )

    (map-set lease-terms
      { lease-id: lease-id }
      {
        square-footage: square-footage,
        utilities-included: utilities-included,
        maintenance-responsibility: maintenance-responsibility,
        special-terms: ""
      }
    )

    (var-set next-lease-id (+ lease-id u1))
    (ok lease-id)
  )
)

(define-public (record-payment (lease-id uint) (payment-period uint) (amount uint))
  (let ((lease (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)

    (let ((existing-payment (map-get? lease-payments { lease-id: lease-id, payment-period: payment-period })))
      (match existing-payment
        payment (map-set lease-payments
          { lease-id: lease-id, payment-period: payment-period }
          (merge payment {
            amount-paid: (+ (get amount-paid payment) amount),
            paid-date: (some block-height),
            status: (if (>= (+ (get amount-paid payment) amount) (get amount-due payment)) "paid" "partial")
          })
        )
        (map-set lease-payments
          { lease-id: lease-id, payment-period: payment-period }
          {
            amount-due: (get monthly-rent lease),
            amount-paid: amount,
            due-date: (+ (get start-date lease) (* payment-period u4320)),
            paid-date: (some block-height),
            status: (if (>= amount (get monthly-rent lease)) "paid" "partial")
          }
        )
      )
    )
    (ok true)
  )
)

(define-public (terminate-lease (lease-id uint))
  (let ((lease (unwrap! (map-get? leases { lease-id: lease-id }) ERR-LEASE-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    (map-set leases
      { lease-id: lease-id }
      (merge lease { status: "terminated", last-updated: block-height })
    )
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-lease (lease-id uint))
  (map-get? leases { lease-id: lease-id })
)

(define-read-only (get-lease-payment (lease-id uint) (payment-period uint))
  (map-get? lease-payments { lease-id: lease-id, payment-period: payment-period })
)

(define-read-only (get-lease-terms (lease-id uint))
  (map-get? lease-terms { lease-id: lease-id })
)

(define-read-only (is-lease-active (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease (and (is-eq (get status lease) "active") (> (get end-date lease) block-height))
    false
  )
)

(define-read-only (get-current-payment-period (lease-id uint))
  (match (map-get? leases { lease-id: lease-id })
    lease (calculate-payment-period block-height (get start-date lease))
    u0
  )
)
