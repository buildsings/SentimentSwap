;; title: SentimentSwap
;; version: 1.0.0
;; summary: Collective mood oracle with tradeable sentiment derivatives
;; description: Transforms aggregate sentiment intelligence into tradeable synthetic
;;              derivatives reflecting behavioral momentum and market psychology indicators

;; ============================================
;; TRAITS
;; ============================================

;; ============================================
;; TOKEN DEFINITIONS
;; ============================================

;; Sentiment derivative tokens - represent bullish/bearish positions
(define-fungible-token sentiment-bull-token)
(define-fungible-token sentiment-bear-token)

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-SENTIMENT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-ORACLE-LOCKED (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-EPOCH-NOT-ENDED (err u105))
(define-constant ERR-ALREADY-SUBMITTED (err u106))
(define-constant ERR-NO-POSITION (err u107))
(define-constant ERR-EPOCH-ENDED (err u108))

;; Sentiment bounds (0-100 scale)
(define-constant MIN-SENTIMENT u0)
(define-constant MAX-SENTIMENT u100)
(define-constant NEUTRAL-SENTIMENT u50)

;; Oracle configuration
(define-constant EPOCH-LENGTH u144) ;; ~24 hours in blocks (10 min blocks)
(define-constant MIN-ORACLES-FOR-CONSENSUS u3)
(define-constant ORACLE-STAKE-REQUIRED u1000000) ;; 1 STX in microSTX

;; Token pricing
(define-constant BASE-TOKEN-PRICE u100000) ;; 0.1 STX per token

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Current aggregated sentiment (0-100 scale)
(define-data-var current-sentiment uint NEUTRAL-SENTIMENT)

;; Sentiment momentum indicator (-100 to +100, stored as 0-200)
(define-data-var sentiment-momentum uint u100)

;; Oracle state
(define-data-var oracle-locked bool false)
(define-data-var current-epoch uint u0)
(define-data-var epoch-start-block uint u0)
(define-data-var total-oracle-submissions uint u0)
(define-data-var sentiment-sum uint u0)

;; Market statistics
(define-data-var total-bull-volume uint u0)
(define-data-var total-bear-volume uint u0)
(define-data-var last-settlement-epoch uint u0)

;; ============================================
;; DATA MAPS
;; ============================================

;; Registered oracles with their stake
(define-map oracles
    principal
    {
        stake: uint,
        reputation: uint,
        total-submissions: uint,
        accuracy-score: uint
    }
)

;; Oracle submissions per epoch
(define-map oracle-submissions
    { oracle: principal, epoch: uint }
    { sentiment: uint, timestamp: uint }
)

;; User derivative positions
(define-map user-positions
    principal
    {
        bull-tokens: uint,
        bear-tokens: uint,
        entry-sentiment: uint,
        entry-epoch: uint
    }
)

;; Historical sentiment data
(define-map epoch-sentiment
    uint
    {
        final-sentiment: uint,
        momentum: uint,
        oracle-count: uint,
        bull-volume: uint,
        bear-volume: uint
    }
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
    (is-eq tx-sender (var-get contract-owner))
)

;; Check if caller is registered oracle
(define-private (is-registered-oracle (oracle principal))
    (match (map-get? oracles oracle)
        oracle-data (>= (get stake oracle-data) ORACLE-STAKE-REQUIRED)
        false
    )
)

;; Calculate weighted sentiment based on oracle reputation
(define-private (calculate-weighted-sentiment (sentiment uint) (reputation uint))
    (/ (* sentiment (+ u100 reputation)) u100)
)

;; Calculate token price based on sentiment deviation
(define-private (calculate-dynamic-price (is-bull bool))
    (let (
        (sentiment (var-get current-sentiment))
        (deviation (if (> sentiment NEUTRAL-SENTIMENT)
                      (- sentiment NEUTRAL-SENTIMENT)
                      (- NEUTRAL-SENTIMENT sentiment)))
        (price-multiplier (+ u100 (* deviation u2)))
    )
        (if is-bull
            (if (> sentiment NEUTRAL-SENTIMENT)
                (/ (* BASE-TOKEN-PRICE price-multiplier) u100)
                (/ (* BASE-TOKEN-PRICE u100) price-multiplier)
            )
            (if (< sentiment NEUTRAL-SENTIMENT)
                (/ (* BASE-TOKEN-PRICE price-multiplier) u100)
                (/ (* BASE-TOKEN-PRICE u100) price-multiplier)
            )
        )
    )
)

