;; Conservation Incentive System Contract
;; Reward water conservation efforts, calculate usage efficiency, distribute conservation tokens,
;; manage scarcity pricing, and optimize water allocation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-amount (err u203))
(define-constant err-insufficient-tokens (err u204))
(define-constant err-already-claimed (err u205))
(define-constant err-invalid-efficiency (err u206))
(define-constant err-program-full (err u207))
(define-constant err-invalid-period (err u208))
(define-constant err-scarcity-active (err u209))

;; Token for conservation rewards
(define-fungible-token water-conservation-token)

;; Data structures
(define-map conservation-efforts
  { effort-id: (string-ascii 64) }
  {
    participant: principal,
    rights-id: (string-ascii 64),
    baseline-usage: uint,
    actual-usage: uint,
    conservation-amount: uint,
    conservation-percentage: uint,
    effort-type: (string-ascii 32),
    verification-method: (string-ascii 64),
    start-date: uint,
    end-date: uint,
    status: (string-ascii 16),
    tokens-earned: uint,
    verification-evidence: (string-ascii 256)
  }
)

(define-map efficiency-ratings
  { participant: principal, rating-period: (string-ascii 16) }
  {
    total-allocation: uint,
    total-usage: uint,
    efficiency-score: uint,
    conservation-grade: (string-ascii 8),
    technologies-used: (list 5 (string-ascii 32)),
    improvement-recommendations: (string-ascii 256),
    period-start: uint,
    period-end: uint,
    bonus-multiplier: uint
  }
)

(define-map token-distributions
  { distribution-id: (string-ascii 64) }
  {
    recipient: principal,
    amount: uint,
    distribution-type: (string-ascii 32),
    reason: (string-ascii 128),
    distribution-date: uint,
    vesting-schedule: (string-ascii 32),
    claimed-amount: uint,
    next-claim-date: uint,
    is-complete: bool
  }
)

(define-map scarcity-pricing
  { region: (string-ascii 64), pricing-period: (string-ascii 16) }
  {
    base-price: uint,
    scarcity-multiplier: uint,
    current-price: uint,
    demand-level: (string-ascii 16),
    supply-level: (string-ascii 16),
    emergency-pricing: bool,
    price-adjustment-date: uint,
    market-conditions: (string-ascii 128),
    regulatory-cap: uint
  }
)

(define-map allocation-optimization
  { optimization-id: (string-ascii 64) }
  {
    region: (string-ascii 64),
    total-demand: uint,
    available-supply: uint,
    optimal-distribution: (list 10 uint),
    efficiency-target: uint,
    optimization-algorithm: (string-ascii 32),
    calculation-date: uint,
    implementation-status: (string-ascii 16),
    projected-savings: uint,
    actual-savings: uint
  }
)

(define-map community-programs
  { program-id: (string-ascii 64) }
  {
    program-name: (string-ascii 128),
    organizer: principal,
    region: (string-ascii 64),
    participant-count: uint,
    max-participants: uint,
    conservation-goal: uint,
    current-progress: uint,
    program-type: (string-ascii 32),
    start-date: uint,
    end-date: uint,
    reward-pool: uint,
    status: (string-ascii 16)
  }
)

(define-map program-participants
  { program-id: (string-ascii 64), participant: principal }
  {
    join-date: uint,
    individual-goal: uint,
    progress: uint,
    contribution-score: uint,
    tokens-earned: uint,
    achievements: (list 5 (string-ascii 32)),
    is-active: bool
  }
)

(define-map seasonal-incentives
  { season: (string-ascii 16), region: (string-ascii 64) }
  {
    base-reward-rate: uint,
    bonus-multiplier: uint,
    conservation-threshold: uint,
    maximum-reward: uint,
    active-participants: uint,
    total-rewards-distributed: uint,
    season-start: uint,
    season-end: uint,
    weather-factor: int,
    drought-bonus: uint
  }
)

