;; Water Rights Registry Contract
;; Register water usage rights and allocations, track water consumption patterns,
;; manage seasonal allocations, verify usage compliance, and handle rights transfers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-insufficient-rights (err u103))
(define-constant err-invalid-transfer (err u104))
(define-constant err-expired-rights (err u105))
(define-constant err-usage-exceeded (err u106))
(define-constant err-invalid-region (err u107))
(define-constant err-already-exists (err u108))
(define-constant err-inactive-rights (err u109))
(define-constant err-invalid-season (err u110))

;; Data structures
(define-map water-rights
  { rights-id: (string-ascii 64) }
  {
    holder: principal,
    allocation-amount: uint,
    usage-type: (string-ascii 32),
    region: (string-ascii 64),
    registration-date: uint,
    expiration-date: uint,
    is-active: bool,
    transferable: bool,
    annual-limit: uint,
    current-usage: uint,
    priority-level: uint,
    source-location: (string-ascii 128)
  }
)

(define-map seasonal-allocations
  { rights-id: (string-ascii 64), season: (string-ascii 16) }
  {
    allocated-amount: uint,
    used-amount: uint,
    allocation-date: uint,
    weather-adjustment: int,
    scarcity-factor: uint,
    conservation-bonus: uint,
    emergency-reserve: uint,
    carry-over-from-previous: uint
  }
)

(define-map water-usage-records
  { usage-id: (string-ascii 64) }
  {
    rights-id: (string-ascii 64),
    holder: principal,
    amount-used: uint,
    usage-date: uint,
    usage-purpose: (string-ascii 64),
    meter-reading: uint,
    verification-status: (string-ascii 16),
    efficiency-rating: uint,
    location: (string-ascii 128),
    weather-conditions: (string-ascii 32)
  }
)

(define-map regional-restrictions
  { region: (string-ascii 64) }
  {
    total-capacity: uint,
    allocated-amount: uint,
    available-amount: uint,
    restriction-level: (string-ascii 16),
    drought-status: (string-ascii 16),
    minimum-flow-requirement: uint,
    emergency-reserves: uint,
    conservation-mandate: bool,
    pricing-tier: uint
  }
)

(define-map transfer-requests
  { transfer-id: (string-ascii 64) }
  {
    from-holder: principal,
    to-holder: principal,
    rights-id: (string-ascii 64),
    transfer-amount: uint,
    price-per-unit: uint,
    request-date: uint,
    expiration-date: uint,
    status: (string-ascii 16),
    conditions: (string-ascii 256),
    approval-required: bool
  }
)

(define-map compliance-records
  { compliance-id: (string-ascii 64) }
  {
    rights-id: (string-ascii 64),
    holder: principal,
    compliance-period: (string-ascii 16),
    allocated-amount: uint,
    actual-usage: uint,
    compliance-status: (string-ascii 16),
    penalty-amount: uint,
    bonus-earned: uint,
    inspection-date: uint,
    notes: (string-ascii 512)
  }
)

(define-map water-meters
  { meter-id: (string-ascii 64) }
  {
    rights-id: (string-ascii 64),
    location: (string-ascii 128),
    installation-date: uint,
    last-reading: uint,
    last-reading-date: uint,
    meter-type: (string-ascii 32),
    accuracy-rating: uint,
    maintenance-status: (string-ascii 16),
    automated: bool
  }
)

;; Data variables
(define-data-var rights-counter uint u0)
(define-data-var usage-counter uint u0)
(define-data-var transfer-counter uint u0)
(define-data-var compliance-counter uint u0)
(define-data-var meter-counter uint u0)
(define-data-var total-allocated-water uint u0)
(define-data-var platform-fee-percentage uint u2)
(define-data-var emergency-mode bool false)

;; Private functions
(define-private (generate-rights-id (counter uint))
  (concat "WR-" (int-to-ascii counter))
)

(define-private (generate-usage-id (counter uint))
  (concat "WU-" (int-to-ascii counter))
)

