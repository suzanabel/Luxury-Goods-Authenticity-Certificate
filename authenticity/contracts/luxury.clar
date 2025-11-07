;; Luxury Goods Authenticity Certificate Smart Contract
;; A robust system for managing luxury goods authentication and ownership

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-manufacturer (err u104))
(define-constant err-already-transferred (err u105))
(define-constant err-not-verified (err u106))
(define-constant err-invalid-price (err u107))
(define-constant err-invalid-score (err u108))
(define-constant err-invalid-input (err u109))

;; Data Variables
(define-data-var certificate-nonce uint u0)

;; Data Maps
(define-map manufacturers principal bool)

(define-map certificates
  uint
  {
    item-id: (string-ascii 64),
    brand: (string-ascii 50),
    model: (string-ascii 100),
    serial-number: (string-ascii 100),
    manufacture-date: uint,
    manufacturer: principal,
    current-owner: principal,
    verified: bool,
    created-at: uint,
    price: uint,
    metadata-uri: (optional (string-ascii 256))
  }
)

(define-map ownership-history
  uint
  (list 50 {owner: principal, timestamp: uint, price: uint})
)

(define-map owner-certificates principal (list 100 uint))

(define-map certificate-authenticity
  uint
  {
    verified-by: principal,
    verification-date: uint,
    authenticity-score: uint,
    notes: (string-ascii 256)
  }
)

;; Private Functions
(define-private (is-manufacturer (account principal))
  (default-to false (map-get? manufacturers account))
)

(define-private (add-to-owner-list (owner principal) (cert-id uint))
  (let ((current-list (default-to (list) (map-get? owner-certificates owner))))
    (map-set owner-certificates owner (unwrap-panic (as-max-len? (append current-list cert-id) u100)))
  )
)

(define-private (validate-metadata-uri (uri (optional (string-ascii 256))))
  (match uri
    valid-uri (> (len valid-uri) u0)
    true
  )
)

;; Read-Only Functions
(define-read-only (get-certificate (cert-id uint))
  (ok (map-get? certificates cert-id))
)

(define-read-only (get-ownership-history (cert-id uint))
  (ok (map-get? ownership-history cert-id))
)

(define-read-only (get-authenticity-info (cert-id uint))
  (ok (map-get? certificate-authenticity cert-id))
)

(define-read-only (is-verified-manufacturer (account principal))
  (ok (is-manufacturer account))
)

(define-read-only (get-owner-certificates (owner principal))
  (ok (map-get? owner-certificates owner))
)

(define-read-only (get-certificate-count)
  (ok (var-get certificate-nonce))
)

;; Public Functions

;; Add verified manufacturer (owner only)
(define-public (add-manufacturer (manufacturer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq manufacturer tx-sender)) err-invalid-input)
    (asserts! (not (is-eq manufacturer contract-owner)) err-invalid-input)
    (ok (map-set manufacturers manufacturer true))
  )
)

;; Remove manufacturer (owner only)
(define-public (remove-manufacturer (manufacturer principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-eq manufacturer tx-sender)) err-invalid-input)
    (asserts! (not (is-eq manufacturer contract-owner)) err-invalid-input)
    (ok (map-delete manufacturers manufacturer))
  )
)

;; Create certificate (manufacturer only)
(define-public (create-certificate 
  (item-id (string-ascii 64))
  (brand (string-ascii 50))
  (model (string-ascii 100))
  (serial-number (string-ascii 100))
  (manufacture-date uint)
  (price uint)
  (metadata-uri (optional (string-ascii 256)))
)
  (let
    (
      (cert-id (+ (var-get certificate-nonce) u1))
      (current-height block-height)
      (validated-metadata metadata-uri)
    )
    (asserts! (is-manufacturer tx-sender) err-invalid-manufacturer)
    (asserts! (> price u0) err-invalid-price)
    (asserts! (> (len item-id) u0) err-invalid-input)
    (asserts! (> (len brand) u0) err-invalid-input)
    (asserts! (> (len model) u0) err-invalid-input)
    (asserts! (> (len serial-number) u0) err-invalid-input)
    (asserts! (<= manufacture-date current-height) err-invalid-input)
    (asserts! (validate-metadata-uri metadata-uri) err-invalid-input)
    
    (map-set certificates cert-id {
      item-id: item-id,
      brand: brand,
      model: model,
      serial-number: serial-number,
      manufacture-date: manufacture-date,
      manufacturer: tx-sender,
      current-owner: tx-sender,
      verified: true,
      created-at: current-height,
      price: price,
      metadata-uri: validated-metadata
    })
    (map-set ownership-history cert-id (list {owner: tx-sender, timestamp: current-height, price: price}))
    (add-to-owner-list tx-sender cert-id)
    (var-set certificate-nonce cert-id)
    (ok cert-id)
  )
)