;; Data variables
(define-data-var effort-counter uint u0)
(define-data-var distribution-counter uint u0)
(define-data-var optimization-counter uint u0)
(define-data-var program-counter uint u0)
(define-data-var total-tokens-minted uint u10000000) ;; 10M initial supply
(define-data-var total-tokens-distributed uint u0)
(define-data-var base-reward-rate uint u100) ;; 100 tokens per unit saved
(define-data-var minimum-conservation-threshold uint u5) ;; 5% minimum savings
(define-data-var emergency-conservation-mode bool false)

;; Private functions
(define-private (generate-effort-id (counter uint))
  (concat "CE-" (int-to-ascii counter))
)

(define-private (generate-distribution-id (counter uint))
  (concat "TD-" (int-to-ascii counter))
)

(define-private (generate-optimization-id (counter uint))
  (concat "AO-" (int-to-ascii counter))
)

(define-private (generate-program-id (counter uint))
  (concat "CP-" (int-to-ascii counter))
)

(define-private (calculate-conservation-percentage (baseline uint) (actual uint))
  (if (> baseline u0)
    (/ (* (- baseline actual) u100) baseline)
    u0
  )
)

(define-private (calculate-efficiency-score (allocation uint) (usage uint))
  (if (> allocation u0)
    (- u100 (/ (* usage u100) allocation))
    u0
  )
)

(define-private (calculate-token-reward (conservation-amount uint) (efficiency-multiplier uint))
  (let (
    (base-reward (* conservation-amount (var-get base-reward-rate)))
    (efficiency-bonus (/ (* base-reward efficiency-multiplier) u100))
  )
    (+ base-reward efficiency-bonus)
  )
)

(define-private (determine-conservation-grade (efficiency-score uint))
  (if (>= efficiency-score u90)
    "A+"
    (if (>= efficiency-score u80)
      "A"
      (if (>= efficiency-score u70)
        "B+"
        (if (>= efficiency-score u60)
          "B"
          (if (>= efficiency-score u50)
            "C"
            "D"
          )
        )
      )
    )
  )
)

(define-private (calculate-scarcity-multiplier (demand-level (string-ascii 16)) (supply-level (string-ascii 16)))
  (if (is-eq demand-level "critical")
    (if (is-eq supply-level "low")
      u300 ;; 3x multiplier for critical demand + low supply
      u200 ;; 2x multiplier for critical demand
    )
    (if (is-eq demand-level "high")
      (if (is-eq supply-level "low")
        u200
        u150
      )
      u100 ;; Normal multiplier
    )
  )
)

(define-private (distribute-tokens (recipient principal) (amount uint))
  (begin
    (try! (ft-mint? water-conservation-token amount recipient))
    (var-set total-tokens-distributed (+ (var-get total-tokens-distributed) amount))
    (ok true)
  )
)

;; Public functions

;; Record conservation effort
(define-public (record-conservation-effort
    (rights-id (string-ascii 64))
    (baseline-usage uint)
    (actual-usage uint)
    (effort-type (string-ascii 32))
    (verification-method (string-ascii 64))
    (verification-evidence (string-ascii 256))
  )
  (let (
    (counter (+ (var-get effort-counter) u1))
    (effort-id (generate-effort-id counter))
    (conservation-amount (if (> baseline-usage actual-usage) (- baseline-usage actual-usage) u0))
    (conservation-percentage (calculate-conservation-percentage baseline-usage actual-usage))
  )
    (asserts! (> baseline-usage u0) err-invalid-amount)
    (asserts! (>= conservation-percentage (var-get minimum-conservation-threshold)) err-invalid-efficiency)
    
    (map-set conservation-efforts
      { effort-id: effort-id }
      {
        participant: tx-sender,
        rights-id: rights-id,
        baseline-usage: baseline-usage,
        actual-usage: actual-usage,
        conservation-amount: conservation-amount,
        conservation-percentage: conservation-percentage,
        effort-type: effort-type,
        verification-method: verification-method,
        start-date: block-height,
        end-date: (+ block-height u1000), ;; 1000 blocks validity
        status: "recorded",
        tokens-earned: u0,
        verification-evidence: verification-evidence
      }
    )
    
    (var-set effort-counter counter)
    (ok effort-id)
  )
)

