;; External API Data Integration - Oracle Contract
;; Manages external data feeds, validates sources, and provides price/data feeds

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED u100)
(define-constant ERR_INVALID_PRICE u101)
(define-constant ERR_SOURCE_NOT_FOUND u102)
(define-constant ERR_INSUFFICIENT_SOURCES u103)
(define-constant ERR_PRICE_TOO_OLD u104)
(define-constant ERR_INVALID_THRESHOLD u105)
(define-constant ERR_SOURCE_ALREADY_EXISTS u106)
(define-constant ERR_INVALID_HEARTBEAT u107)

(define-constant MIN_SOURCES u2)
(define-constant MAX_PRICE_AGE_BLOCKS u144) ;; ~24 hours at 10min blocks
(define-constant DEFAULT_THRESHOLD u500) ;; 5% deviation threshold (in basis points)

;; Data Variables
(define-data-var contract-admin principal CONTRACT_OWNER)
(define-data-var oracle-active bool true)
(define-data-var total-feeds uint u0)
(define-data-var global-threshold uint DEFAULT_THRESHOLD)

;; Data Maps
(define-map price-feeds
  { feed-id: (string-ascii 32) }
  {
    price: uint,
    decimals: uint,
    last-update: uint,
    sources-count: uint,
    is-active: bool
  }
)

(define-map data-sources
  { source-id: (string-ascii 32), feed-id: (string-ascii 32) }
  {
    provider: principal,
    last-price: uint,
    last-update: uint,
    reputation: uint,
    is-active: bool
  }
)

(define-map feed-config
  { feed-id: (string-ascii 32) }
  {
    heartbeat: uint,
    deviation-threshold: uint,
    min-sources: uint,
    admin: principal
  }
)

(define-map authorized-providers principal bool)
(define-map provider-stats
  principal
  {
    total-updates: uint,
    successful-updates: uint,
    reputation-score: uint,
    stake-amount: uint
  }
)

;; Authorization Functions
(define-private (is-contract-admin (user principal))
  (is-eq user (var-get contract-admin))
)

(define-private (is-feed-admin (feed-id (string-ascii 32)) (user principal))
  (match (map-get? feed-config { feed-id: feed-id })
    config-data (is-eq user (get admin config-data))
    false
  )
)

(define-private (is-authorized-provider (provider principal))
  (default-to false (map-get? authorized-providers provider))
)

;; Administrative Functions
(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin tx-sender) (err ERR_UNAUTHORIZED))
    (var-set contract-admin new-admin)
    (ok true)
  )
)

(define-public (toggle-oracle-status)
  (begin
    (asserts! (is-contract-admin tx-sender) (err ERR_UNAUTHORIZED))
    (var-set oracle-active (not (var-get oracle-active)))
    (ok (var-get oracle-active))
  )
)

(define-public (add-authorized-provider (provider principal))
  (begin
    (asserts! (is-contract-admin tx-sender) (err ERR_UNAUTHORIZED))
    (map-set authorized-providers provider true)
    (map-set provider-stats provider
      {
        total-updates: u0,
        successful-updates: u0,
        reputation-score: u100,
        stake-amount: u0
      }
    )
    (ok true)
  )
)

(define-public (remove-authorized-provider (provider principal))
  (begin
    (asserts! (is-contract-admin tx-sender) (err ERR_UNAUTHORIZED))
    (map-delete authorized-providers provider)
    (ok true)
  )
)

;; Feed Management Functions
(define-public (create-price-feed 
  (feed-id (string-ascii 32))
  (decimals uint)
  (heartbeat uint)
  (deviation-threshold uint)
  (min-sources uint)
)
  (begin
    (asserts! (is-contract-admin tx-sender) (err ERR_UNAUTHORIZED))
    (asserts! (is-none (map-get? price-feeds { feed-id: feed-id }))
      (err ERR_SOURCE_ALREADY_EXISTS))
    (asserts! (> heartbeat u0) (err ERR_INVALID_HEARTBEAT))
    (asserts! (>= min-sources MIN_SOURCES) (err ERR_INSUFFICIENT_SOURCES))
    (asserts! (<= deviation-threshold u1000) (err ERR_INVALID_THRESHOLD))
    
    (map-set price-feeds { feed-id: feed-id }
      {
        price: u0,
        decimals: decimals,
        last-update: u0,
        sources-count: u0,
        is-active: true
      }
    )
    
    (map-set feed-config { feed-id: feed-id }
      {
        heartbeat: heartbeat,
        deviation-threshold: deviation-threshold,
        min-sources: min-sources,
        admin: tx-sender
      }
    )
    
    (var-set total-feeds (+ (var-get total-feeds) u1))
    (ok true)
  )
)

