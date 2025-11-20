
(define-constant contract-owner tx-sender)
(define-constant err-not-owner (err u100))
(define-constant err-invalid-risk-score (err u101))
(define-constant err-risk-not-found (err u102))

(define-map risk-profiles
  { applicant: principal }
  {
    score: uint,
    pricing-multiplier: uint,
    underwriting-status: (string-ascii 20)
  }
)

(define-map pricing-tiers
  { tier-id: uint }
  {
    min-score: uint,
    max-score: uint,
    base-rate: uint
  }
)

(define-map decision-logs
  { decision-id: uint }
  {
    applicant: principal,
    risk-score: uint,
    decision: (string-ascii 20)
  }
)

(define-data-var next-decision-id uint u0)
(define-data-var total-assessments uint u0)

(define-public (initialize-pricing-tiers)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-not-owner)
    (map-set pricing-tiers { tier-id: u1 } { min-score: u0, max-score: u300, base-rate: u1500 })
    (map-set pricing-tiers { tier-id: u2 } { min-score: u301, max-score: u600, base-rate: u1200 })
    (map-set pricing-tiers { tier-id: u3 } { min-score: u601, max-score: u1000, base-rate: u800 })
    (ok true)
  )
)

(define-public (submit-risk-assessment (applicant principal) (risk-score uint))
  (begin
    (asserts! (and (>= risk-score u0) (<= risk-score u1000)) err-invalid-risk-score)
    (let (
      (pricing-mult (calculate-pricing-multiplier risk-score))
      (decision-id (var-get next-decision-id))
    )
      (map-set risk-profiles
        { applicant: applicant }
        {
          score: risk-score,
          pricing-multiplier: pricing-mult,
          underwriting-status: "pending"
        }
      )
      (map-set decision-logs
        { decision-id: decision-id }
        {
          applicant: applicant,
          risk-score: risk-score,
          decision: "submitted"
        }
      )
      (var-set next-decision-id (+ decision-id u1))
      (var-set total-assessments (+ (var-get total-assessments) u1))
      (ok decision-id)
    )
  )
)

(define-public (approve-application (applicant principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-not-owner)
    (let (
      (profile (map-get? risk-profiles { applicant: applicant }))
      (decision-id (var-get next-decision-id))
    )
      (asserts! (is-some profile) err-risk-not-found)
      (let (
        (current-profile (unwrap-panic profile))
      )
        (map-set risk-profiles
          { applicant: applicant }
          (merge current-profile { underwriting-status: "approved" })
        )
        (map-set decision-logs
          { decision-id: decision-id }
          {
            applicant: applicant,
            risk-score: (get score current-profile),
            decision: "approved"
          }
        )
        (var-set next-decision-id (+ decision-id u1))
        (ok true)
      )
    )
  )
)

(define-public (reject-application (applicant principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-not-owner)
    (let (
      (profile (map-get? risk-profiles { applicant: applicant }))
      (decision-id (var-get next-decision-id))
    )
      (asserts! (is-some profile) err-risk-not-found)
      (let (
        (current-profile (unwrap-panic profile))
      )
        (map-set risk-profiles
          { applicant: applicant }
          (merge current-profile { underwriting-status: "rejected" })
        )
        (map-set decision-logs
          { decision-id: decision-id }
          {
            applicant: applicant,
            risk-score: (get score current-profile),
            decision: "rejected"
          }
        )
        (var-set next-decision-id (+ decision-id u1))
        (ok true)
      )
    )
  )
)

(define-read-only (get-risk-profile (applicant principal))
  (map-get? risk-profiles { applicant: applicant })
)

(define-read-only (get-pricing-tier (tier-id uint))
  (map-get? pricing-tiers { tier-id: tier-id })
)

(define-read-only (get-decision-log (decision-id uint))
  (map-get? decision-logs { decision-id: decision-id })
)

(define-read-only (get-total-assessments)
  (var-get total-assessments)
)

(define-read-only (calculate-pricing-multiplier (risk-score uint))
  (if (and (>= risk-score u0) (<= risk-score u300))
    u150
    (if (and (>= risk-score u301) (<= risk-score u600))
      u120
      (if (and (>= risk-score u601) (<= risk-score u1000))
        u80
        u100
      )
    )
  )
)