;; Update momentum based on sentiment change
(define-private (update-momentum (new-sentiment uint))
    (let (
        (old-sentiment (var-get current-sentiment))
        (momentum-change (if (> new-sentiment old-sentiment)
                            (- new-sentiment old-sentiment)
                            u0))
        (momentum-decrease (if (< new-sentiment old-sentiment)
                              (- old-sentiment new-sentiment)
                              u0))
        (current-momentum (var-get sentiment-momentum))
        (new-momentum (if (> momentum-change u0)
                         (if (< (+ current-momentum momentum-change) u200)
                             (+ current-momentum momentum-change)
                             u200)
                         (if (> current-momentum momentum-decrease)
                             (- current-momentum momentum-decrease)
                             u0)))
    )
        (var-set sentiment-momentum new-momentum)
        new-momentum
    )
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Register as an oracle by staking STX
(define-public (register-oracle)
    (let (
        (sender tx-sender)
    )
        (asserts! (>= (stx-get-balance sender) ORACLE-STAKE-REQUIRED) ERR-INSUFFICIENT-BALANCE)
        (try! (stx-transfer? ORACLE-STAKE-REQUIRED sender (as-contract tx-sender)))
        (map-set oracles sender {
            stake: ORACLE-STAKE-REQUIRED,
            reputation: u100,
            total-submissions: u0,
            accuracy-score: u50
        })
        (ok true)
    )
)

;; Oracle submits sentiment reading
(define-public (submit-sentiment (sentiment uint))
    (let (
        (sender tx-sender)
        (current-epoch-val (var-get current-epoch))
    )
        (asserts! (is-registered-oracle sender) ERR-NOT-AUTHORIZED)
        (asserts! (and (>= sentiment MIN-SENTIMENT) (<= sentiment MAX-SENTIMENT)) ERR-INVALID-SENTIMENT)
        (asserts! (not (var-get oracle-locked)) ERR-ORACLE-LOCKED)
        (asserts! (is-none (map-get? oracle-submissions { oracle: sender, epoch: current-epoch-val })) ERR-ALREADY-SUBMITTED)

        ;; Record submission
        (map-set oracle-submissions
            { oracle: sender, epoch: current-epoch-val }
            { sentiment: sentiment, timestamp: stacks-block-height }
        )

        ;; Update aggregates
        (var-set sentiment-sum (+ (var-get sentiment-sum) sentiment))
        (var-set total-oracle-submissions (+ (var-get total-oracle-submissions) u1))

        ;; Update oracle stats
        (match (map-get? oracles sender)
            oracle-data (map-set oracles sender (merge oracle-data {
                total-submissions: (+ (get total-submissions oracle-data) u1)
            }))
            false
        )

        (ok true)
    )
)

;; Finalize epoch and calculate aggregate sentiment
(define-public (finalize-epoch)
    (let (
        (submissions (var-get total-oracle-submissions))
        (sum (var-get sentiment-sum))
        (epoch (var-get current-epoch))
        (start-block (var-get epoch-start-block))
    )
        (asserts! (>= stacks-block-height (+ start-block EPOCH-LENGTH)) ERR-EPOCH-NOT-ENDED)
        (asserts! (>= submissions MIN-ORACLES-FOR-CONSENSUS) ERR-NOT-AUTHORIZED)

        (let (
            (new-sentiment (/ sum submissions))
            (new-momentum (update-momentum new-sentiment))
        )
            ;; Store epoch data
            (map-set epoch-sentiment epoch {
                final-sentiment: new-sentiment,
                momentum: new-momentum,
                oracle-count: submissions,
                bull-volume: (var-get total-bull-volume),
                bear-volume: (var-get total-bear-volume)
            })

            ;; Update state
            (var-set current-sentiment new-sentiment)
            (var-set current-epoch (+ epoch u1))
            (var-set epoch-start-block stacks-block-height)
            (var-set total-oracle-submissions u0)
            (var-set sentiment-sum u0)
            (var-set last-settlement-epoch epoch)

            (ok { sentiment: new-sentiment, momentum: new-momentum })
        )
    )
)

;; Buy bull tokens (betting sentiment will increase)
(define-public (buy-bull-tokens (amount uint))
    (let (
        (sender tx-sender)
        (price (calculate-dynamic-price true))
        (total-cost (* amount price))
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= (stx-get-balance sender) total-cost) ERR-INSUFFICIENT-BALANCE)

        (try! (stx-transfer? total-cost sender (as-contract tx-sender)))
        (try! (as-contract (ft-mint? sentiment-bull-token amount sender)))

        ;; Update position
        (match (map-get? user-positions sender)
            position (map-set user-positions sender (merge position {
                bull-tokens: (+ (get bull-tokens position) amount),
                entry-sentiment: (var-get current-sentiment),
                entry-epoch: (var-get current-epoch)
            }))
            (map-set user-positions sender {
                bull-tokens: amount,
                bear-tokens: u0,
                entry-sentiment: (var-get current-sentiment),
                entry-epoch: (var-get current-epoch)
            })
        )

        (var-set total-bull-volume (+ (var-get total-bull-volume) amount))
        (ok { tokens: amount, cost: total-cost })
    )
)

