;; MindForge - Decentralized Mental Wellness Platform
;; A comprehensive blockchain-based mental health platform that tracks wellness activities,
;; rewards positive habits, and builds supportive communities

;; Contract constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-insufficient-tokens (err u105))
(define-constant err-session-not-complete (err u106))
(define-constant err-invalid-rating (err u107))

;; Token constants
(define-constant token-name "MindForge Wellness Token")
(define-constant token-symbol "MWT")
(define-constant token-decimals u6)
(define-constant token-max-supply u3000000000000) ;; 3 million tokens with 6 decimals

;; Reward amounts (in micro-tokens)
(define-constant reward-meditation-session u80000000) ;; 80 MWT
(define-constant reward-mood-tracking u30000000) ;; 30 MWT
(define-constant reward-streak-milestone u120000000) ;; 120 MWT
(define-constant reward-peer-support u60000000) ;; 60 MWT
(define-constant reward-goal-achievement u200000000) ;; 200 MWT

;; Data variables
(define-data-var total-supply uint u0)
(define-data-var next-session-id uint u1)
(define-data-var next-goal-id uint u1)
(define-data-var next-support-id uint u1)

;; Token balances
(define-map token-balances principal uint)

;; Wellness activity types
(define-map activity-types
  uint
  {
    name: (string-ascii 64),
    category: (string-ascii 32), ;; "meditation", "exercise", "journaling", "therapy"
    min-duration-minutes: uint,
    max-duration-minutes: uint,
    difficulty-level: uint, ;; 1-5
    benefits: (string-ascii 256),
    verified: bool
  }
)

;; User wellness profiles
(define-map user-profiles
  principal
  {
    username: (string-ascii 32),
    wellness-level: uint, ;; 1-10
    total-sessions: uint,
    meditation-minutes: uint,
    current-streak: uint,
    longest-streak: uint,
    mood-entries: uint,
    goals-achieved: uint,
    support-given: uint,
    join-date: uint,
    last-activity: uint,
    privacy-level: uint ;; 1-3 (public, friends, private)
  }
)

;; Wellness sessions
(define-map wellness-sessions
  uint
  {
    user: principal,
    activity-type-id: uint,
    duration-minutes: uint,
    intensity-level: uint, ;; 1-10
    mood-before: uint, ;; 1-10
    mood-after: uint, ;; 1-10
    notes: (string-ascii 500),
    timestamp: uint,
    verified: bool
  }
)

;; Daily mood tracking
(define-map mood-entries
  { user: principal, date: uint }
  {
    morning-mood: uint, ;; 1-10
    evening-mood: uint, ;; 1-10
    energy-level: uint, ;; 1-10
    stress-level: uint, ;; 1-10
    sleep-quality: uint, ;; 1-10
    notes: (string-ascii 300),
    gratitude-items: (list 3 (string-ascii 100))
  }
)

;; Wellness goals
(define-map wellness-goals
  uint
  {
    user: principal,
    goal-type: (string-ascii 32), ;; "meditation", "exercise", "mood", "habit"
    description: (string-ascii 256),
    target-value: uint,
    current-progress: uint,
    target-date: uint,
    created-date: uint,
    completed: bool,
    public: bool
  }
)

;; Peer support system
(define-map support-messages
  uint
  {
    sender: principal,
    recipient: principal,
    message-type: (string-ascii 32), ;; "encouragement", "advice", "check-in"
    content: (string-ascii 500),
    timestamp: uint,
    helpful-votes: uint,
    anonymous: bool
  }
)

;; Wellness streaks
(define-map user-streaks
  { user: principal, activity-type: (string-ascii 32) }
  {
    current-count: uint,
    longest-count: uint,
    last-activity-date: uint,
    streak-active: bool
  }
)

;; Community challenges
(define-map wellness-challenges
  uint
  {
    title: (string-ascii 128),
    description: (string-ascii 500),
    activity-type: (string-ascii 32),
    duration-days: uint,
    target-sessions: uint,
    participants: uint,
    start-date: uint,
    end-date: uint,
    active: bool
  }
)

