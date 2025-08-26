;; Clinical Laboratory Pricing and Accreditation Management Contract
;; Manages test pricing, turnaround times, and accreditation status

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u500))
(define-constant ERR-PRICE-NOT-FOUND (err u501))
(define-constant ERR-INVALID-PRICE (err u502))
(define-constant ERR-ACCREDITATION-NOT-FOUND (err u503))
(define-constant ERR-INVALID-INPUT (err u504))

;; Data Variables
(define-data-var next-price-id uint u1)
(define-data-var next-accreditation-id uint u1)

;; Data Maps
(define-map test-pricing
  { test-code: (string-ascii 20) }
  {
    test-name: (string-ascii 100),
    base-price: uint,
    urgent-price: uint,
    stat-price: uint,
    currency: (string-ascii 10),
    effective-date: uint,
    last-updated: uint,
    updated-by: principal,
    active: bool
  }
)

(define-map turnaround-times
  { test-code: (string-ascii 20) }
  {
    routine-hours: uint,
    urgent-hours: uint,
    stat-hours: uint,
    collection-to-result: uint,
    average-tat: uint,
    tat-compliance-percent: uint,
    last-calculated: uint
  }
)

(define-map accreditation-records
  { accreditation-id: uint }
  {
    accrediting-body: (string-ascii 100),
    accreditation-type: (string-ascii 50),
    certificate-number: (string-ascii 50),
    issue-date: uint,
    expiry-date: uint,
    scope-of-testing: (list 50 (string-ascii 20)),
    status: (string-ascii 20),
    last-inspection: uint,
    next-inspection: uint,
    inspector-notes: (optional (string-ascii 500))
  }
)

(define-map proficiency-programs
  { program-id: uint }
  {
    provider: (string-ascii 100),
    program-name: (string-ascii 100),
    test-categories: (list 20 (string-ascii 50)),
    enrollment-date: uint,
    last-participation: uint,
    overall-score: uint,
    passing-score: uint,
    status: (string-ascii 20),
    certificate-earned: bool
  }
)

(define-map billing-codes
  { test-code: (string-ascii 20) }
  {
    cpt-code: (string-ascii 10),
    loinc-code: (string-ascii 20),
    description: (string-ascii 200),
    billing-category: (string-ascii 50),
    reimbursement-rate: uint,
    medicare-rate: uint,
    medicaid-rate: uint,
    last-updated: uint
  }
)

(define-map performance-metrics
  { metric-type: (string-ascii 50), period: (string-ascii 20) }
  {
    total-tests: uint,
    average-tat: uint,
    tat-compliance: uint,
    quality-score: uint,
    customer-satisfaction: uint,
    error-rate: uint,
    last-calculated: uint
  }
)

(define-map authorized-managers
  { user: principal }
  {
    role: (string-ascii 50),
    department: (string-ascii 50),
    permissions: (list 10 (string-ascii 50)),
    active: bool
  }
)

;; Private Functions
(define-private (is-authorized-manager (user principal) (required-role (string-ascii 50)))
  (match (map-get? authorized-managers { user: user })
    manager (and (get active manager) (is-eq (get role manager) required-role))
    false
  )
)

(define-private (calculate-price-with-urgency (base-price uint) (urgency (string-ascii 10)))
  (if (is-eq urgency "URGENT")
    (* base-price u150)
    (if (is-eq urgency "STAT")
      (* base-price u200)
      (* base-price u100)
    )
  )
)

;; Public Functions

;; Set test pricing
(define-public (set-test-pricing
  (test-code (string-ascii 20))
  (test-name (string-ascii 100))
  (base-price uint)
  (urgent-price uint)
  (stat-price uint)
  (currency (string-ascii 10))
)
  (begin
    (asserts! (is-authorized-manager tx-sender "PRICING_MANAGER") ERR-NOT-AUTHORIZED)
    (asserts! (> base-price u0) ERR-INVALID-PRICE)
    (asserts! (> urgent-price base-price) ERR-INVALID-PRICE)
    (asserts! (> stat-price urgent-price) ERR-INVALID-PRICE)

    (map-set test-pricing
      { test-code: test-code }
      {
        test-name: test-name,
        base-price: base-price,
        urgent-price: urgent-price,
        stat-price: stat-price,
        currency: currency,
        effective-date: block-height,
        last-updated: block-height,
        updated-by: tx-sender,
        active: true
      }
    )

    (ok true)
  )
)