(define-private (generate-transfer-id (counter uint))
  (concat "WT-" (int-to-ascii counter))
)

(define-private (generate-compliance-id (counter uint))
  (concat "WC-" (int-to-ascii counter))
)

(define-private (generate-meter-id (counter uint))
  (concat "WM-" (int-to-ascii counter))
)

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u100)
)

(define-private (is-rights-valid (rights-id (string-ascii 64)))
  (match (map-get? water-rights { rights-id: rights-id })
    rights-info
    (and
      (get is-active rights-info)
      (> (get expiration-date rights-info) block-height)
    )
    false
  )
)

(define-private (calculate-seasonal-adjustment (base-amount uint) (weather-factor int) (scarcity-factor uint))
  (let (
    (weather-adjustment (if (>= weather-factor 0)
      (+ base-amount (to-uint weather-factor))
      (if (> base-amount (to-uint (- weather-factor)))
        (- base-amount (to-uint (- weather-factor)))
        u0
      )
    ))
    (scarcity-adjustment (/ (* weather-adjustment scarcity-factor) u100))
  )
    scarcity-adjustment
  )
)

(define-private (update-regional-allocation (region (string-ascii 64)) (amount uint) (operation (string-ascii 8)))
  (let (
    (region-info (default-to
      {
        total-capacity: u1000000,
        allocated-amount: u0,
        available-amount: u1000000,
        restriction-level: "normal",
        drought-status: "none",
        minimum-flow-requirement: u50000,
        emergency-reserves: u100000,
        conservation-mandate: false,
        pricing-tier: u1
      }
      (map-get? regional-restrictions { region: region })
    ))
  )
    (if (is-eq operation "allocate")
      (begin
        (map-set regional-restrictions
          { region: region }
          (merge region-info {
            allocated-amount: (+ (get allocated-amount region-info) amount),
            available-amount: (- (get available-amount region-info) amount)
          })
        )
        (ok true)
      )
      (if (is-eq operation "release")
        (begin
          (map-set regional-restrictions
            { region: region }
            (merge region-info {
              allocated-amount: (- (get allocated-amount region-info) amount),
              available-amount: (+ (get available-amount region-info) amount)
            })
          )
          (ok true)
        )
        (ok false)
      )
    )
  )
)

(define-private (check-transfer-eligibility (rights-id (string-ascii 64)) (amount uint))
  (match (map-get? water-rights { rights-id: rights-id })
    rights-info
    (and
      (get transferable rights-info)
      (get is-active rights-info)
      (> (get expiration-date rights-info) block-height)
      (<= amount (- (get allocation-amount rights-info) (get current-usage rights-info)))
    )
    false
  )
)

;; Public functions

;; Register new water rights
(define-public (register-water-rights
    (holder principal)
    (allocation-amount uint)
    (usage-type (string-ascii 32))
    (region (string-ascii 64))
    (duration-blocks uint)
    (priority-level uint)
    (source-location (string-ascii 128))
  )
  (let (
    (counter (+ (var-get rights-counter) u1))
    (rights-id (generate-rights-id counter))
    (expiration-date (+ block-height duration-blocks))
  )
    (asserts! (> allocation-amount u0) err-invalid-transfer)
    (asserts! (<= priority-level u10) err-invalid-transfer)
    
    ;; Check regional capacity
    (let (
      (region-info (map-get? regional-restrictions { region: region }))
    )
      (match region-info
        info
        (asserts! (>= (get available-amount info) allocation-amount) err-insufficient-rights)
        true
      )
    )
    
    (map-set water-rights
      { rights-id: rights-id }
      {
        holder: holder,
        allocation-amount: allocation-amount,
        usage-type: usage-type,
        region: region,
        registration-date: block-height,
        expiration-date: expiration-date,
        is-active: true,
        transferable: true,
        annual-limit: allocation-amount,
        current-usage: u0,
        priority-level: priority-level,
        source-location: source-location
      }
    )
    
    ;; Update regional allocations
    (unwrap! (update-regional-allocation region allocation-amount "allocate") err-invalid-region)
    
    (var-set rights-counter counter)
    (var-set total-allocated-water (+ (var-get total-allocated-water) allocation-amount))
    (ok rights-id)
  )
)