;; Helper function to get or create user profile
(define-private (get-or-create-profile (user principal))
  (match (map-get? user-profiles user)
    profile profile
    {
      username: "",
      wellness-level: u5,
      total-sessions: u0,
      meditation-minutes: u0,
      current-streak: u0,
      longest-streak: u0,
      mood-entries: u0,
      goals-achieved: u0,
      support-given: u0,
      join-date: stacks-block-height,
      last-activity: stacks-block-height,
      privacy-level: u2
    }
  )
)

;; Token functions
(define-read-only (get-name)
  (ok token-name)
)

(define-read-only (get-symbol)
  (ok token-symbol)
)

(define-read-only (get-decimals)
  (ok token-decimals)
)

(define-read-only (get-balance (user principal))
  (ok (default-to u0 (map-get? token-balances user)))
)

(define-read-only (get-total-supply)
  (ok (var-get total-supply))
)

(define-private (mint-tokens (recipient principal) (amount uint))
  (let (
    (current-balance (default-to u0 (map-get? token-balances recipient)))
    (new-balance (+ current-balance amount))
    (new-total-supply (+ (var-get total-supply) amount))
  )
    (asserts! (<= new-total-supply token-max-supply) err-invalid-input)
    (map-set token-balances recipient new-balance)
    (var-set total-supply new-total-supply)
    (ok amount)
  )
)

(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (let (
    (sender-balance (default-to u0 (map-get? token-balances sender)))
  )
    (asserts! (is-eq tx-sender sender) err-unauthorized)
    (asserts! (>= sender-balance amount) err-insufficient-tokens)
    (try! (mint-tokens recipient amount))
    (map-set token-balances sender (- sender-balance amount))
    (print {action: "transfer", sender: sender, recipient: recipient, amount: amount, memo: memo})
    (ok true)
  )
)

;; Activity type management
(define-public (add-activity-type (name (string-ascii 64)) (category (string-ascii 32))
                                 (min-duration uint) (max-duration uint) (difficulty uint) (benefits (string-ascii 256)))
  (let (
    (activity-id (var-get next-session-id))
  )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (> (len category) u0) err-invalid-input)
    (asserts! (< min-duration max-duration) err-invalid-input)
    (asserts! (and (>= difficulty u1) (<= difficulty u5)) err-invalid-input)
    
    (map-set activity-types activity-id {
      name: name,
      category: category,
      min-duration-minutes: min-duration,
      max-duration-minutes: max-duration,
      difficulty-level: difficulty,
      benefits: benefits,
      verified: false
    })
    
    (var-set next-session-id (+ activity-id u1))
    (print {action: "activity-type-added", activity-id: activity-id, name: name})
    (ok activity-id)
  )
)

;; Wellness session logging
(define-public (log-wellness-session (activity-type-id uint) (duration-minutes uint) 
                                    (intensity-level uint) (mood-before uint) (mood-after uint) 
                                    (notes (string-ascii 500)))
  (let (
    (activity-type (unwrap! (map-get? activity-types activity-type-id) err-not-found))
    (session-id (var-get next-session-id))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (>= duration-minutes (get min-duration-minutes activity-type)) err-invalid-input)
    (asserts! (<= duration-minutes (get max-duration-minutes activity-type)) err-invalid-input)
    (asserts! (and (>= intensity-level u1) (<= intensity-level u10)) err-invalid-input)
    (asserts! (and (>= mood-before u1) (<= mood-before u10)) err-invalid-input)
    (asserts! (and (>= mood-after u1) (<= mood-after u10)) err-invalid-input)
    
    ;; Create session record
    (map-set wellness-sessions session-id {
      user: tx-sender,
      activity-type-id: activity-type-id,
      duration-minutes: duration-minutes,
      intensity-level: intensity-level,
      mood-before: mood-before,
      mood-after: mood-after,
      notes: notes,
      timestamp: stacks-block-height,
      verified: false
    })
    
    ;; Update user profile
    (map-set user-profiles tx-sender
      (merge profile {
        total-sessions: (+ (get total-sessions profile) u1),
        meditation-minutes: (if (is-eq (get category activity-type) "meditation") 
                              (+ (get meditation-minutes profile) duration-minutes)
                              (get meditation-minutes profile)),
        current-streak: (+ (get current-streak profile) u1),
        last-activity: stacks-block-height
      })
    )
    
    ;; Award session reward
    (try! (mint-tokens tx-sender reward-meditation-session))
    
    ;; Check for streak milestones
    (if (is-eq (mod (get current-streak profile) u7) u6) ;; Every 7-day streak
      (begin
        (try! (mint-tokens tx-sender reward-streak-milestone))
        true
      )
      true
    )
    
    (var-set next-session-id (+ session-id u1))
    (print {action: "wellness-session-logged", session-id: session-id, user: tx-sender, duration: duration-minutes})
    (ok session-id)
  )
)

