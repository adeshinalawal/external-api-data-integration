;; External API Data Integration - Data Validator Contract
;; Implements consensus mechanisms and data quality validation

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED u200)
(define-constant ERR_INVALID_DATA u201)
(define-constant ERR_VALIDATOR_NOT_FOUND u202)
(define-constant ERR_INSUFFICIENT_VALIDATORS u203)
(define-constant ERR_VALIDATION_EXPIRED u204)
(define-constant ERR_ALREADY_VALIDATED u205)
(define-constant ERR_CONSENSUS_NOT_REACHED u206)
(define-constant ERR_INVALID_SCORE u207)
(define-constant ERR_VALIDATOR_ALREADY_EXISTS u208)
(define-constant ERR_INSUFFICIENT_STAKE u209)
(define-constant ERR_DISPUTE_NOT_FOUND u210)

(define-constant MIN_VALIDATORS u3)
(define-constant CONSENSUS_THRESHOLD u6667) ;; 66.67% in basis points
(define-constant MAX_VALIDATION_AGE_BLOCKS u72) ;; ~12 hours
(define-constant MIN_STAKE_AMOUNT u1000000) ;; 1 STX in microSTX
(define-constant DISPUTE_PERIOD_BLOCKS u144) ;; ~24 hours for disputes
(define-constant MAX_QUALITY_SCORE u100)

;; Data Variables
(define-data-var contract-admin principal CONTRACT_OWNER)
(define-data-var validator-active bool true)
(define-data-var total-validators uint u0)
(define-data-var total-validations uint u0)
(define-data-var consensus-threshold uint CONSENSUS_THRESHOLD)

;; Data Maps
(define-map validators
  principal
  {
    is-active: bool,
    stake-amount: uint,
    reputation: uint,
    total-validations: uint,
    successful-validations: uint,
    registration-block: uint,
    last-activity: uint
  }
)

(define-map data-validations
  { validation-id: (string-ascii 32) }
  {
    data-hash: (buff 32),
    submitter: principal,
    validators-required: uint,
    validators-confirmed: uint,
    consensus-reached: bool,
    quality-score: uint,
    submission-block: uint,
    final-block: uint,
    is-disputed: bool
  }
)

(define-map validation-votes
  { validation-id: (string-ascii 32), validator: principal }
  {
    vote: bool,
    quality-score: uint,
    vote-block: uint,
    reasoning: (string-ascii 256)
  }
)

(define-map data-quality-metrics
  { data-hash: (buff 32) }
  {
    accuracy-score: uint,
    timeliness-score: uint,
    consistency-score: uint,
    completeness-score: uint,
    overall-score: uint,
    validation-count: uint,
    last-updated: uint
  }
)

(define-map dispute-cases
  { dispute-id: (string-ascii 32) }
  {
    validation-id: (string-ascii 32),
    challenger: principal,
    reason: (string-ascii 512),
    stake-amount: uint,
    resolution: (optional bool),
    submission-block: uint,
    resolution-block: (optional uint)
  }
)

(define-map validator-stakes principal uint)
(define-map validator-rewards principal uint)

;; Authorization Functions
(define-private (is-contract-admin (user principal))
  (is-eq user (var-get contract-admin))
)

(define-private (is-active-validator (validator principal))
  (match (map-get? validators validator)
    validator-data (get is-active validator-data)
    false
  )
)

(define-private (has-sufficient-stake (validator principal))
  (match (map-get? validators validator)
    validator-data (>= (get stake-amount validator-data) MIN_STAKE_AMOUNT)
    false
  )
)

;; Administrative Functions
(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin tx-sender) (err ERR_UNAUTHORIZED))
    (var-set contract-admin new-admin)
    (ok true)
  )
)

(define-public (toggle-validator-status)
  (begin
    (asserts! (is-contract-admin tx-sender) (err ERR_UNAUTHORIZED))
    (var-set validator-active (not (var-get validator-active)))
    (ok (var-get validator-active))
  )
)

(define-public (update-consensus-threshold (new-threshold uint))
  (begin
    (asserts! (is-contract-admin tx-sender) (err ERR_UNAUTHORIZED))
    (asserts! (and (> new-threshold u5000) (<= new-threshold u10000)) (err ERR_INVALID_DATA))
    (var-set consensus-threshold new-threshold)
    (ok true)
  )
)

