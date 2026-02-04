;; ------------------------------------------------------------
;; Carbon Tree NFT Marketplace (TreeDAO)
;; Single-contract marketplace for verified planted tree NFTs.
;; - No cross-contract calls
;; - No trait usage
;; - Clean, simple, and self-contained
;; ------------------------------------------------------------

(define-constant CONTRACT-NAME u1)               ;; placeholder constant for demonstration
(define-constant VERSION-MAJOR u1)
(define-constant VERSION-MINOR u0)
(define-constant VERSION-PATCH u0)

;; ------------------------------------------------------------
;; Errors
;; ------------------------------------------------------------
(define-constant ERR-UNAUTHORIZED u100)
(define-constant ERR-NOT-OWNER u101)
(define-constant ERR-TOKEN-NOT-FOUND u102)
(define-constant ERR-TOKEN-ALREADY-EXISTS u103)
(define-constant ERR-ALREADY-LISTED u104)
(define-constant ERR-NOT-LISTED u105)
(define-constant ERR-INVALID-PRICE u106)
(define-constant ERR-SELF-PURCHASE u107)
(define-constant ERR-STX-TRANSFER u108)
(define-constant ERR-NOT-VERIFIED u109)
(define-constant ERR-NOT-VERIFIER u110)
(define-constant ERR-TRANSFER-TO-SELF u111)
(define-constant ERR-EMPTY-FIELD u112)

;; ------------------------------------------------------------
;; Data Vars
;; ------------------------------------------------------------
(define-data-var token-id-counter uint u0)
(define-data-var admin (optional principal) none)

;; ------------------------------------------------------------
;; Data Maps
;; ------------------------------------------------------------
;; token storage
(define-map tokens
  { id: uint }
  {
    owner: principal,
    species: (string-utf8 64),
    location: (string-utf8 128),
    planted-at: uint,
    verified: bool
  }
)

;; listings for marketplace
(define-map listings
  { id: uint }
  {
    seller: principal,
    price: uint
  }
)

;; verifiers allowlist
(define-map verifiers
  { who: principal }
  { allowed: bool }
)

;; simple balance counter (number of NFTs owned)
(define-map balances
  { owner: principal }
  { count: uint }
)

;; ------------------------------------------------------------
;; Utility helpers
;; ------------------------------------------------------------
(define-read-only (contract-admin)
  (var-get admin)
)

(define-read-only (is-admin (who principal))
  (match (var-get admin)
    a (is-eq a who)
    false
  )
)

(define-read-only (is-verifier (who principal))
  (match (map-get? verifiers { who: who })
    verifier-data (get allowed verifier-data)
    false
  )
)

(define-read-only (nft-exists (token-id uint))
  (is-some (map-get? tokens { id: token-id }))
)

(define-private (inc-balance (who principal))
  (let
    (
      (current (get count (default-to {count: u0} (map-get? balances { owner: who }))))
      (new (+ current u1))
    )
    (begin
      (map-set balances { owner: who } { count: new })
      new
    )
  )
)

(define-private (dec-balance (who principal))
  (let
    (
      (current (get count (default-to {count: u0} (map-get? balances { owner: who }))))
      (new (if (> current u0) (- current u1) u0))
    )
    (begin
      (map-set balances { owner: who } { count: new })
      new
    )
  )
)


;; fetch token or error
(define-private (fetch-token (token-id uint))
  (match (map-get? tokens { id: token-id })
    token (ok token)
    (err ERR-TOKEN-NOT-FOUND)
  )
)

;; ------------------------------------------------------------
;; Admin functions (TreeDAO administers verifiers)
;; ------------------------------------------------------------
(define-public (init-admin)
  (match (var-get admin)
    current (err ERR-UNAUTHORIZED)                   ;; already initialized
    (begin
      (var-set admin (some tx-sender))
      (print { event: "init-admin", admin: tx-sender })
      (ok tx-sender)
    )
  )
)

(define-public (set-verifier (who principal) (allowed bool))
  (begin
    (asserts! (is-admin tx-sender) (err ERR-UNAUTHORIZED))
    (if allowed
      (begin (map-set verifiers { who: who } { allowed: true }) (ok true))
      (begin (map-delete verifiers { who: who }) (ok false))
    )
  )
)

;; ------------------------------------------------------------
;; NFT core: mint, transfer, verify
;; ------------------------------------------------------------
(define-public (mint
  (to principal)
  (species (string-utf8 64))
  (location (string-utf8 128))
  (planted-at uint)
)
  (begin
(asserts! (or (is-admin tx-sender) (is-verifier tx-sender)) (err ERR-NOT-VERIFIER))
    (asserts! (> (len species) u0) (err ERR-EMPTY-FIELD))
    (asserts! (> (len location) u0) (err ERR-EMPTY-FIELD))
    (var-set token-id-counter (+ (var-get token-id-counter) u1))
    (let ((new-id (var-get token-id-counter)))
      (begin
        (map-set tokens { id: new-id }
          {
            owner: to,
            species: species,
            location: location,
            planted-at: planted-at,
            verified: false
          }
        )
        (inc-balance to)
        (print { event: "mint", id: new-id, to: to })
        (ok new-id)
      )
    )
  )
)