;; Daily mood tracking
(define-public (log-daily-mood (morning-mood uint) (evening-mood uint) (energy-level uint) 
                              (stress-level uint) (sleep-quality uint) (notes (string-ascii 300))
                              (gratitude-items (list 3 (string-ascii 100))))
  (let (
    (today (/ stacks-block-height u144)) ;; Simplified daily grouping
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (and (>= morning-mood u1) (<= morning-mood u10)) err-invalid-input)
    (asserts! (and (>= evening-mood u1) (<= evening-mood u10)) err-invalid-input)
    (asserts! (and (>= energy-level u1) (<= energy-level u10)) err-invalid-input)
    (asserts! (and (>= stress-level u1) (<= stress-level u10)) err-invalid-input)
    (asserts! (and (>= sleep-quality u1) (<= sleep-quality u10)) err-invalid-input)
    
    (map-set mood-entries {user: tx-sender, date: today} {
      morning-mood: morning-mood,
      evening-mood: evening-mood,
      energy-level: energy-level,
      stress-level: stress-level,
      sleep-quality: sleep-quality,
      notes: notes,
      gratitude-items: gratitude-items
    })
    
    ;; Update profile
    (map-set user-profiles tx-sender
      (merge profile {
        mood-entries: (+ (get mood-entries profile) u1),
        last-activity: stacks-block-height
      })
    )
    
    ;; Award mood tracking reward
    (try! (mint-tokens tx-sender reward-mood-tracking))
    
    (print {action: "mood-logged", user: tx-sender, date: today})
    (ok true)
  )
)

;; Wellness goal setting
(define-public (create-wellness-goal (goal-type (string-ascii 32)) (description (string-ascii 256))
                                    (target-value uint) (target-date uint) (public bool))
  (let (
    (goal-id (var-get next-goal-id))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len goal-type) u0) err-invalid-input)
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (> target-value u0) err-invalid-input)
    (asserts! (> target-date stacks-block-height) err-invalid-input)
    
    (map-set wellness-goals goal-id {
      user: tx-sender,
      goal-type: goal-type,
      description: description,
      target-value: target-value,
      current-progress: u0,
      target-date: target-date,
      created-date: stacks-block-height,
      completed: false,
      public: public
    })
    
    (map-set user-profiles tx-sender (merge profile {last-activity: stacks-block-height}))
    
    (var-set next-goal-id (+ goal-id u1))
    (print {action: "wellness-goal-created", goal-id: goal-id, user: tx-sender})
    (ok goal-id)
  )
)

(define-public (update-goal-progress (goal-id uint) (progress-value uint))
  (let (
    (goal (unwrap! (map-get? wellness-goals goal-id) err-not-found))
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (is-eq tx-sender (get user goal)) err-unauthorized)
    (asserts! (not (get completed goal)) err-invalid-input)
    
    ;; Update goal progress
    (map-set wellness-goals goal-id
      (merge goal {
        current-progress: progress-value,
        completed: (>= progress-value (get target-value goal))
      })
    )
    
    ;; Award completion reward if achieved
    (if (>= progress-value (get target-value goal))
      (begin
        (try! (mint-tokens tx-sender reward-goal-achievement))
        (map-set user-profiles tx-sender
          (merge profile {
            goals-achieved: (+ (get goals-achieved profile) u1),
            wellness-level: (+ (get wellness-level profile) u1),
            last-activity: stacks-block-height
          })
        )
        true
      )
      (begin
        (map-set user-profiles tx-sender (merge profile {last-activity: stacks-block-height}))
        true
      )
    )
    
    (print {action: "goal-progress-updated", goal-id: goal-id, progress: progress-value})
    (ok true)
  )
)