;; Transfer certificate
(define-public (transfer-certificate (cert-id uint) (new-owner principal) (sale-price uint))
  (let
    (
      (cert (unwrap! (map-get? certificates cert-id) err-not-found))
      (history (default-to (list) (map-get? ownership-history cert-id)))
      (current-height block-height)
    )
    (asserts! (> cert-id u0) err-invalid-input)
    (asserts! (<= cert-id (var-get certificate-nonce)) err-not-found)
    (asserts! (is-eq (get current-owner cert) tx-sender) err-unauthorized)
    (asserts! (get verified cert) err-not-verified)
    (asserts! (> sale-price u0) err-invalid-price)
    (asserts! (not (is-eq new-owner tx-sender)) err-invalid-input)
    (asserts! (not (is-eq new-owner contract-owner)) err-invalid-input)
    
    (map-set certificates cert-id (merge cert {
      current-owner: new-owner,
      price: sale-price
    }))
    
    (map-set ownership-history cert-id 
      (unwrap-panic (as-max-len? 
        (append history {owner: new-owner, timestamp: current-height, price: sale-price}) 
        u50
      ))
    )
    
    (add-to-owner-list new-owner cert-id)
    (ok true)
  )
)

;; Verify authenticity (contract owner or manufacturer)
(define-public (verify-authenticity 
  (cert-id uint)
  (authenticity-score uint)
  (notes (string-ascii 256))
)
  (let
    (
      (cert (unwrap! (map-get? certificates cert-id) err-not-found))
      (current-height block-height)
      (is-verified (>= authenticity-score u70))
      (validated-cert-id cert-id)
      (validated-notes notes)
    )
    (asserts! (> validated-cert-id u0) err-invalid-input)
    (asserts! (<= validated-cert-id (var-get certificate-nonce)) err-not-found)
    (asserts! 
      (or (is-eq tx-sender contract-owner) (is-manufacturer tx-sender))
      err-unauthorized
    )
    (asserts! (<= authenticity-score u100) err-invalid-score)
    (asserts! (> (len validated-notes) u0) err-invalid-input)
    
    (map-set certificate-authenticity validated-cert-id {
      verified-by: tx-sender,
      verification-date: current-height,
      authenticity-score: authenticity-score,
      notes: validated-notes
    })
    
    (map-set certificates validated-cert-id (merge cert {verified: is-verified}))
    (ok true)
  )
)

;; Update certificate metadata
(define-public (update-metadata (cert-id uint) (new-metadata-uri (string-ascii 256)))
  (let
    (
      (cert (unwrap! (map-get? certificates cert-id) err-not-found))
    )
    (asserts! (> cert-id u0) err-invalid-input)
    (asserts! (<= cert-id (var-get certificate-nonce)) err-not-found)
    (asserts! (is-eq (get current-owner cert) tx-sender) err-unauthorized)
    (asserts! (> (len new-metadata-uri) u0) err-invalid-input)
    (map-set certificates cert-id (merge cert {metadata-uri: (some new-metadata-uri)}))
    (ok true)
  )
)

;; Report counterfeit (any user)
(define-public (report-counterfeit (cert-id uint) (report-notes (string-ascii 256)))
  (let
    (
      (cert (unwrap! (map-get? certificates cert-id) err-not-found))
      (current-height block-height)
      (validated-cert-id cert-id)
      (validated-notes report-notes)
    )
    (asserts! (> validated-cert-id u0) err-invalid-input)
    (asserts! (<= validated-cert-id (var-get certificate-nonce)) err-not-found)
    (asserts! (> (len validated-notes) u0) err-invalid-input)
    
    (map-set certificate-authenticity validated-cert-id {
      verified-by: tx-sender,
      verification-date: current-height,
      authenticity-score: u0,
      notes: validated-notes
    })
    (map-set certificates validated-cert-id (merge cert {verified: false}))
    (ok true)
  )
)

;; Get certificate details with full info
(define-read-only (get-full-certificate-info (cert-id uint))
  (ok {
    certificate: (map-get? certificates cert-id),
    authenticity: (map-get? certificate-authenticity cert-id),
    history: (map-get? ownership-history cert-id)
  })
)