;; Content Registry Smart Contract
;; Manages meditation content, teacher profiles, ratings, and usage tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-rating (err u104))
(define-constant err-invalid-duration (err u105))
(define-constant err-invalid-price (err u106))
(define-constant err-teacher-not-found (err u107))
(define-constant err-content-not-active (err u108))

;; Data Variables
(define-data-var content-id-nonce uint u0)
(define-data-var teacher-id-nonce uint u0)
(define-data-var platform-fee-percentage uint u5) ;; 5% platform fee

;; Data Maps
(define-map teachers
  { teacher-id: uint }
  {
    wallet: principal,
    name: (string-ascii 100),
    bio: (string-utf8 500),
    credentials: (string-utf8 300),
    specialization: (string-ascii 50),
    total-content: uint,
    average-rating: uint,
    is-verified: bool,
    joined-at: uint
  }
)

(define-map teacher-by-wallet
  { wallet: principal }
  { teacher-id: uint }
)

(define-map content
  { content-id: uint }
  {
    teacher-id: uint,
    title: (string-utf8 200),
    description: (string-utf8 1000),
    category: (string-ascii 50),
    difficulty-level: (string-ascii 20),
    duration-minutes: uint,
    price-ustx: uint,
    total-ratings: uint,
    rating-sum: uint,
    average-rating: uint,
    total-views: uint,
    total-completions: uint,
    is-active: bool,
    created-at: uint,
    updated-at: uint
  }
)

(define-map content-ratings
  { content-id: uint, rater: principal }
  {
    rating: uint,
    review: (string-utf8 500),
    rated-at: uint
  }
)

(define-map content-access
  { content-id: uint, student: principal }
  {
    purchased-at: uint,
    last-accessed: uint,
    completion-percentage: uint,
    is-completed: bool
  }
)

(define-map teacher-earnings
  { teacher-id: uint }
  {
    total-earned: uint,
    total-withdrawn: uint,
    pending-balance: uint
  }
)

;; Read-Only Functions

(define-read-only (get-teacher (teacher-id uint))
  (map-get? teachers { teacher-id: teacher-id })
)

(define-read-only (get-teacher-by-wallet (wallet principal))
  (match (map-get? teacher-by-wallet { wallet: wallet })
    teacher-info (map-get? teachers { teacher-id: (get teacher-id teacher-info) })
    none
  )
)

(define-read-only (get-content (content-id uint))
  (map-get? content { content-id: content-id })
)

(define-read-only (get-content-rating (content-id uint) (rater principal))
  (map-get? content-ratings { content-id: content-id, rater: rater })
)

(define-read-only (get-content-access (content-id uint) (student principal))
  (map-get? content-access { content-id: content-id, student: student })
)

(define-read-only (get-teacher-earnings (teacher-id uint))
  (map-get? teacher-earnings { teacher-id: teacher-id })
)

(define-read-only (get-platform-fee-percentage)
  (ok (var-get platform-fee-percentage))
)

(define-read-only (calculate-platform-fee (amount uint))
  (ok (/ (* amount (var-get platform-fee-percentage)) u100))
)

(define-read-only (has-access (content-id uint) (student principal))
  (is-some (map-get? content-access { content-id: content-id, student: student }))
)

(define-read-only (get-teacher-id-by-wallet (wallet principal))
  (map-get? teacher-by-wallet { wallet: wallet })
)

;; Public Functions

;; Register a new teacher
(define-public (register-teacher (name (string-ascii 100)) (bio (string-utf8 500)) 
                                 (credentials (string-utf8 300)) (specialization (string-ascii 50)))
  (let
    (
      (new-teacher-id (+ (var-get teacher-id-nonce) u1))
    )
    (asserts! (is-none (map-get? teacher-by-wallet { wallet: tx-sender })) err-already-exists)
    
    (map-set teachers
      { teacher-id: new-teacher-id }
      {
        wallet: tx-sender,
        name: name,
        bio: bio,
        credentials: credentials,
        specialization: specialization,
        total-content: u0,
        average-rating: u0,
        is-verified: false,
        joined-at: stacks-block-height
      }
    )
    
    (map-set teacher-by-wallet
      { wallet: tx-sender }
      { teacher-id: new-teacher-id }
    )
    
    (map-set teacher-earnings
      { teacher-id: new-teacher-id }
      {
        total-earned: u0,
        total-withdrawn: u0,
        pending-balance: u0
      }
    )
    
    (var-set teacher-id-nonce new-teacher-id)
    (ok new-teacher-id)
  )
)