;; Buy bear tokens (betting sentiment will decrease)
(define-public (buy-bear-tokens (amount uint))
    (let (
        (sender tx-sender)
        (price (calculate-dynamic-price false))
        (total-cost (* amount price))
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= (stx-get-balance sender) total-cost) ERR-INSUFFICIENT-BALANCE)

        (try! (stx-transfer? total-cost sender (as-contract tx-sender)))
        (try! (as-contract (ft-mint? sentiment-bear-token amount sender)))

        ;; Update position
        (match (map-get? user-positions sender)
            position (map-set user-positions sender (merge position {
                bear-tokens: (+ (get bear-tokens position) amount),
                entry-sentiment: (var-get current-sentiment),
                entry-epoch: (var-get current-epoch)
            }))
            (map-set user-positions sender {
                bull-tokens: u0,
                bear-tokens: amount,
                entry-sentiment: (var-get current-sentiment),
                entry-epoch: (var-get current-epoch)
            })
        )

        (var-set total-bear-volume (+ (var-get total-bear-volume) amount))
        (ok { tokens: amount, cost: total-cost })
    )
)

;; Redeem tokens for STX based on sentiment performance
(define-public (redeem-bull-tokens (amount uint))
    (let (
        (sender tx-sender)
        (balance (ft-get-balance sentiment-bull-token sender))
        (current-sent (var-get current-sentiment))
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= balance amount) ERR-INSUFFICIENT-BALANCE)

        (match (map-get? user-positions sender)
            position
            (let (
                (entry-sent (get entry-sentiment position))
                (profit-multiplier (if (> current-sent entry-sent)
                                      (+ u100 (* (- current-sent entry-sent) u2))
                                      (if (> entry-sent current-sent)
                                          (- u100 (/ (* (- entry-sent current-sent) u100) u100))
                                          u100)))
                (payout (/ (* amount BASE-TOKEN-PRICE profit-multiplier) u100))
            )
                (try! (ft-burn? sentiment-bull-token amount sender))
                (try! (as-contract (stx-transfer? payout tx-sender sender)))

                (map-set user-positions sender (merge position {
                    bull-tokens: (- (get bull-tokens position) amount)
                }))

                (ok { redeemed: amount, payout: payout })
            )
            ERR-NO-POSITION
        )
    )
)

;; Redeem bear tokens for STX based on sentiment performance
(define-public (redeem-bear-tokens (amount uint))
    (let (
        (sender tx-sender)
        (balance (ft-get-balance sentiment-bear-token sender))
        (current-sent (var-get current-sentiment))
    )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= balance amount) ERR-INSUFFICIENT-BALANCE)

        (match (map-get? user-positions sender)
            position
            (let (
                (entry-sent (get entry-sentiment position))
                (profit-multiplier (if (< current-sent entry-sent)
                                      (+ u100 (* (- entry-sent current-sent) u2))
                                      (if (> current-sent entry-sent)
                                          (- u100 (/ (* (- current-sent entry-sent) u100) u100))
                                          u100)))
                (payout (/ (* amount BASE-TOKEN-PRICE profit-multiplier) u100))
            )
                (try! (ft-burn? sentiment-bear-token amount sender))
                (try! (as-contract (stx-transfer? payout tx-sender sender)))

                (map-set user-positions sender (merge position {
                    bear-tokens: (- (get bear-tokens position) amount)
                }))

                (ok { redeemed: amount, payout: payout })
            )
            ERR-NO-POSITION
        )
    )
)

;; Withdraw oracle stake (with penalty if reputation is low)
(define-public (withdraw-oracle-stake)
    (let (
        (sender tx-sender)
    )
        (match (map-get? oracles sender)
            oracle-data
            (let (
                (stake (get stake oracle-data))
                (reputation (get reputation oracle-data))
                (penalty (if (< reputation u50) (/ (* stake (- u50 reputation)) u100) u0))
                (payout (- stake penalty))
            )
                (try! (as-contract (stx-transfer? payout tx-sender sender)))
                (map-delete oracles sender)
                (ok { withdrawn: payout, penalty: penalty })
            )
            ERR-NOT-AUTHORIZED
        )
    )
)

