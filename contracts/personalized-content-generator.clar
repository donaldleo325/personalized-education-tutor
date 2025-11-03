;; Personalized Content Generator
;; Creates customized learning materials tailored to individual learning styles
;; Adapts teaching methods and generates practice problems at appropriate difficulty levels

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-not-authorized (err u200))
(define-constant err-learner-not-found (err u201))
(define-constant err-invalid-style (err u202))
(define-constant err-content-not-found (err u203))
(define-constant err-template-not-found (err u204))
(define-constant err-already-exists (err u205))
(define-constant err-invalid-difficulty (err u206))

;; Learning styles
(define-constant style-visual u1)
(define-constant style-auditory u2)
(define-constant style-kinesthetic u3)
(define-constant style-reading u4)

;; Content types
(define-constant content-lesson u1)
(define-constant content-exercise u2)
(define-constant content-assessment u3)
(define-constant content-review u4)

;; Data Variables
(define-data-var content-counter uint u0)
(define-data-var template-counter uint u0)
(define-data-var total-learners uint u0)

;; Data Maps

;; Learner profiles with preferences
(define-map learners
    principal
    {
        name: (string-ascii 50),
        primary-style: uint,
        secondary-style: uint,
        interests: (list 5 (string-ascii 30)),
        preferred-difficulty: uint,
        content-generated: uint,
        registered-at: uint,
        active: bool
    }
)

;; Learning style effectiveness tracking
(define-map style-effectiveness
    { learner: principal, style: uint }
    {
        content-consumed: uint,
        engagement-score: uint,
        completion-rate: uint,
        average-performance: uint,
        last-updated: uint
    }
)

;; Generated content records
(define-map content-items
    uint
    {
        learner: principal,
        content-type: uint,
        subject: (string-ascii 30),
        topic: (string-ascii 100),
        difficulty-level: uint,
        learning-style: uint,
        generated-at: uint,
        accessed-count: uint,
        completed: bool,
        effectiveness-rating: uint
    }
)

;; Content templates for different styles
(define-map content-templates
    uint
    {
        template-name: (string-ascii 50),
        content-type: uint,
        learning-style: uint,
        difficulty-range-min: uint,
        difficulty-range-max: uint,
        subject-area: (string-ascii 30),
        usage-count: uint,
        active: bool
    }
)

;; Practice problem generation settings
(define-map practice-settings
    { learner: principal, subject: (string-ascii 30) }
    {
        difficulty-level: uint,
        problems-per-session: uint,
        style-preference: uint,
        include-hints: bool,
        show-worked-examples: bool,
        last-generated: uint
    }
)

;; Multi-modal explanation tracking
(define-map explanation-preferences
    { learner: principal, concept: (string-ascii 100) }
    {
        visual-attempts: uint,
        auditory-attempts: uint,
        kinesthetic-attempts: uint,
        reading-attempts: uint,
        most-effective: uint,
        mastered: bool
    }
)

;; Interest-based customization
(define-map interest-integration
    { learner: principal, content-id: uint }
    {
        interest-used: (string-ascii 30),
        engagement-boost: uint,
        completion-time: uint,
        satisfaction-score: uint
    }
)

;; Read-only functions

(define-read-only (get-learner-profile (learner principal))
    (map-get? learners learner)
)

(define-read-only (get-style-effectiveness (learner principal) (style uint))
    (map-get? style-effectiveness { learner: learner, style: style })
)

(define-read-only (get-content-item (content-id uint))
    (map-get? content-items content-id)
)

(define-read-only (get-content-template (template-id uint))
    (map-get? content-templates template-id)
)

(define-read-only (get-practice-settings (learner principal) (subject (string-ascii 30)))
    (map-get? practice-settings { learner: learner, subject: subject })
)

(define-read-only (get-explanation-preferences (learner principal) (concept (string-ascii 100)))
    (map-get? explanation-preferences { learner: learner, concept: concept })
)

(define-read-only (get-interest-integration (learner principal) (content-id uint))
    (map-get? interest-integration { learner: learner, content-id: content-id })
)

(define-read-only (get-total-learners)
    (ok (var-get total-learners))
)

(define-read-only (get-content-count)
    (ok (var-get content-counter))
)