;; Allocate seasonal water
(define-public (allocate-seasonal-water
    (rights-id (string-ascii 64))
    (season (string-ascii 16))
    (base-allocation uint)
    (weather-adjustment int)
    (scarcity-factor uint)
  )
  (let (
    (rights-info (unwrap! (map-get? water-rights { rights-id: rights-id }) err-not-found))
    (adjusted-allocation (calculate-seasonal-adjustment base-allocation weather-adjustment scarcity-factor))
  )
    (asserts! (is-rights-valid rights-id) err-expired-rights)
    (asserts! (<= adjusted-allocation (get allocation-amount rights-info)) err-insufficient-rights)
    
    (map-set seasonal-allocations
      { rights-id: rights-id, season: season }
      {
        allocated-amount: adjusted-allocation,
        used-amount: u0,
        allocation-date: block-height,
        weather-adjustment: weather-adjustment,
        scarcity-factor: scarcity-factor,
        conservation-bonus: u0,
        emergency-reserve: (/ adjusted-allocation u10),
        carry-over-from-previous: u0
      }
    )
    
    (ok adjusted-allocation)
  )
)

;; Record water usage
(define-public (record-water-usage
    (rights-id (string-ascii 64))
    (amount-used uint)
    (usage-purpose (string-ascii 64))
    (meter-reading uint)
    (location (string-ascii 128))
    (weather-conditions (string-ascii 32))
  )
  (let (
    (counter (+ (var-get usage-counter) u1))
    (usage-id (generate-usage-id counter))
    (rights-info (unwrap! (map-get? water-rights { rights-id: rights-id }) err-not-found))
  )
    (asserts! (is-rights-valid rights-id) err-expired-rights)
    (asserts! (<= (+ (get current-usage rights-info) amount-used) (get allocation-amount rights-info)) err-usage-exceeded)
    
    (map-set water-usage-records
      { usage-id: usage-id }
      {
        rights-id: rights-id,
        holder: (get holder rights-info),
        amount-used: amount-used,
        usage-date: block-height,
        usage-purpose: usage-purpose,
        meter-reading: meter-reading,
        verification-status: "recorded",
        efficiency-rating: u75,
        location: location,
        weather-conditions: weather-conditions
      }
    )
    
    ;; Update current usage in rights record
    (map-set water-rights
      { rights-id: rights-id }
      (merge rights-info {
        current-usage: (+ (get current-usage rights-info) amount-used)
      })
    )
    
    (var-set usage-counter counter)
    (ok usage-id)
  )
)

;; Transfer water rights
(define-public (transfer-water-rights
    (from-rights-id (string-ascii 64))
    (to-holder principal)
    (transfer-amount uint)
    (price-per-unit uint)
    (conditions (string-ascii 256))
  )
  (let (
    (counter (+ (var-get transfer-counter) u1))
    (transfer-id (generate-transfer-id counter))
    (rights-info (unwrap! (map-get? water-rights { rights-id: from-rights-id }) err-not-found))
    (platform-fee (calculate-platform-fee (* transfer-amount price-per-unit)))
  )
    (asserts! (is-eq tx-sender (get holder rights-info)) err-unauthorized)
    (asserts! (check-transfer-eligibility from-rights-id transfer-amount) err-invalid-transfer)
    
    (map-set transfer-requests
      { transfer-id: transfer-id }
      {
        from-holder: tx-sender,
        to-holder: to-holder,
        rights-id: from-rights-id,
        transfer-amount: transfer-amount,
        price-per-unit: price-per-unit,
        request-date: block-height,
        expiration-date: (+ block-height u1000),
        status: "pending",
        conditions: conditions,
        approval-required: (> transfer-amount u10000)
      }
    )
    
    (var-set transfer-counter counter)
    (ok transfer-id)
  )
)