;; Calculate and update efficiency rating
(define-public (calculate-usage-efficiency
    (participant principal)
    (rating-period (string-ascii 16))
    (total-allocation uint)
    (total-usage uint)
    (technologies-used (list 5 (string-ascii 32)))
  )
  (let (
    (efficiency-score (calculate-efficiency-score total-allocation total-usage))
    (conservation-grade (determine-conservation-grade efficiency-score))
    (bonus-multiplier (if (>= efficiency-score u80) u125 u100)) ;; 25% bonus for high efficiency
  )
    (asserts! (> total-allocation u0) err-invalid-amount)
    
    (map-set efficiency-ratings
      { participant: participant, rating-period: rating-period }
      {
        total-allocation: total-allocation,
        total-usage: total-usage,
        efficiency-score: efficiency-score,
        conservation-grade: conservation-grade,
        technologies-used: technologies-used,
        improvement-recommendations: "Consider upgrading to smart irrigation systems",
        period-start: (- block-height u2000), ;; 2000 blocks ago
        period-end: block-height,
        bonus-multiplier: bonus-multiplier
      }
    )
    
    (ok efficiency-score)
  )
)

;; Distribute conservation tokens
(define-public (distribute-conservation-tokens
    (effort-id (string-ascii 64))
    (verification-status (string-ascii 16))
  )
  (let (
    (counter (+ (var-get distribution-counter) u1))
    (distribution-id (generate-distribution-id counter))
    (effort-info (unwrap! (map-get? conservation-efforts { effort-id: effort-id }) err-not-found))
    (token-reward (calculate-token-reward (get conservation-amount effort-info) u110)) ;; 10% efficiency bonus
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get participant effort-info))) err-unauthorized)
    (asserts! (is-eq (get status effort-info) "recorded") err-already-claimed)
    (asserts! (<= token-reward (var-get total-tokens-minted)) err-insufficient-tokens)
    
    ;; Update effort status and tokens earned
    (map-set conservation-efforts
      { effort-id: effort-id }
      (merge effort-info {
        status: verification-status,
        tokens-earned: token-reward
      })
    )
    
    ;; Record token distribution
    (map-set token-distributions
      { distribution-id: distribution-id }
      {
        recipient: (get participant effort-info),
        amount: token-reward,
        distribution-type: "conservation-reward",
        reason: "Water conservation effort verified",
        distribution-date: block-height,
        vesting-schedule: "immediate",
        claimed-amount: u0,
        next-claim-date: block-height,
        is-complete: false
      }
    )
    
    ;; Distribute tokens
    (try! (distribute-tokens (get participant effort-info) token-reward))
    
    (var-set distribution-counter counter)
    (ok token-reward)
  )
)

;; Manage scarcity pricing
(define-public (manage-scarcity-pricing
    (region (string-ascii 64))
    (pricing-period (string-ascii 16))
    (base-price uint)
    (demand-level (string-ascii 16))
    (supply-level (string-ascii 16))
    (market-conditions (string-ascii 128))
  )
  (let (
    (scarcity-multiplier (calculate-scarcity-multiplier demand-level supply-level))
    (current-price (* base-price (/ scarcity-multiplier u100)))
    (emergency-pricing (and (is-eq demand-level "critical") (is-eq supply-level "low")))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set scarcity-pricing
      { region: region, pricing-period: pricing-period }
      {
        base-price: base-price,
        scarcity-multiplier: scarcity-multiplier,
        current-price: current-price,
        demand-level: demand-level,
        supply-level: supply-level,
        emergency-pricing: emergency-pricing,
        price-adjustment-date: block-height,
        market-conditions: market-conditions,
        regulatory-cap: (* base-price u5) ;; 5x max price cap
      }
    )
    
    (var-set emergency-conservation-mode emergency-pricing)
    (ok current-price)
  )
)