(define-read-only (recommend-learning-style (learner principal))
    (let
        (
            (profile (unwrap! (map-get? learners learner) err-learner-not-found))
            (visual-eff (default-to { engagement-score: u0, completion-rate: u0, average-performance: u0, content-consumed: u0, last-updated: u0 }
                                    (map-get? style-effectiveness { learner: learner, style: style-visual })))
            (auditory-eff (default-to { engagement-score: u0, completion-rate: u0, average-performance: u0, content-consumed: u0, last-updated: u0 }
                                      (map-get? style-effectiveness { learner: learner, style: style-auditory })))
            (kinesthetic-eff (default-to { engagement-score: u0, completion-rate: u0, average-performance: u0, content-consumed: u0, last-updated: u0 }
                                         (map-get? style-effectiveness { learner: learner, style: style-kinesthetic })))
        )
        (if (and (> (get engagement-score visual-eff) (get engagement-score auditory-eff))
                (> (get engagement-score visual-eff) (get engagement-score kinesthetic-eff)))
            (ok style-visual)
            (if (> (get engagement-score auditory-eff) (get engagement-score kinesthetic-eff))
                (ok style-auditory)
                (ok style-kinesthetic)
            )
        )
    )
)

;; Public functions

(define-public (register-learner (name (string-ascii 50)) (primary-style uint) (interests (list 5 (string-ascii 30))))
    (let
        (
            (learner tx-sender)
        )
        (asserts! (is-none (map-get? learners learner)) err-already-exists)
        (asserts! (and (>= primary-style style-visual) (<= primary-style style-reading)) err-invalid-style)
        (map-set learners learner {
            name: name,
            primary-style: primary-style,
            secondary-style: u0,
            interests: interests,
            preferred-difficulty: u2,
            content-generated: u0,
            registered-at: stacks-block-height,
            active: true
        })
        (var-set total-learners (+ (var-get total-learners) u1))
        (ok true)
    )
)

(define-public (create-content-template 
    (template-name (string-ascii 50))
    (content-type uint)
    (learning-style uint)
    (difficulty-min uint)
    (difficulty-max uint)
    (subject-area (string-ascii 30))
)
    (let
        (
            (template-id (var-get template-counter))
        )
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (asserts! (and (>= learning-style style-visual) (<= learning-style style-reading)) err-invalid-style)
        (asserts! (<= difficulty-min difficulty-max) err-invalid-difficulty)
        (map-set content-templates template-id {
            template-name: template-name,
            content-type: content-type,
            learning-style: learning-style,
            difficulty-range-min: difficulty-min,
            difficulty-range-max: difficulty-max,
            subject-area: subject-area,
            usage-count: u0,
            active: true
        })
        (var-set template-counter (+ template-id u1))
        (ok template-id)
    )
)

(define-public (generate-content
    (content-type uint)
    (subject (string-ascii 30))
    (topic (string-ascii 100))
    (difficulty-level uint)
)
    (let
        (
            (learner tx-sender)
            (content-id (var-get content-counter))
            (learner-profile (unwrap! (map-get? learners learner) err-learner-not-found))
            (learning-style (get primary-style learner-profile))
        )
        (asserts! (and (>= difficulty-level u1) (<= difficulty-level u5)) err-invalid-difficulty)
        (map-set content-items content-id {
            learner: learner,
            content-type: content-type,
            subject: subject,
            topic: topic,
            difficulty-level: difficulty-level,
            learning-style: learning-style,
            generated-at: stacks-block-height,
            accessed-count: u0,
            completed: false,
            effectiveness-rating: u0
        })
        (var-set content-counter (+ content-id u1))
        (map-set learners learner (merge learner-profile {
            content-generated: (+ (get content-generated learner-profile) u1)
        }))
        (ok content-id)
    )
)

(define-public (configure-practice-settings
    (subject (string-ascii 30))
    (difficulty-level uint)
    (problems-per-session uint)
    (include-hints bool)
    (show-worked-examples bool)
)
    (let
        (
            (learner tx-sender)
            (learner-profile (unwrap! (map-get? learners learner) err-learner-not-found))
        )
        (asserts! (and (>= difficulty-level u1) (<= difficulty-level u5)) err-invalid-difficulty)
        (map-set practice-settings { learner: learner, subject: subject } {
            difficulty-level: difficulty-level,
            problems-per-session: problems-per-session,
            style-preference: (get primary-style learner-profile),
            include-hints: include-hints,
            show-worked-examples: show-worked-examples,
            last-generated: stacks-block-height
        })
        (ok true)
    )
)