;; Update teacher profile
(define-public (update-teacher-profile (bio (string-utf8 500)) (credentials (string-utf8 300)) 
                                       (specialization (string-ascii 50)))
  (let
    (
      (teacher-info (unwrap! (map-get? teacher-by-wallet { wallet: tx-sender }) err-teacher-not-found))
      (teacher-id (get teacher-id teacher-info))
      (teacher-data (unwrap! (map-get? teachers { teacher-id: teacher-id }) err-not-found))
    )
    (map-set teachers
      { teacher-id: teacher-id }
      (merge teacher-data {
        bio: bio,
        credentials: credentials,
        specialization: specialization
      })
    )
    (ok true)
  )
)

;; Verify teacher (only contract owner)
(define-public (verify-teacher (teacher-id uint))
  (let
    (
      (teacher-data (unwrap! (map-get? teachers { teacher-id: teacher-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set teachers
      { teacher-id: teacher-id }
      (merge teacher-data { is-verified: true })
    )
    (ok true)
  )
)

;; Register new meditation content
(define-public (register-content (title (string-utf8 200)) (description (string-utf8 1000))
                                 (category (string-ascii 50)) (difficulty-level (string-ascii 20))
                                 (duration-minutes uint) (price-ustx uint))
  (let
    (
      (teacher-info (unwrap! (map-get? teacher-by-wallet { wallet: tx-sender }) err-teacher-not-found))
      (teacher-id (get teacher-id teacher-info))
      (teacher-data (unwrap! (map-get? teachers { teacher-id: teacher-id }) err-not-found))
      (new-content-id (+ (var-get content-id-nonce) u1))
    )
    (asserts! (> duration-minutes u0) err-invalid-duration)
    (asserts! (>= price-ustx u0) err-invalid-price)
    
    (map-set content
      { content-id: new-content-id }
      {
        teacher-id: teacher-id,
        title: title,
        description: description,
        category: category,
        difficulty-level: difficulty-level,
        duration-minutes: duration-minutes,
        price-ustx: price-ustx,
        total-ratings: u0,
        rating-sum: u0,
        average-rating: u0,
        total-views: u0,
        total-completions: u0,
        is-active: true,
        created-at: stacks-block-height,
        updated-at: stacks-block-height
      }
    )
    
    (map-set teachers
      { teacher-id: teacher-id }
      (merge teacher-data {
        total-content: (+ (get total-content teacher-data) u1)
      })
    )
    
    (var-set content-id-nonce new-content-id)
    (ok new-content-id)
  )
)

;; Update content
(define-public (update-content (content-id uint) (title (string-utf8 200)) 
                              (description (string-utf8 1000)) (price-ustx uint))
  (let
    (
      (content-data (unwrap! (map-get? content { content-id: content-id }) err-not-found))
      (teacher-info (unwrap! (map-get? teacher-by-wallet { wallet: tx-sender }) err-unauthorized))
      (teacher-id (get teacher-id teacher-info))
    )
    (asserts! (is-eq (get teacher-id content-data) teacher-id) err-unauthorized)
    (asserts! (>= price-ustx u0) err-invalid-price)
    
    (map-set content
      { content-id: content-id }
      (merge content-data {
        title: title,
        description: description,
        price-ustx: price-ustx,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Toggle content active status
(define-public (toggle-content-status (content-id uint))
  (let
    (
      (content-data (unwrap! (map-get? content { content-id: content-id }) err-not-found))
      (teacher-info (unwrap! (map-get? teacher-by-wallet { wallet: tx-sender }) err-unauthorized))
      (teacher-id (get teacher-id teacher-info))
    )
    (asserts! (is-eq (get teacher-id content-data) teacher-id) err-unauthorized)
    
    (map-set content
      { content-id: content-id }
      (merge content-data {
        is-active: (not (get is-active content-data)),
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Purchase content access
(define-public (purchase-content (content-id uint))
  (let
    (
      (content-data (unwrap! (map-get? content { content-id: content-id }) err-not-found))
      (teacher-data (unwrap! (map-get? teachers { teacher-id: (get teacher-id content-data) }) err-teacher-not-found))
      (price (get price-ustx content-data))
      (platform-fee (unwrap! (calculate-platform-fee price) err-invalid-price))
      (teacher-payment (- price platform-fee))
      (earnings-data (unwrap! (map-get? teacher-earnings { teacher-id: (get teacher-id content-data) }) err-not-found))
    )
    (asserts! (get is-active content-data) err-content-not-active)
    (asserts! (is-none (map-get? content-access { content-id: content-id, student: tx-sender })) err-already-exists)
    
    (if (> price u0)
      (begin
        (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
        
        (map-set teacher-earnings
          { teacher-id: (get teacher-id content-data) }
          {
            total-earned: (+ (get total-earned earnings-data) teacher-payment),
            total-withdrawn: (get total-withdrawn earnings-data),
            pending-balance: (+ (get pending-balance earnings-data) teacher-payment)
          }
        )
      )
      true
    )
    
    (map-set content-access
      { content-id: content-id, student: tx-sender }
      {
        purchased-at: stacks-block-height,
        last-accessed: stacks-block-height,
        completion-percentage: u0,
        is-completed: false
      }
    )
    
    (map-set content
      { content-id: content-id }
      (merge content-data {
        total-views: (+ (get total-views content-data) u1)
      })
    )
    
    (ok true)
  )
)

;; Rate content
(define-public (rate-content (content-id uint) (rating uint) (review (string-utf8 500)))
  (let
    (
      (content-data (unwrap! (map-get? content { content-id: content-id }) err-not-found))
      (access-data (unwrap! (map-get? content-access { content-id: content-id, student: tx-sender }) err-unauthorized))
      (new-rating-sum (+ (get rating-sum content-data) rating))
      (new-total-ratings (+ (get total-ratings content-data) u1))
      (new-average (/ new-rating-sum new-total-ratings))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    
    (map-set content-ratings
      { content-id: content-id, rater: tx-sender }
      {
        rating: rating,
        review: review,
        rated-at: stacks-block-height
      }
    )
    
    (map-set content
      { content-id: content-id }
      (merge content-data {
        total-ratings: new-total-ratings,
        rating-sum: new-rating-sum,
        average-rating: new-average
      })
    )
    
    (ok true)
  )
)

;; Update progress
(define-public (update-progress (content-id uint) (completion-percentage uint))
  (let
    (
      (access-data (unwrap! (map-get? content-access { content-id: content-id, student: tx-sender }) err-unauthorized))
      (content-data (unwrap! (map-get? content { content-id: content-id }) err-not-found))
      (is-now-completed (>= completion-percentage u100))
    )
    (map-set content-access
      { content-id: content-id, student: tx-sender }
      (merge access-data {
        last-accessed: stacks-block-height,
        completion-percentage: completion-percentage,
        is-completed: is-now-completed
      })
    )
    
    (if (and is-now-completed (not (get is-completed access-data)))
      (map-set content
        { content-id: content-id }
        (merge content-data {
          total-completions: (+ (get total-completions content-data) u1)
        })
      )
      true
    )
    
    (ok true)
  )
)

;; Withdraw earnings
(define-public (withdraw-earnings (amount uint))
  (let
    (
      (teacher-info (unwrap! (map-get? teacher-by-wallet { wallet: tx-sender }) err-teacher-not-found))
      (teacher-id (get teacher-id teacher-info))
      (earnings-data (unwrap! (map-get? teacher-earnings { teacher-id: teacher-id }) err-not-found))
    )
    (asserts! (<= amount (get pending-balance earnings-data)) err-unauthorized)
    
    (try! (as-contract (stx-transfer? amount tx-sender (get wallet (unwrap! (map-get? teachers { teacher-id: teacher-id }) err-not-found)))))
    
    (map-set teacher-earnings
      { teacher-id: teacher-id }
      {
        total-earned: (get total-earned earnings-data),
        total-withdrawn: (+ (get total-withdrawn earnings-data) amount),
        pending-balance: (- (get pending-balance earnings-data) amount)
      }
    )
    
    (ok true)
  )
)

;; Update platform fee (owner only)
(define-public (update-platform-fee (new-fee-percentage uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee-percentage u20) err-invalid-price) ;; Max 20% fee
    (var-set platform-fee-percentage new-fee-percentage)
    (ok true)
  )
)