;; Peer support system
(define-public (send-support-message (recipient principal) (message-type (string-ascii 32))
                                    (content (string-ascii 500)) (anonymous bool))
  (let (
    (support-id (var-get next-support-id))
    (sender-profile (get-or-create-profile tx-sender))
    (recipient-profile (get-or-create-profile recipient))
  )
    (asserts! (> (len message-type) u0) err-invalid-input)
    (asserts! (> (len content) u0) err-invalid-input)
    (asserts! (not (is-eq tx-sender recipient)) err-invalid-input)
    
    (map-set support-messages support-id {
      sender: tx-sender,
      recipient: recipient,
      message-type: message-type,
      content: content,
      timestamp: stacks-block-height,
      helpful-votes: u0,
      anonymous: anonymous
    })
    
    ;; Award support reward
    (try! (mint-tokens tx-sender reward-peer-support))
    
    ;; Update sender profile
    (map-set user-profiles tx-sender
      (merge sender-profile {
        support-given: (+ (get support-given sender-profile) u1),
        last-activity: stacks-block-height
      })
    )
    
    (var-set next-support-id (+ support-id u1))
    (print {action: "support-message-sent", support-id: support-id, recipient: recipient})
    (ok support-id)
  )
)

;; Wellness challenge participation
(define-public (create-wellness-challenge (title (string-ascii 128)) (description (string-ascii 500))
                                         (activity-type (string-ascii 32)) (duration-days uint) (target-sessions uint))
  (let (
    (challenge-id (var-get next-goal-id)) ;; Reuse counter
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (> duration-days u0) err-invalid-input)
    (asserts! (> target-sessions u0) err-invalid-input)
    
    (map-set wellness-challenges challenge-id {
      title: title,
      description: description,
      activity-type: activity-type,
      duration-days: duration-days,
      target-sessions: target-sessions,
      participants: u0,
      start-date: stacks-block-height,
      end-date: (+ stacks-block-height duration-days),
      active: true
    })
    
    (map-set user-profiles tx-sender (merge profile {last-activity: stacks-block-height}))
    
    (var-set next-goal-id (+ challenge-id u1))
    (print {action: "wellness-challenge-created", challenge-id: challenge-id, creator: tx-sender})
    (ok challenge-id)
  )
)

;; Read-only functions
(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles user)
)

(define-read-only (get-activity-type (activity-id uint))
  (map-get? activity-types activity-id)
)

(define-read-only (get-wellness-session (session-id uint))
  (map-get? wellness-sessions session-id)
)

(define-read-only (get-mood-entry (user principal) (date uint))
  (map-get? mood-entries {user: user, date: date})
)

(define-read-only (get-wellness-goal (goal-id uint))
  (map-get? wellness-goals goal-id)
)

(define-read-only (get-support-message (support-id uint))
  (map-get? support-messages support-id)
)

(define-read-only (get-user-streak (user principal) (activity-type (string-ascii 32)))
  (map-get? user-streaks {user: user, activity-type: activity-type})
)

(define-read-only (get-wellness-challenge (challenge-id uint))
  (map-get? wellness-challenges challenge-id)
)

;; Admin and user functions
(define-public (verify-activity-type (activity-id uint))
  (let (
    (activity-type (unwrap! (map-get? activity-types activity-id) err-not-found))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set activity-types activity-id (merge activity-type {verified: true}))
    (print {action: "activity-type-verified", activity-id: activity-id})
    (ok true)
  )
)

(define-public (update-username (new-username (string-ascii 32)))
  (let (
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (> (len new-username) u0) err-invalid-input)
    (map-set user-profiles tx-sender (merge profile {username: new-username}))
    (print {action: "username-updated", user: tx-sender, username: new-username})
    (ok true)
  )
)

(define-public (update-privacy-level (new-level uint))
  (let (
    (profile (get-or-create-profile tx-sender))
  )
    (asserts! (and (>= new-level u1) (<= new-level u3)) err-invalid-input)
    (map-set user-profiles tx-sender (merge profile {privacy-level: new-level}))
    (print {action: "privacy-level-updated", user: tx-sender, level: new-level})
    (ok true)
  )
)