(define-public (update-style-effectiveness
    (learner principal)
    (style uint)
    (engagement-score uint)
    (completion-rate uint)
    (performance uint)
)
    (let
        (
            (current-data (default-to 
                { content-consumed: u0, engagement-score: u0, completion-rate: u0, average-performance: u0, last-updated: u0 }
                (map-get? style-effectiveness { learner: learner, style: style })))
        )
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (asserts! (is-some (map-get? learners learner)) err-learner-not-found)
        (map-set style-effectiveness { learner: learner, style: style } {
            content-consumed: (+ (get content-consumed current-data) u1),
            engagement-score: engagement-score,
            completion-rate: completion-rate,
            average-performance: performance,
            last-updated: stacks-block-height
        })
        (ok true)
    )
)

(define-public (track-explanation-attempt
    (concept (string-ascii 100))
    (style-used uint)
    (mastered bool)
)
    (let
        (
            (learner tx-sender)
            (current-pref (default-to
                { visual-attempts: u0, auditory-attempts: u0, kinesthetic-attempts: u0, reading-attempts: u0, most-effective: u0, mastered: false }
                (map-get? explanation-preferences { learner: learner, concept: concept })))
        )
        (asserts! (is-some (map-get? learners learner)) err-learner-not-found)
        (asserts! (and (>= style-used style-visual) (<= style-used style-reading)) err-invalid-style)
        (map-set explanation-preferences { learner: learner, concept: concept } (merge current-pref {
            visual-attempts: (if (is-eq style-used style-visual) (+ (get visual-attempts current-pref) u1) (get visual-attempts current-pref)),
            auditory-attempts: (if (is-eq style-used style-auditory) (+ (get auditory-attempts current-pref) u1) (get auditory-attempts current-pref)),
            kinesthetic-attempts: (if (is-eq style-used style-kinesthetic) (+ (get kinesthetic-attempts current-pref) u1) (get kinesthetic-attempts current-pref)),
            reading-attempts: (if (is-eq style-used style-reading) (+ (get reading-attempts current-pref) u1) (get reading-attempts current-pref)),
            most-effective: (if mastered style-used (get most-effective current-pref)),
            mastered: mastered
        }))
        (ok true)
    )
)

(define-public (record-interest-integration
    (content-id uint)
    (interest-used (string-ascii 30))
    (engagement-boost uint)
    (completion-time uint)
    (satisfaction-score uint)
)
    (let
        (
            (learner tx-sender)
        )
        (asserts! (is-some (map-get? learners learner)) err-learner-not-found)
        (asserts! (is-some (map-get? content-items content-id)) err-content-not-found)
        (map-set interest-integration { learner: learner, content-id: content-id } {
            interest-used: interest-used,
            engagement-boost: engagement-boost,
            completion-time: completion-time,
            satisfaction-score: satisfaction-score
        })
        (ok true)
    )
)

(define-public (mark-content-completed (content-id uint) (effectiveness-rating uint))
    (let
        (
            (content (unwrap! (map-get? content-items content-id) err-content-not-found))
            (learner tx-sender)
        )
        (asserts! (is-eq (get learner content) learner) err-not-authorized)
        (map-set content-items content-id (merge content {
            completed: true,
            effectiveness-rating: effectiveness-rating,
            accessed-count: (+ (get accessed-count content) u1)
        }))
        (ok true)
    )
)

(define-public (update-learner-preferences
    (primary-style uint)
    (secondary-style uint)
    (interests (list 5 (string-ascii 30)))
    (preferred-difficulty uint)
)
    (let
        (
            (learner tx-sender)
            (profile (unwrap! (map-get? learners learner) err-learner-not-found))
        )
        (asserts! (and (>= primary-style style-visual) (<= primary-style style-reading)) err-invalid-style)
        (asserts! (and (>= preferred-difficulty u1) (<= preferred-difficulty u5)) err-invalid-difficulty)
        (map-set learners learner (merge profile {
            primary-style: primary-style,
            secondary-style: secondary-style,
            interests: interests,
            preferred-difficulty: preferred-difficulty
        }))
        (ok true)
    )
)

(define-public (deactivate-learner (learner principal))
    (let
        (
            (profile (unwrap! (map-get? learners learner) err-learner-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (map-set learners learner (merge profile {
            active: false
        }))
        (ok true)
    )
)