;; Update turnaround times
(define-public (update-turnaround-times
  (test-code (string-ascii 20))
  (routine-hours uint)
  (urgent-hours uint)
  (stat-hours uint)
  (collection-to-result uint)
  (average-tat uint)
  (tat-compliance-percent uint)
)
  (begin
    (asserts! (is-authorized-manager tx-sender "LAB_MANAGER") ERR-NOT-AUTHORIZED)
    (asserts! (> routine-hours urgent-hours) ERR-INVALID-INPUT)
    (asserts! (> urgent-hours stat-hours) ERR-INVALID-INPUT)
    (asserts! (<= tat-compliance-percent u100) ERR-INVALID-INPUT)

    (map-set turnaround-times
      { test-code: test-code }
      {
        routine-hours: routine-hours,
        urgent-hours: urgent-hours,
        stat-hours: stat-hours,
        collection-to-result: collection-to-result,
        average-tat: average-tat,
        tat-compliance-percent: tat-compliance-percent,
        last-calculated: block-height
      }
    )

    (ok true)
  )
)

;; Add accreditation record
(define-public (add-accreditation
  (accrediting-body (string-ascii 100))
  (accreditation-type (string-ascii 50))
  (certificate-number (string-ascii 50))
  (issue-date uint)
  (expiry-date uint)
  (scope-of-testing (list 50 (string-ascii 20)))
  (last-inspection uint)
  (next-inspection uint)
)
  (let ((accreditation-id (var-get next-accreditation-id)))
    (asserts! (is-authorized-manager tx-sender "QUALITY_MANAGER") ERR-NOT-AUTHORIZED)
    (asserts! (> expiry-date issue-date) ERR-INVALID-INPUT)
    (asserts! (> next-inspection last-inspection) ERR-INVALID-INPUT)
    (asserts! (> (len scope-of-testing) u0) ERR-INVALID-INPUT)

    (map-set accreditation-records
      { accreditation-id: accreditation-id }
      {
        accrediting-body: accrediting-body,
        accreditation-type: accreditation-type,
        certificate-number: certificate-number,
        issue-date: issue-date,
        expiry-date: expiry-date,
        scope-of-testing: scope-of-testing,
        status: "ACTIVE",
        last-inspection: last-inspection,
        next-inspection: next-inspection,
        inspector-notes: none
      }
    )

    (var-set next-accreditation-id (+ accreditation-id u1))
    (ok accreditation-id)
  )
)

;; Enroll in proficiency program
(define-public (enroll-proficiency-program
  (program-id uint)
  (provider (string-ascii 100))
  (program-name (string-ascii 100))
  (test-categories (list 20 (string-ascii 50)))
  (passing-score uint)
)
  (begin
    (asserts! (is-authorized-manager tx-sender "QUALITY_MANAGER") ERR-NOT-AUTHORIZED)
    (asserts! (> (len test-categories) u0) ERR-INVALID-INPUT)
    (asserts! (> passing-score u0) ERR-INVALID-INPUT)

    (map-set proficiency-programs
      { program-id: program-id }
      {
        provider: provider,
        program-name: program-name,
        test-categories: test-categories,
        enrollment-date: block-height,
        last-participation: u0,
        overall-score: u0,
        passing-score: passing-score,
        status: "ENROLLED",
        certificate-earned: false
      }
    )

    (ok true)
  )
)

;; Update proficiency results
(define-public (update-proficiency-results
  (program-id uint)
  (overall-score uint)
)
  (let ((program (unwrap! (map-get? proficiency-programs { program-id: program-id }) ERR-ACCREDITATION-NOT-FOUND)))
    (asserts! (is-authorized-manager tx-sender "QUALITY_MANAGER") ERR-NOT-AUTHORIZED)
    (asserts! (<= overall-score u100) ERR-INVALID-INPUT)

    (map-set proficiency-programs
      { program-id: program-id }
      (merge program {
        last-participation: block-height,
        overall-score: overall-score,
        status: (if (>= overall-score (get passing-score program)) "PASSED" "FAILED"),
        certificate-earned: (>= overall-score (get passing-score program))
      })
    )

    (ok true)
  )
)

