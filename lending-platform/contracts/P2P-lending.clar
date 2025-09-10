;; Peer-to-Peer Lending Platform Smart Contract
;; Implements loan creation, funding, repayment, and default handling

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-LOAN-NOT-FOUND (err u101))
(define-constant ERR-LOAN-ALREADY-FUNDED (err u102))
(define-constant ERR-LOAN-NOT-FUNDED (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-LOAN-EXPIRED (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-LOAN-DEFAULTED (err u107))

;; Data Variables
(define-data-var loan-counter uint u0)
(define-data-var platform-fee uint u250)

;; Data Maps
(define-map loans
  { loan-id: uint }
  {
    borrower: principal,
    lender: (optional principal),
    amount: uint,
    interest-rate: uint,
    duration: uint,
    collateral: uint,
    funded-at: (optional uint),
    repaid-at: (optional uint),
    defaulted: bool,
    created-at: uint
  }
)

(define-map user-balances
  { user: principal }
  { balance: uint }
)

(define-map loan-repayments
  { loan-id: uint }
  { total-repaid: uint, last-payment: uint }
)

;; Read-only functions
(define-read-only (get-loan (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

(define-read-only (get-user-balance (user principal))
  (default-to u0 (get balance (map-get? user-balances { user: user })))
)

(define-read-only (calculate-total-repayment (loan-id uint))
  (match (map-get? loans { loan-id: loan-id })
    loan-data
    (let (
      (principal-amount (get amount loan-data))
      (annual-rate (get interest-rate loan-data))
      (duration-blocks (get duration loan-data))
      (interest (/ (* principal-amount annual-rate duration-blocks) (* u10000 u52560)))
    )
    (ok (+ principal-amount interest)))
    ERR-LOAN-NOT-FOUND
  )
)

(define-read-only (is-loan-expired (loan-id uint))
  (match (map-get? loans { loan-id: loan-id })
    loan-data
    (match (get funded-at loan-data)
      funded-block
      (> block-height (+ funded-block (get duration loan-data)))
      false)
    false
  )
)

;; Public functions
(define-public (deposit (amount uint))
  (let (
    (current-balance (get-user-balance tx-sender))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= amount u1000000000000) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set user-balances 
      { user: tx-sender }
      { balance: (+ current-balance amount) }
    )
    (ok amount)
  )
)

(define-public (withdraw (amount uint))
  (let (
    (current-balance (get-user-balance tx-sender))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (>= current-balance amount) ERR-INSUFFICIENT-FUNDS)
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    (map-set user-balances
      { user: tx-sender }
      { balance: (- current-balance amount) }
    )
    (ok amount)
  )
)

(define-public (create-loan (amount uint) (interest-rate uint) (duration uint) (collateral uint))
  (let (
    (loan-id (+ (var-get loan-counter) u1))
    (validated-amount (if (and (> amount u0) (<= amount u1000000000000)) amount u0))
    (validated-collateral (if (and (> collateral u0) (<= collateral u1000000000000)) collateral u0))
    (validated-duration (if (and (> duration u0) (<= duration u1000000)) duration u0))
    (validated-rate (if (<= interest-rate u5000) interest-rate u0))
  )
    (asserts! (> validated-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> validated-duration u0) ERR-INVALID-AMOUNT)
    (asserts! (> validated-collateral u0) ERR-INVALID-AMOUNT)
    (asserts! (<= validated-rate u5000) ERR-INVALID-AMOUNT)
    
    (try! (stx-transfer? validated-collateral tx-sender (as-contract tx-sender)))
    
    (map-set loans
      { loan-id: loan-id }
      {
        borrower: tx-sender,
        lender: none,
        amount: validated-amount,
        interest-rate: validated-rate,
        duration: validated-duration,
        collateral: validated-collateral,
        funded-at: none,
        repaid-at: none,
        defaulted: false,
        created-at: block-height
      }
    )
    (var-set loan-counter loan-id)
    (ok loan-id)
  )
)

(define-public (fund-loan (loan-id uint))
  (let (
    (validated-loan-id (if (and (> loan-id u0) (<= loan-id (var-get loan-counter))) loan-id u0))
  )
    (asserts! (> validated-loan-id u0) ERR-LOAN-NOT-FOUND)
    (let (
      (loan-data (unwrap! (map-get? loans { loan-id: validated-loan-id }) ERR-LOAN-NOT-FOUND))
      (lender-balance (get-user-balance tx-sender))
      (loan-amount (get amount loan-data))
    )
      (asserts! (is-none (get lender loan-data)) ERR-LOAN-ALREADY-FUNDED)
      (asserts! (>= lender-balance loan-amount) ERR-INSUFFICIENT-FUNDS)
      (asserts! (not (get defaulted loan-data)) ERR-LOAN-DEFAULTED)
      
      (map-set user-balances
        { user: tx-sender }
        { balance: (- lender-balance loan-amount) }
      )
      
      (let (
        (borrower-balance (get-user-balance (get borrower loan-data)))
      )
        (map-set user-balances
          { user: (get borrower loan-data) }
          { balance: (+ borrower-balance loan-amount) }
        )
      )
      
      (map-set loans
        { loan-id: validated-loan-id }
        (merge loan-data { lender: (some tx-sender), funded-at: (some block-height) })
      )
      (ok validated-loan-id)
    )
  )
)

(define-public (repay-loan (loan-id uint) (amount uint))
  (let (
    (validated-loan-id (if (and (> loan-id u0) (<= loan-id (var-get loan-counter))) loan-id u0))
    (validated-amount (if (and (> amount u0) (<= amount u1000000000000)) amount u0))
  )
    (asserts! (> validated-loan-id u0) ERR-LOAN-NOT-FOUND)
    (asserts! (> validated-amount u0) ERR-INVALID-AMOUNT)
    (let (
      (loan-data (unwrap! (map-get? loans { loan-id: validated-loan-id }) ERR-LOAN-NOT-FOUND))
      (borrower-balance (get-user-balance tx-sender))
      (total-owed (unwrap! (calculate-total-repayment validated-loan-id) ERR-LOAN-NOT-FOUND))
      (current-repayment (default-to { total-repaid: u0, last-payment: u0 } 
                         (map-get? loan-repayments { loan-id: validated-loan-id })))
      (remaining-debt (- total-owed (get total-repaid current-repayment)))
    )
      (asserts! (is-eq tx-sender (get borrower loan-data)) ERR-NOT-AUTHORIZED)
      (asserts! (is-some (get lender loan-data)) ERR-LOAN-NOT-FUNDED)
      (asserts! (not (get defaulted loan-data)) ERR-LOAN-DEFAULTED)
      (asserts! (>= borrower-balance validated-amount) ERR-INSUFFICIENT-FUNDS)
      (asserts! (<= validated-amount remaining-debt) ERR-INVALID-AMOUNT)
      
      (let (
        (lender (unwrap! (get lender loan-data) ERR-LOAN-NOT-FUNDED))
        (lender-balance (get-user-balance lender))
        (platform-fee-amount (/ (* validated-amount (var-get platform-fee)) u10000))
        (lender-payment (- validated-amount platform-fee-amount))
        (new-total-repaid (+ (get total-repaid current-repayment) validated-amount))
      )
        (map-set user-balances
          { user: tx-sender }
          { balance: (- borrower-balance validated-amount) }
        )
        
        (map-set user-balances
          { user: lender }
          { balance: (+ lender-balance lender-payment) }
        )
        
        (map-set loan-repayments
          { loan-id: validated-loan-id }
          { total-repaid: new-total-repaid, last-payment: block-height }
        )
        
        (if (is-eq new-total-repaid total-owed)
          (begin
            (map-set loans
              { loan-id: validated-loan-id }
              (merge loan-data { repaid-at: (some block-height) })
            )
            (try! (as-contract (stx-transfer? (get collateral loan-data) tx-sender (get borrower loan-data))))
          )
          true
        )
        
        (ok validated-amount)
      )
    )
  )
)

(define-public (liquidate-loan (loan-id uint))
  (let (
    (validated-loan-id (if (and (> loan-id u0) (<= loan-id (var-get loan-counter))) loan-id u0))
  )
    (asserts! (> validated-loan-id u0) ERR-LOAN-NOT-FOUND)
    (let (
      (loan-data (unwrap! (map-get? loans { loan-id: validated-loan-id }) ERR-LOAN-NOT-FOUND))
      (lender (unwrap! (get lender loan-data) ERR-LOAN-NOT-FUNDED))
    )
      (asserts! (is-eq tx-sender lender) ERR-NOT-AUTHORIZED)
      (asserts! (is-loan-expired validated-loan-id) ERR-LOAN-NOT-FOUND)
      (asserts! (is-none (get repaid-at loan-data)) ERR-LOAN-NOT-FOUND)
      
      (map-set loans
        { loan-id: validated-loan-id }
        (merge loan-data { defaulted: true })
      )
      
      (try! (as-contract (stx-transfer? (get collateral loan-data) tx-sender lender)))
      (ok validated-loan-id)
    )
  )
)

(define-public (set-platform-fee (new-fee uint))
  (let (
    (validated-fee (if (<= new-fee u1000) new-fee u0))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (<= validated-fee u1000) ERR-INVALID-AMOUNT)
    (var-set platform-fee validated-fee)
    (ok validated-fee)
  )
)