(define-public (transfer (token-id uint) (to principal))
  (let
    (
      (token (unwrap! (fetch-token token-id) (err ERR-TOKEN-NOT-FOUND)))
      (from (get owner token))
    )
    (begin
      (asserts! (is-eq from tx-sender) (err ERR-NOT-OWNER))
      (asserts! (not (is-eq from to)) (err ERR-TRANSFER-TO-SELF))
      ;; update owner
      (map-set tokens { id: token-id }
        {
          owner: to,
          species: (get species token),
          location: (get location token),
          planted-at: (get planted-at token),
          verified: (get verified token)
        }
      )
      ;; balances
      (dec-balance from)
      (inc-balance to)
      ;; cancel listing if any
      (match (map-get? listings { id: token-id })
        listing
          (begin
            (if (is-eq (get seller listing) from)
              (map-delete listings { id: token-id })
              false
            )
            (print { event: "transfer-unlist", id: token-id, from: from, to: to })
          )
        (print { event: "transfer", id: token-id, from: from, to: to })
      )
      (ok true)
    )
  )
)

(define-public (verify-tree (token-id uint))
  (let
    (
      (token (unwrap! (fetch-token token-id) (err ERR-TOKEN-NOT-FOUND)))
    )
    (begin
(asserts! (or (is-admin tx-sender) (is-verifier tx-sender)) (err ERR-NOT-VERIFIER))
      (map-set tokens { id: token-id }
        {
          owner: (get owner token),
          species: (get species token),
          location: (get location token),
          planted-at: (get planted-at token),
          verified: true
        }
      )
      (print { event: "verify", id: token-id, by: tx-sender })
      (ok true)
    )
  )
)

;; ------------------------------------------------------------
;; Marketplace: list, unlist, buy
;; ------------------------------------------------------------
(define-public (list-token (token-id uint) (price uint))
  (let
    (
      (token (unwrap! (fetch-token token-id) (err ERR-TOKEN-NOT-FOUND)))
    )
    (begin
      (asserts! (is-eq (get owner token) tx-sender) (err ERR-NOT-OWNER))
      (asserts! (> price u0) (err ERR-INVALID-PRICE))
      (asserts! (is-none (map-get? listings { id: token-id })) (err ERR-ALREADY-LISTED))
      (map-set listings { id: token-id } { seller: tx-sender, price: price })
      (print { event: "list", id: token-id, seller: tx-sender, price: price })
      (ok true)
    )
  )
)

(define-public (unlist-token (token-id uint))
  (let
    (
      (maybe (map-get? listings { id: token-id }))
    )
    (match maybe
      listing
        (begin
          (asserts! (is-eq (get seller listing) tx-sender) (err ERR-UNAUTHORIZED))
          (map-delete listings { id: token-id })
          (print { event: "unlist", id: token-id, by: tx-sender })
          (ok true)
        )
      (err ERR-NOT-LISTED)
    )
  )
)

(define-public (buy-token (token-id uint))
  (let
    (
      (maybe (map-get? listings { id: token-id }))
      (token (unwrap! (fetch-token token-id) (err ERR-TOKEN-NOT-FOUND)))
    )
    (match maybe
      listing
        (let
          (
            (seller (get seller listing))
            (price (get price listing))
          )
          (begin
            (asserts! (is-eq (get owner token) seller) (err ERR-UNAUTHORIZED))
            (asserts! (not (is-eq tx-sender seller)) (err ERR-SELF-PURCHASE))
            (unwrap! (stx-transfer? price tx-sender seller) (err ERR-STX-TRANSFER))
            ;; transfer ownership
            (map-set tokens { id: token-id }
              {
                owner: tx-sender,
                species: (get species token),
                location: (get location token),
                planted-at: (get planted-at token),
                verified: (get verified token)
              }
            )
            (dec-balance seller)
            (inc-balance tx-sender)
            (map-delete listings { id: token-id })
            (print { event: "purchase", id: token-id, seller: seller, buyer: tx-sender, price: price })
            (ok true)
          )
        )
      (err ERR-NOT-LISTED)
    )
  )
)

;; ------------------------------------------------------------
;; Read-only views
;; ------------------------------------------------------------
(define-read-only (get-token (token-id uint))
  (map-get? tokens { id: token-id })
)

(define-read-only (owner-of (token-id uint))
  (match (map-get? tokens { id: token-id })
    token (some (get owner token))
    none
  )
)

(define-read-only (get-balance (who principal))
  (some (get count (default-to {count: u0} (map-get? balances { owner: who }))))
)

(define-read-only (get-listing (token-id uint))
  (map-get? listings { id: token-id })
)

(define-read-only (is-verified (token-id uint))
  (match (map-get? tokens { id: token-id })
    token (get verified token)
    false
  )
)

(define-read-only (get-next-token-id)
  (+ (var-get token-id-counter) u1)
)

(define-read-only (version)
  { major: VERSION-MAJOR, minor: VERSION-MINOR, patch: VERSION-PATCH }
)

;; ------------------------------------------------------------
;; Utility: update metadata (owner-only)
;; ------------------------------------------------------------
(define-public (update-metadata
  (token-id uint)
  (species (string-utf8 64))
  (location (string-utf8 128))
  (planted-at uint)
)
  (let
    (
      (token (unwrap! (fetch-token token-id) (err ERR-TOKEN-NOT-FOUND)))
      (owner (get owner token))
    )
    (begin
      (asserts! (is-eq owner tx-sender) (err ERR-NOT-OWNER))
      (asserts! (> (len species) u0) (err ERR-EMPTY-FIELD))
      (asserts! (> (len location) u0) (err ERR-EMPTY-FIELD))
      (map-set tokens { id: token-id }
        {
          owner: owner,
          species: species,
          location: location,
          planted-at: planted-at,
          verified: (get verified token)
        }
      )
      (print { event: "update-metadata", id: token-id, by: tx-sender })
      (ok true)
    )
  )
)

;; ------------------------------------------------------------
;; Notes:
;; - This contract intentionally avoids traits and cross-contract calls.
;; - All marketplace and NFT logic lives here for simplicity.
;; - Extend as needed with royalties, escrow rules, or DAO voting mechanics.
;; ------------------------------------------------------------