;; Set billing codes
(define-public (set-billing-codes
  (test-code (string-ascii 20))
  (cpt-code (string-ascii 10))
  (loinc-code (string-ascii 20))
  (description (string-ascii 200))
  (billing-category (string-ascii 50))
  (reimbursement-rate uint)
  (medicare-rate uint)
  (medicaid-rate uint)
)
  (begin
    (asserts! (is-authorized-manager tx-sender "BILLING_MANAGER") ERR-NOT-AUTHORIZED)
    (asserts! (> reimbursement-rate u0) ERR-INVALID-INPUT)

    (map-set billing-codes
      { test-code: test-code }
      {
        cpt-code: cpt-code,
        loinc-code: loinc-code,
        description: description,
        billing-category: billing-category,
        reimbursement-rate: reimbursement-rate,
        medicare-rate: medicare-rate,
        medicaid-rate: medicaid-rate,
        last-updated: block-height
      }
    )

    (ok true)
  )
)

;; Update performance metrics
(define-public (update-performance-metrics
  (metric-type (string-ascii 50))
  (period (string-ascii 20))
  (total-tests uint)
  (average-tat uint)
  (tat-compliance uint)
  (quality-score uint)
  (customer-satisfaction uint)
  (error-rate uint)
)
  (begin
    (asserts! (is-authorized-manager tx-sender "LAB_MANAGER") ERR-NOT-AUTHORIZED)
    (asserts! (<= tat-compliance u100) ERR-INVALID-INPUT)
    (asserts! (<= quality-score u100) ERR-INVALID-INPUT)
    (asserts! (<= customer-satisfaction u100) ERR-INVALID-INPUT)

    (map-set performance-metrics
      { metric-type: metric-type, period: period }
      {
        total-tests: total-tests,
        average-tat: average-tat,
        tat-compliance: tat-compliance,
        quality-score: quality-score,
        customer-satisfaction: customer-satisfaction,
        error-rate: error-rate,
        last-calculated: block-height
      }
    )

    (ok true)
  )
)

;; Authorize manager
(define-public (authorize-manager
  (user principal)
  (role (string-ascii 50))
  (department (string-ascii 50))
  (permissions (list 10 (string-ascii 50)))
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    (map-set authorized-managers
      { user: user }
      {
        role: role,
        department: department,
        permissions: permissions,
        active: true
      }
    )

    (ok true)
  )
)

;; Read-only functions

;; Get test pricing
(define-read-only (get-test-pricing (test-code (string-ascii 20)))
  (map-get? test-pricing { test-code: test-code })
)

;; Get turnaround times
(define-read-only (get-turnaround-times (test-code (string-ascii 20)))
  (map-get? turnaround-times { test-code: test-code })
)

;; Get accreditation record
(define-read-only (get-accreditation (accreditation-id uint))
  (map-get? accreditation-records { accreditation-id: accreditation-id })
)

;; Get proficiency program
(define-read-only (get-proficiency-program (program-id uint))
  (map-get? proficiency-programs { program-id: program-id })
)

;; Get billing codes
(define-read-only (get-billing-codes (test-code (string-ascii 20)))
  (map-get? billing-codes { test-code: test-code })
)

;; Get performance metrics
(define-read-only (get-performance-metrics (metric-type (string-ascii 50)) (period (string-ascii 20)))
  (map-get? performance-metrics { metric-type: metric-type, period: period })
)

;; Calculate price for urgency level
(define-read-only (calculate-test-price (test-code (string-ascii 20)) (urgency (string-ascii 10)))
  (match (map-get? test-pricing { test-code: test-code })
    pricing (ok (if (is-eq urgency "URGENT")
                  (get urgent-price pricing)
                  (if (is-eq urgency "STAT")
                    (get stat-price pricing)
                    (get base-price pricing)
                  )
                ))
    ERR-PRICE-NOT-FOUND
  )
)

;; Check manager authorization
(define-read-only (check-manager-authorization (user principal) (role (string-ascii 50)))
  (is-authorized-manager user role)
)

;; Get total accreditations count
(define-read-only (get-accreditations-count)
  (- (var-get next-accreditation-id) u1)
)