;; Admin: Lock/unlock oracle submissions
(define-public (set-oracle-lock (locked bool))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set oracle-locked locked)
        (ok locked)
    )
)

;; Admin: Transfer ownership
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok new-owner)
    )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get current aggregated sentiment
(define-read-only (get-current-sentiment)
    (ok {
        sentiment: (var-get current-sentiment),
        momentum: (var-get sentiment-momentum),
        epoch: (var-get current-epoch)
    })
)

;; Get market psychology indicators
(define-read-only (get-market-psychology)
    (let (
        (sentiment (var-get current-sentiment))
        (momentum (var-get sentiment-momentum))
        (bull-vol (var-get total-bull-volume))
        (bear-vol (var-get total-bear-volume))
        (total-vol (+ bull-vol bear-vol))
    )
        (ok {
            sentiment: sentiment,
            momentum: momentum,
            fear-greed-index: sentiment,
            bull-bear-ratio: (if (> bear-vol u0) (/ (* bull-vol u100) bear-vol) u0),
            market-direction: (if (> sentiment NEUTRAL-SENTIMENT) "bullish"
                              (if (< sentiment NEUTRAL-SENTIMENT) "bearish" "neutral")),
            total-volume: total-vol
        })
    )
)

;; Get oracle information
(define-read-only (get-oracle-info (oracle principal))
    (map-get? oracles oracle)
)

;; Get user position
(define-read-only (get-user-position (user principal))
    (map-get? user-positions user)
)

;; Get token balances for user
(define-read-only (get-token-balances (user principal))
    (ok {
        bull-tokens: (ft-get-balance sentiment-bull-token user),
        bear-tokens: (ft-get-balance sentiment-bear-token user)
    })
)

;; Get current token prices
(define-read-only (get-token-prices)
    (ok {
        bull-price: (calculate-dynamic-price true),
        bear-price: (calculate-dynamic-price false)
    })
)

;; Get epoch information
(define-read-only (get-epoch-info)
    (ok {
        current-epoch: (var-get current-epoch),
        epoch-start-block: (var-get epoch-start-block),
        current-block: stacks-block-height,
        blocks-remaining: (if (> (+ (var-get epoch-start-block) EPOCH-LENGTH) stacks-block-height)
                            (- (+ (var-get epoch-start-block) EPOCH-LENGTH) stacks-block-height)
                            u0),
        submissions-count: (var-get total-oracle-submissions),
        oracle-locked: (var-get oracle-locked)
    })
)

;; Get historical epoch data
(define-read-only (get-epoch-data (epoch uint))
    (map-get? epoch-sentiment epoch)
)

;; Calculate potential payout for bull tokens
(define-read-only (estimate-bull-payout (user principal) (amount uint))
    (match (map-get? user-positions user)
        position
        (let (
            (entry-sent (get entry-sentiment position))
            (current-sent (var-get current-sentiment))
            (profit-multiplier (if (> current-sent entry-sent)
                                  (+ u100 (* (- current-sent entry-sent) u2))
                                  (if (> entry-sent current-sent)
                                      (- u100 (/ (* (- entry-sent current-sent) u100) u100))
                                      u100)))
        )
            (ok (/ (* amount BASE-TOKEN-PRICE profit-multiplier) u100))
        )
        (ok u0)
    )
)

;; Calculate potential payout for bear tokens
(define-read-only (estimate-bear-payout (user principal) (amount uint))
    (match (map-get? user-positions user)
        position
        (let (
            (entry-sent (get entry-sentiment position))
            (current-sent (var-get current-sentiment))
            (profit-multiplier (if (< current-sent entry-sent)
                                  (+ u100 (* (- entry-sent current-sent) u2))
                                  (if (> current-sent entry-sent)
                                      (- u100 (/ (* (- current-sent entry-sent) u100) u100))
                                      u100)))
        )
            (ok (/ (* amount BASE-TOKEN-PRICE profit-multiplier) u100))
        )
        (ok u0)
    )
)

;; Get contract configuration
(define-read-only (get-config)
    (ok {
        epoch-length: EPOCH-LENGTH,
        min-oracles: MIN-ORACLES-FOR-CONSENSUS,
        oracle-stake: ORACLE-STAKE-REQUIRED,
        base-token-price: BASE-TOKEN-PRICE,
        contract-owner: (var-get contract-owner)
    })
)