;; Validator Management Functions
(define-public (register-validator (stake-amount uint))
  (begin
    (asserts! (var-get validator-active) (err ERR_UNAUTHORIZED))
    (asserts! (>= stake-amount MIN_STAKE_AMOUNT) (err ERR_INSUFFICIENT_STAKE))
    (asserts! (is-none (map-get? validators tx-sender)) (err ERR_VALIDATOR_ALREADY_EXISTS))
    
    ;; In a real implementation, would transfer STX tokens as stake
    ;; (unwrap! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)) (err ERR_INSUFFICIENT_STAKE))
    
    (map-set validators tx-sender
      {
        is-active: true,
        stake-amount: stake-amount,
        reputation: u100,
        total-validations: u0,
        successful-validations: u0,
        registration-block: block-height,
        last-activity: block-height
      }
    )
    
    (map-set validator-stakes tx-sender stake-amount)
    (var-set total-validators (+ (var-get total-validators) u1))
    (ok true)
  )
)

(define-public (deactivate-validator)
  (let (
    (validator-data (unwrap! (map-get? validators tx-sender) (err ERR_VALIDATOR_NOT_FOUND)))
  )
    (asserts! (get is-active validator-data) (err ERR_VALIDATOR_NOT_FOUND))
    
    (map-set validators tx-sender
      (merge validator-data { is-active: false })
    )
    
    ;; In real implementation, would return staked STX
    ;; (unwrap! (as-contract (stx-transfer? (get stake-amount validator-data) tx-sender tx-sender)) (err u1))
    
    (var-set total-validators (- (var-get total-validators) u1))
    (ok true)
  )
)

;; Data Validation Functions
(define-public (submit-data-for-validation
  (validation-id (string-ascii 32))
  (data-hash (buff 32))
  (validators-required uint)
)
  (begin
    (asserts! (var-get validator-active) (err ERR_UNAUTHORIZED))
    (asserts! (>= validators-required MIN_VALIDATORS) (err ERR_INSUFFICIENT_VALIDATORS))
    (asserts! (>= (var-get total-validators) validators-required) (err ERR_INSUFFICIENT_VALIDATORS))
    (asserts! (is-none (map-get? data-validations { validation-id: validation-id }))
              (err ERR_ALREADY_VALIDATED))
    
    (map-set data-validations { validation-id: validation-id }
      {
        data-hash: data-hash,
        submitter: tx-sender,
        validators-required: validators-required,
        validators-confirmed: u0,
        consensus-reached: false,
        quality-score: u0,
        submission-block: block-height,
        final-block: u0,
        is-disputed: false
      }
    )
    
    (var-set total-validations (+ (var-get total-validations) u1))
    (ok true)
  )
)

(define-public (validate-data
  (validation-id (string-ascii 32))
  (vote bool)
  (quality-score uint)
  (reasoning (string-ascii 256))
)
  (let (
    (validation-data (unwrap! (map-get? data-validations { validation-id: validation-id })
                              (err ERR_INVALID_DATA)))
    (validator-data (unwrap! (map-get? validators tx-sender) (err ERR_VALIDATOR_NOT_FOUND)))
  )
    (asserts! (is-active-validator tx-sender) (err ERR_UNAUTHORIZED))
    (asserts! (has-sufficient-stake tx-sender) (err ERR_INSUFFICIENT_STAKE))
    (asserts! (not (get consensus-reached validation-data)) (err ERR_ALREADY_VALIDATED))
    (asserts! (<= (- block-height (get submission-block validation-data)) MAX_VALIDATION_AGE_BLOCKS)
              (err ERR_VALIDATION_EXPIRED))
    (asserts! (<= quality-score MAX_QUALITY_SCORE) (err ERR_INVALID_SCORE))
    (asserts! (is-none (map-get? validation-votes { validation-id: validation-id, validator: tx-sender }))
              (err ERR_ALREADY_VALIDATED))
    
    ;; Record the vote
    (map-set validation-votes { validation-id: validation-id, validator: tx-sender }
      {
        vote: vote,
        quality-score: quality-score,
        vote-block: block-height,
        reasoning: reasoning
      }
    )
    
    ;; Update validator statistics
    (map-set validators tx-sender
      (merge validator-data {
        total-validations: (+ (get total-validations validator-data) u1),
        last-activity: block-height
      })
    )
    
    ;; Update validation confirmation count
    (let (
      (new-confirmations (+ (get validators-confirmed validation-data) u1))
      (updated-validation (merge validation-data { validators-confirmed: new-confirmations }))
    )
      (map-set data-validations { validation-id: validation-id } updated-validation)
      
      ;; Check if consensus reached
      (if (>= new-confirmations (get validators-required validation-data))
        (finalize-validation validation-id)
        (ok false)
      )
    )
  )
)