;; Optimize water allocation
(define-public (optimize-water-allocation
    (region (string-ascii 64))
    (total-demand uint)
    (available-supply uint)
    (efficiency-target uint)
    (optimization-algorithm (string-ascii 32))
  )
  (let (
    (counter (+ (var-get optimization-counter) u1))
    (optimization-id (generate-optimization-id counter))
    (optimal-distribution (list u1000 u800 u600 u400 u200 u100 u50 u25 u10 u5))
    (projected-savings (/ (* available-supply u15) u100)) ;; Assume 15% savings
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> available-supply u0) err-invalid-amount)
    
    (map-set allocation-optimization
      { optimization-id: optimization-id }
      {
        region: region,
        total-demand: total-demand,
        available-supply: available-supply,
        optimal-distribution: optimal-distribution,
        efficiency-target: efficiency-target,
        optimization-algorithm: optimization-algorithm,
        calculation-date: block-height,
        implementation-status: "calculated",
        projected-savings: projected-savings,
        actual-savings: u0
      }
    )
    
    (var-set optimization-counter counter)
    (ok optimization-id)
  )
)

;; Create community conservation program
(define-public (create-community-program
    (program-name (string-ascii 128))
    (region (string-ascii 64))
    (max-participants uint)
    (conservation-goal uint)
    (program-type (string-ascii 32))
    (duration-blocks uint)
    (reward-pool uint)
  )
  (let (
    (counter (+ (var-get program-counter) u1))
    (program-id (generate-program-id counter))
  )
    (asserts! (> max-participants u0) err-invalid-amount)
    (asserts! (> conservation-goal u0) err-invalid-amount)
    (asserts! (> reward-pool u0) err-invalid-amount)
    
    (map-set community-programs
      { program-id: program-id }
      {
        program-name: program-name,
        organizer: tx-sender,
        region: region,
        participant-count: u0,
        max-participants: max-participants,
        conservation-goal: conservation-goal,
        current-progress: u0,
        program-type: program-type,
        start-date: block-height,
        end-date: (+ block-height duration-blocks),
        reward-pool: reward-pool,
        status: "active"
      }
    )
    
    (var-set program-counter counter)
    (ok program-id)
  )
)

;; Join community program
(define-public (join-community-program
    (program-id (string-ascii 64))
    (individual-goal uint)
  )
  (let (
    (program-info (unwrap! (map-get? community-programs { program-id: program-id }) err-not-found))
  )
    (asserts! (is-eq (get status program-info) "active") err-invalid-period)
    (asserts! (< (get participant-count program-info) (get max-participants program-info)) err-program-full)
    (asserts! (> individual-goal u0) err-invalid-amount)
    
    ;; Add participant
    (map-set program-participants
      { program-id: program-id, participant: tx-sender }
      {
        join-date: block-height,
        individual-goal: individual-goal,
        progress: u0,
        contribution-score: u0,
        tokens-earned: u0,
        achievements: (list),
        is-active: true
      }
    )
    
    ;; Update program participant count
    (map-set community-programs
      { program-id: program-id }
      (merge program-info {
        participant-count: (+ (get participant-count program-info) u1)
      })
    )
    
    (ok true)
  )
)

;; Update seasonal incentives
(define-public (update-seasonal-incentives
    (season (string-ascii 16))
    (region (string-ascii 64))
    (seasonal-reward-rate uint)
    (conservation-threshold uint)
    (weather-factor int)
  )
  (let (
    (bonus-multiplier (if (>= weather-factor 0) u100 u150)) ;; Higher rewards during dry conditions
    (drought-bonus (if (< weather-factor -50) u500 u0)) ;; Extra bonus during drought
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set seasonal-incentives
      { season: season, region: region }
      {
        base-reward-rate: seasonal-reward-rate,
        bonus-multiplier: bonus-multiplier,
        conservation-threshold: conservation-threshold,
        maximum-reward: (* seasonal-reward-rate u10), ;; 10x max reward
        active-participants: u0,
        total-rewards-distributed: u0,
        season-start: block-height,
        season-end: (+ block-height u10000), ;; 10000 blocks season
        weather-factor: weather-factor,
        drought-bonus: drought-bonus
      }
    )
    
    (ok true)
  )
)