;; Approve water rights transfer
(define-public (approve-transfer (transfer-id (string-ascii 64)))
  (let (
    (transfer-info (unwrap! (map-get? transfer-requests { transfer-id: transfer-id }) err-not-found))
    (rights-info (unwrap! (map-get? water-rights { rights-id: (get rights-id transfer-info) }) err-not-found))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get from-holder transfer-info))) err-unauthorized)
    (asserts! (is-eq (get status transfer-info) "pending") err-invalid-transfer)
    (asserts! (> (get expiration-date transfer-info) block-height) err-expired-rights)
    
    ;; Create new rights for recipient
    (let (
      (new-counter (+ (var-get rights-counter) u1))
      (new-rights-id (generate-rights-id new-counter))
    )
      (map-set water-rights
        { rights-id: new-rights-id }
        {
          holder: (get to-holder transfer-info),
          allocation-amount: (get transfer-amount transfer-info),
          usage-type: (get usage-type rights-info),
          region: (get region rights-info),
          registration-date: block-height,
          expiration-date: (get expiration-date rights-info),
          is-active: true,
          transferable: true,
          annual-limit: (get transfer-amount transfer-info),
          current-usage: u0,
          priority-level: (get priority-level rights-info),
          source-location: (get source-location rights-info)
        }
      )
      
      ;; Reduce original rights allocation
      (map-set water-rights
        { rights-id: (get rights-id transfer-info) }
        (merge rights-info {
          allocation-amount: (- (get allocation-amount rights-info) (get transfer-amount transfer-info))
        })
      )
      
      ;; Update transfer status
      (map-set transfer-requests
        { transfer-id: transfer-id }
        (merge transfer-info {
          status: "completed"
        })
      )
      
      (var-set rights-counter new-counter)
      (ok new-rights-id)
    )
  )
)

;; Verify usage compliance
(define-public (verify-usage-compliance
    (rights-id (string-ascii 64))
    (compliance-period (string-ascii 16))
    (inspector principal)
    (notes (string-ascii 512))
  )
  (let (
    (counter (+ (var-get compliance-counter) u1))
    (compliance-id (generate-compliance-id counter))
    (rights-info (unwrap! (map-get? water-rights { rights-id: rights-id }) err-not-found))
    (usage-percentage (if (> (get allocation-amount rights-info) u0)
      (/ (* (get current-usage rights-info) u100) (get allocation-amount rights-info))
      u0
    ))
    (compliance-status (if (<= usage-percentage u100) "compliant" "violation"))
    (penalty (if (> usage-percentage u100) (* (- usage-percentage u100) u10) u0))
    (bonus (if (< usage-percentage u80) u500 u0))
  )
    (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender inspector)) err-unauthorized)
    
    (map-set compliance-records
      { compliance-id: compliance-id }
      {
        rights-id: rights-id,
        holder: (get holder rights-info),
        compliance-period: compliance-period,
        allocated-amount: (get allocation-amount rights-info),
        actual-usage: (get current-usage rights-info),
        compliance-status: compliance-status,
        penalty-amount: penalty,
        bonus-earned: bonus,
        inspection-date: block-height,
        notes: notes
      }
    )
    
    (var-set compliance-counter counter)
    (ok compliance-id)
  )
)

;; Install water meter
(define-public (install-water-meter
    (rights-id (string-ascii 64))
    (location (string-ascii 128))
    (meter-type (string-ascii 32))
    (automated bool)
  )
  (let (
    (counter (+ (var-get meter-counter) u1))
    (meter-id (generate-meter-id counter))
    (rights-info (unwrap! (map-get? water-rights { rights-id: rights-id }) err-not-found))
  )
    (asserts! (is-eq tx-sender (get holder rights-info)) err-unauthorized)
    
    (map-set water-meters
      { meter-id: meter-id }
      {
        rights-id: rights-id,
        location: location,
        installation-date: block-height,
        last-reading: u0,
        last-reading-date: u0,
        meter-type: meter-type,
        accuracy-rating: u95,
        maintenance-status: "active",
        automated: automated
      }
    )
    
    (var-set meter-counter counter)
    (ok meter-id)
  )
)