(define-public (add-data-source
  (source-id (string-ascii 32))
  (feed-id (string-ascii 32))
  (provider principal)
)
  (let (
    (feed-data (unwrap! (map-get? price-feeds { feed-id: feed-id }) (err ERR_SOURCE_NOT_FOUND)))
  )
    (asserts! (or (is-contract-admin tx-sender) 
                  (is-feed-admin feed-id tx-sender)) (err ERR_UNAUTHORIZED))
    (asserts! (is-authorized-provider provider) (err ERR_UNAUTHORIZED))
    (asserts! (get is-active feed-data) (err ERR_SOURCE_NOT_FOUND))
    
    (map-set data-sources { source-id: source-id, feed-id: feed-id }
      {
        provider: provider,
        last-price: u0,
        last-update: u0,
        reputation: u100,
        is-active: true
      }
    )
    
    (map-set price-feeds { feed-id: feed-id }
      (merge feed-data { sources-count: (+ (get sources-count feed-data) u1) })
    )
    (ok true)
  )
)

;; Price Update Functions
(define-public (submit-price-data
  (source-id (string-ascii 32))
  (feed-id (string-ascii 32))
  (price uint)
  (timestamp uint)
)
  (let (
    (source-data (unwrap! (map-get? data-sources { source-id: source-id, feed-id: feed-id })
                          (err ERR_SOURCE_NOT_FOUND)))
    (feed-data (unwrap! (map-get? price-feeds { feed-id: feed-id })
                        (err ERR_SOURCE_NOT_FOUND)))
    (provider-data (unwrap! (map-get? provider-stats tx-sender)
                            (err ERR_UNAUTHORIZED)))
  )
    (asserts! (var-get oracle-active) (err ERR_UNAUTHORIZED))
    (asserts! (is-eq (get provider source-data) tx-sender) (err ERR_UNAUTHORIZED))
    (asserts! (get is-active source-data) (err ERR_UNAUTHORIZED))
    (asserts! (get is-active feed-data) (err ERR_SOURCE_NOT_FOUND))
    (asserts! (> price u0) (err ERR_INVALID_PRICE))
    (asserts! (>= timestamp (get last-update source-data)) (err ERR_PRICE_TOO_OLD))
    
    ;; Update source data
    (map-set data-sources { source-id: source-id, feed-id: feed-id }
      (merge source-data {
        last-price: price,
        last-update: block-height
      })
    )
    
    ;; Update provider statistics
    (map-set provider-stats tx-sender
      (merge provider-data {
        total-updates: (+ (get total-updates provider-data) u1),
        successful-updates: (+ (get successful-updates provider-data) u1)
      })
    )
    
    (ok true)
  )
)

;; Price Aggregation Functions
(define-private (calculate-weighted-price (feed-id (string-ascii 32)))
  ;; Simplified aggregation - in production, would implement more sophisticated algorithms
  (match (map-get? price-feeds { feed-id: feed-id })
    feed-data (ok (get price feed-data))
    (err ERR_SOURCE_NOT_FOUND)
  )
)

;; Read Functions
(define-read-only (get-price-feed (feed-id (string-ascii 32)))
  (match (map-get? price-feeds { feed-id: feed-id })
    feed-data 
      (if (and (get is-active feed-data)
               (<= (- block-height (get last-update feed-data)) MAX_PRICE_AGE_BLOCKS))
        (ok feed-data)
        (err ERR_PRICE_TOO_OLD)
      )
    (err ERR_SOURCE_NOT_FOUND)
  )
)

(define-read-only (get-latest-price (feed-id (string-ascii 32)))
  (match (get-price-feed feed-id)
    feed-data (ok (get price feed-data))
    error (err error)
  )
)

(define-read-only (get-data-source (source-id (string-ascii 32)) (feed-id (string-ascii 32)))
  (map-get? data-sources { source-id: source-id, feed-id: feed-id })
)

(define-read-only (get-feed-config (feed-id (string-ascii 32)))
  (map-get? feed-config { feed-id: feed-id })
)

(define-read-only (get-provider-stats (provider principal))
  (map-get? provider-stats provider)
)

(define-read-only (is-oracle-active)
  (var-get oracle-active)
)

(define-read-only (get-total-feeds)
  (var-get total-feeds)
)

(define-read-only (get-contract-admin)
  (var-get contract-admin)
)

;; Utility Functions
(define-read-only (calculate-price-deviation (price1 uint) (price2 uint))
  (if (> price1 price2)
    (/ (* (- price1 price2) u10000) price2)
    (/ (* (- price2 price1) u10000) price1)
  )
)

(define-read-only (is-price-within-threshold 
  (new-price uint) 
  (reference-price uint) 
  (threshold uint)
)
  (<= (calculate-price-deviation new-price reference-price) threshold)
)


;; title: api-oracle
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