;; Claim token distribution
(define-public (claim-tokens (distribution-id (string-ascii 64)))
  (let (
    (distribution-info (unwrap! (map-get? token-distributions { distribution-id: distribution-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get recipient distribution-info)) err-unauthorized)
    (asserts! (not (get is-complete distribution-info)) err-already-claimed)
    (asserts! (>= block-height (get next-claim-date distribution-info)) err-invalid-period)
    
    (let (
      (unclaimed-amount (- (get amount distribution-info) (get claimed-amount distribution-info)))
    )
      ;; Mark as complete
      (map-set token-distributions
        { distribution-id: distribution-id }
        (merge distribution-info {
          claimed-amount: (get amount distribution-info),
          is-complete: true
        })
      )
      
      (ok unclaimed-amount)
    )
  )
)

;; Emergency conservation activation
(define-public (activate-emergency-conservation
    (region (string-ascii 64))
    (restriction-level uint)
    (emergency-duration uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set emergency-conservation-mode true)
    (var-set base-reward-rate (* (var-get base-reward-rate) u2)) ;; Double rewards during emergency
    (ok true)
  )
)

;; Read-only functions

;; Get conservation effort
(define-read-only (get-conservation-effort (effort-id (string-ascii 64)))
  (map-get? conservation-efforts { effort-id: effort-id })
)

;; Get efficiency rating
(define-read-only (get-efficiency-rating (participant principal) (rating-period (string-ascii 16)))
  (map-get? efficiency-ratings { participant: participant, rating-period: rating-period })
)

;; Get token distribution
(define-read-only (get-token-distribution (distribution-id (string-ascii 64)))
  (map-get? token-distributions { distribution-id: distribution-id })
)

;; Get scarcity pricing
(define-read-only (get-scarcity-pricing (region (string-ascii 64)) (pricing-period (string-ascii 16)))
  (map-get? scarcity-pricing { region: region, pricing-period: pricing-period })
)

;; Get allocation optimization
(define-read-only (get-allocation-optimization (optimization-id (string-ascii 64)))
  (map-get? allocation-optimization { optimization-id: optimization-id })
)

;; Get community program
(define-read-only (get-community-program (program-id (string-ascii 64)))
  (map-get? community-programs { program-id: program-id })
)

;; Get program participant
(define-read-only (get-program-participant (program-id (string-ascii 64)) (participant principal))
  (map-get? program-participants { program-id: program-id, participant: participant })
)

;; Get seasonal incentives
(define-read-only (get-seasonal-incentives (season (string-ascii 16)) (region (string-ascii 64)))
  (map-get? seasonal-incentives { season: season, region: region })
)

;; Get platform statistics
(define-read-only (get-conservation-stats)
  {
    total-efforts: (var-get effort-counter),
    total-distributions: (var-get distribution-counter),
    total-optimizations: (var-get optimization-counter),
    total-programs: (var-get program-counter),
    tokens-minted: (var-get total-tokens-minted),
    tokens-distributed: (var-get total-tokens-distributed),
    base-reward-rate: (var-get base-reward-rate),
    conservation-threshold: (var-get minimum-conservation-threshold),
    emergency-mode: (var-get emergency-conservation-mode)
  }
)

;; Get user token balance
(define-read-only (get-token-balance (user principal))
  (ft-get-balance water-conservation-token user)
)

;; Calculate potential rewards
(define-read-only (calculate-potential-reward (conservation-amount uint) (efficiency-bonus uint))
  (calculate-token-reward conservation-amount efficiency-bonus)
)

;; Check conservation eligibility
(define-read-only (is-conservation-eligible (baseline uint) (actual uint))
  (let (
    (conservation-percentage (calculate-conservation-percentage baseline actual))
  )
    (>= conservation-percentage (var-get minimum-conservation-threshold))
  )
)