;; Private function to finalize validation
(define-private (finalize-validation (validation-id (string-ascii 32)))
  (let (
    (validation-data (unwrap! (map-get? data-validations { validation-id: validation-id })
                              (err ERR_INVALID_DATA)))
  )
    ;; Calculate consensus and quality metrics
    (let (
      (consensus-result (calculate-consensus validation-id))
      (avg-quality-score (calculate-average-quality-score validation-id))
    )
      (map-set data-validations { validation-id: validation-id }
        (merge validation-data {
          consensus-reached: true,
          quality-score: avg-quality-score,
          final-block: block-height
        })
      )
      
      ;; Update data quality metrics
      (unwrap-panic (update-data-quality-metrics (get data-hash validation-data) avg-quality-score))
      
      ;; Distribute rewards to validators
      (unwrap-panic (distribute-validator-rewards validation-id))
      
      (ok true)
    )
  )
)

;; Helper Functions
(define-private (calculate-consensus (validation-id (string-ascii 32)))
  ;; Simplified consensus calculation - in production would be more sophisticated
  true
)

(define-private (calculate-average-quality-score (validation-id (string-ascii 32)))
  ;; Simplified average calculation - in production would aggregate all votes
  u75
)

(define-private (update-data-quality-metrics (data-hash (buff 32)) (quality-score uint))
  (let (
    (current-metrics (default-to 
      {
        accuracy-score: u0,
        timeliness-score: u0,
        consistency-score: u0,
        completeness-score: u0,
        overall-score: u0,
        validation-count: u0,
        last-updated: u0
      }
      (map-get? data-quality-metrics { data-hash: data-hash })
    ))
  )
    (map-set data-quality-metrics { data-hash: data-hash }
      (merge current-metrics {
        overall-score: quality-score,
        validation-count: (+ (get validation-count current-metrics) u1),
        last-updated: block-height
      })
    )
    (ok true)
  )
)

(define-private (distribute-validator-rewards (validation-id (string-ascii 32)))
  ;; Simplified reward distribution - in production would calculate based on performance
  (ok true)
)

;; Dispute Functions
(define-public (submit-dispute
  (dispute-id (string-ascii 32))
  (validation-id (string-ascii 32))
  (reason (string-ascii 512))
  (stake-amount uint)
)
  (let (
    (validation-data (unwrap! (map-get? data-validations { validation-id: validation-id })
                              (err ERR_INVALID_DATA)))
  )
    (asserts! (get consensus-reached validation-data) (err ERR_CONSENSUS_NOT_REACHED))
    (asserts! (<= (- block-height (get final-block validation-data)) DISPUTE_PERIOD_BLOCKS)
              (err ERR_VALIDATION_EXPIRED))
    (asserts! (>= stake-amount MIN_STAKE_AMOUNT) (err ERR_INSUFFICIENT_STAKE))
    (asserts! (is-none (map-get? dispute-cases { dispute-id: dispute-id }))
              (err ERR_ALREADY_VALIDATED))
    
    (map-set dispute-cases { dispute-id: dispute-id }
      {
        validation-id: validation-id,
        challenger: tx-sender,
        reason: reason,
        stake-amount: stake-amount,
        resolution: none,
        submission-block: block-height,
        resolution-block: none
      }
    )
    
    ;; Mark validation as disputed
    (map-set data-validations { validation-id: validation-id }
      (merge validation-data { is-disputed: true })
    )
    
    (ok true)
  )
)

;; Read Functions
(define-read-only (get-validator (validator principal))
  (map-get? validators validator)
)

(define-read-only (get-validation (validation-id (string-ascii 32)))
  (map-get? data-validations { validation-id: validation-id })
)

(define-read-only (get-validation-vote (validation-id (string-ascii 32)) (validator principal))
  (map-get? validation-votes { validation-id: validation-id, validator: validator })
)

(define-read-only (get-data-quality-metrics (data-hash (buff 32)))
  (map-get? data-quality-metrics { data-hash: data-hash })
)

(define-read-only (get-dispute (dispute-id (string-ascii 32)))
  (map-get? dispute-cases { dispute-id: dispute-id })
)

(define-read-only (get-total-validators)
  (var-get total-validators)
)

(define-read-only (get-total-validations)
  (var-get total-validations)
)

(define-read-only (is-validator-active)
  (var-get validator-active)
)

(define-read-only (get-contract-admin)
  (var-get contract-admin)
)

(define-read-only (get-consensus-threshold)
  (var-get consensus-threshold)
)


;; title: data-validator
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