;; Update regional restrictions
(define-public (update-regional-restrictions
    (region (string-ascii 64))
    (restriction-level (string-ascii 16))
    (drought-status (string-ascii 16))
    (conservation-mandate bool)
    (pricing-tier uint)
  )
  (let (
    (region-info (unwrap! (map-get? regional-restrictions { region: region }) err-invalid-region))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set regional-restrictions
      { region: region }
      (merge region-info {
        restriction-level: restriction-level,
        drought-status: drought-status,
        conservation-mandate: conservation-mandate,
        pricing-tier: pricing-tier
      })
    )
    
    (ok true)
  )
)

;; Deactivate water rights
(define-public (deactivate-rights (rights-id (string-ascii 64)))
  (let (
    (rights-info (unwrap! (map-get? water-rights { rights-id: rights-id }) err-not-found))
  )
    (asserts! (or (is-eq tx-sender (get holder rights-info)) (is-eq tx-sender contract-owner)) err-unauthorized)
    
    (map-set water-rights
      { rights-id: rights-id }
      (merge rights-info {
        is-active: false
      })
    )
    
    ;; Release regional allocation
    (unwrap! (update-regional-allocation (get region rights-info) (get allocation-amount rights-info) "release") err-invalid-region)
    
    (ok true)
  )
)

;; Read-only functions

;; Get water rights information
(define-read-only (get-water-rights (rights-id (string-ascii 64)))
  (map-get? water-rights { rights-id: rights-id })
)

;; Get seasonal allocation
(define-read-only (get-seasonal-allocation (rights-id (string-ascii 64)) (season (string-ascii 16)))
  (map-get? seasonal-allocations { rights-id: rights-id, season: season })
)

;; Get usage record
(define-read-only (get-usage-record (usage-id (string-ascii 64)))
  (map-get? water-usage-records { usage-id: usage-id })
)

;; Get regional restrictions
(define-read-only (get-regional-restrictions (region (string-ascii 64)))
  (map-get? regional-restrictions { region: region })
)

;; Get transfer request
(define-read-only (get-transfer-request (transfer-id (string-ascii 64)))
  (map-get? transfer-requests { transfer-id: transfer-id })
)

;; Get compliance record
(define-read-only (get-compliance-record (compliance-id (string-ascii 64)))
  (map-get? compliance-records { compliance-id: compliance-id })
)

;; Get water meter info
(define-read-only (get-water-meter (meter-id (string-ascii 64)))
  (map-get? water-meters { meter-id: meter-id })
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-rights: (var-get rights-counter),
    total-usage-records: (var-get usage-counter),
    total-transfers: (var-get transfer-counter),
    total-compliance-records: (var-get compliance-counter),
    total-meters: (var-get meter-counter),
    total-allocated-water: (var-get total-allocated-water),
    platform-fee: (var-get platform-fee-percentage),
    emergency-mode: (var-get emergency-mode)
  }
)

;; Check rights validity
(define-read-only (is-rights-active (rights-id (string-ascii 64)))
  (is-rights-valid rights-id)
)

;; Get available water for region
(define-read-only (get-regional-availability (region (string-ascii 64)))
  (match (map-get? regional-restrictions { region: region })
    region-info
    {
      available: (get available-amount region-info),
      total-capacity: (get total-capacity region-info),
      utilization: (if (> (get total-capacity region-info) u0)
        (/ (* (get allocated-amount region-info) u100) (get total-capacity region-info))
        u0
      )
    }
    {
      available: u0,
      total-capacity: u0,
      utilization: u0
    }
  )
)
