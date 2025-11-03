;; Knowledge Assessment Engine
;; Continuously assesses student understanding through interactive questions and exercises
;; Identifies knowledge gaps and adapts difficulty in real-time

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-not-authorized (err u100))
(define-constant err-student-not-found (err u101))
(define-constant err-invalid-score (err u102))
(define-constant err-invalid-difficulty (err u103))
(define-constant err-subject-not-found (err u104))
(define-constant err-assessment-not-found (err u105))
(define-constant err-already-exists (err u106))

;; Difficulty levels
(define-constant difficulty-beginner u1)
(define-constant difficulty-intermediate u2)
(define-constant difficulty-advanced u3)
(define-constant difficulty-expert u4)

;; Data Variables
(define-data-var assessment-counter uint u0)
(define-data-var total-students uint u0)

;; Data Maps

;; Student profiles with learning metrics
(define-map students
    principal
    {
        name: (string-ascii 50),
        enrolled-at: uint,
        total-assessments: uint,
        average-score: uint,
        current-level: uint,
        active: bool
    }
)

;; Subject tracking for each student
(define-map student-subjects
    { student: principal, subject: (string-ascii 30) }
    {
        mastery-level: uint,
        assessments-completed: uint,
        average-score: uint,
        current-difficulty: uint,
        last-assessment-block: uint,
        knowledge-gaps: (list 10 (string-ascii 50)),
        consecutive-correct: uint
    }
)

;; Individual assessment records
(define-map assessments
    uint
    {
        student: principal,
        subject: (string-ascii 30),
        difficulty: uint,
        score: uint,
        max-score: uint,
        duration: uint,
        completed-at: uint,
        question-count: uint
    }
)

;; Knowledge gap tracking
(define-map knowledge-gaps
    { student: principal, gap-id: uint }
    {
        subject: (string-ascii 30),
        concept: (string-ascii 100),
        identified-at: uint,
        severity: uint,
        addressed: bool
    }
)

;; Performance analytics
(define-map performance-metrics
    { student: principal, metric-type: (string-ascii 20) }
    {
        value: uint,
        last-updated: uint,
        trend: (string-ascii 10)
    }
)

;; Subject definitions
(define-map subjects
    (string-ascii 30)
    {
        total-concepts: uint,
        difficulty-levels: uint,
        active: bool
    }
)

;; Read-only functions

(define-read-only (get-student-profile (student principal))
    (map-get? students student)
)

(define-read-only (get-subject-progress (student principal) (subject (string-ascii 30)))
    (map-get? student-subjects { student: student, subject: subject })
)

(define-read-only (get-assessment (assessment-id uint))
    (map-get? assessments assessment-id)
)

(define-read-only (get-knowledge-gap (student principal) (gap-id uint))
    (map-get? knowledge-gaps { student: student, gap-id: gap-id })
)

(define-read-only (get-performance-metric (student principal) (metric-type (string-ascii 20)))
    (map-get? performance-metrics { student: student, metric-type: metric-type })
)

(define-read-only (get-subject-info (subject (string-ascii 30)))
    (map-get? subjects subject)
)

(define-read-only (get-total-students)
    (ok (var-get total-students))
)

(define-read-only (get-assessment-count)
    (ok (var-get assessment-counter))
)

(define-read-only (calculate-difficulty-adjustment (current-difficulty uint) (score uint) (max-score uint))
    (let
        (
            (percentage (/ (* score u100) max-score))
        )
        (if (>= percentage u90)
            (if (< current-difficulty difficulty-expert)
                (ok (+ current-difficulty u1))
                (ok current-difficulty)
            )
            (if (<= percentage u50)
                (if (> current-difficulty difficulty-beginner)
                    (ok (- current-difficulty u1))
                    (ok current-difficulty)
                )
                (ok current-difficulty)
            )
        )
    )
)

;; Public functions

(define-public (register-student (name (string-ascii 50)))
    (let
        (
            (student tx-sender)
        )
        (asserts! (is-none (map-get? students student)) err-already-exists)
        (map-set students student {
            name: name,
            enrolled-at: stacks-block-height,
            total-assessments: u0,
            average-score: u0,
            current-level: difficulty-beginner,
            active: true
        })
        (var-set total-students (+ (var-get total-students) u1))
        (ok true)
    )
)

(define-public (register-subject (subject (string-ascii 30)) (total-concepts uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (asserts! (is-none (map-get? subjects subject)) err-already-exists)
        (map-set subjects subject {
            total-concepts: total-concepts,
            difficulty-levels: u4,
            active: true
        })
        (ok true)
    )
)

(define-public (enroll-in-subject (subject (string-ascii 30)))
    (let
        (
            (student tx-sender)
        )
        (asserts! (is-some (map-get? students student)) err-student-not-found)
        (asserts! (is-some (map-get? subjects subject)) err-subject-not-found)
        (asserts! (is-none (map-get? student-subjects { student: student, subject: subject })) err-already-exists)
        (map-set student-subjects { student: student, subject: subject } {
            mastery-level: u0,
            assessments-completed: u0,
            average-score: u0,
            current-difficulty: difficulty-beginner,
            last-assessment-block: stacks-block-height,
            knowledge-gaps: (list ),
            consecutive-correct: u0
        })
        (ok true)
    )
)

(define-public (submit-assessment 
    (subject (string-ascii 30))
    (difficulty uint)
    (score uint)
    (max-score uint)
    (duration uint)
    (question-count uint)
)
    (let
        (
            (student tx-sender)
            (assessment-id (var-get assessment-counter))
            (student-profile (unwrap! (map-get? students student) err-student-not-found))
            (subject-progress (unwrap! (map-get? student-subjects { student: student, subject: subject }) err-subject-not-found))
            (new-difficulty (unwrap! (calculate-difficulty-adjustment difficulty score max-score) err-invalid-difficulty))
        )
        (asserts! (<= score max-score) err-invalid-score)
        (asserts! (and (>= difficulty difficulty-beginner) (<= difficulty difficulty-expert)) err-invalid-difficulty)
        
        ;; Record assessment
        (map-set assessments assessment-id {
            student: student,
            subject: subject,
            difficulty: difficulty,
            score: score,
            max-score: max-score,
            duration: duration,
            completed-at: stacks-block-height,
            question-count: question-count
        })
        
        ;; Update counters
        (var-set assessment-counter (+ assessment-id u1))
        
        ;; Update student profile
        (map-set students student (merge student-profile {
            total-assessments: (+ (get total-assessments student-profile) u1),
            average-score: (/ (+ (* (get average-score student-profile) (get total-assessments student-profile)) score) 
                             (+ (get total-assessments student-profile) u1))
        }))
        
        ;; Update subject progress
        (map-set student-subjects { student: student, subject: subject } (merge subject-progress {
            assessments-completed: (+ (get assessments-completed subject-progress) u1),
            average-score: (/ (+ (* (get average-score subject-progress) (get assessments-completed subject-progress)) score)
                            (+ (get assessments-completed subject-progress) u1)),
            current-difficulty: new-difficulty,
            last-assessment-block: stacks-block-height,
            consecutive-correct: (if (>= (/ (* score u100) max-score) u80)
                                    (+ (get consecutive-correct subject-progress) u1)
                                    u0)
        }))
        
        (ok assessment-id)
    )
)

(define-public (record-knowledge-gap 
    (student principal)
    (subject (string-ascii 30))
    (concept (string-ascii 100))
    (severity uint)
    (gap-id uint)
)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (asserts! (is-some (map-get? students student)) err-student-not-found)
        (asserts! (is-some (map-get? subjects subject)) err-subject-not-found)
        (map-set knowledge-gaps { student: student, gap-id: gap-id } {
            subject: subject,
            concept: concept,
            identified-at: stacks-block-height,
            severity: severity,
            addressed: false
        })
        (ok true)
    )
)

(define-public (mark-gap-addressed (student principal) (gap-id uint))
    (let
        (
            (gap (unwrap! (map-get? knowledge-gaps { student: student, gap-id: gap-id }) err-assessment-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (map-set knowledge-gaps { student: student, gap-id: gap-id } (merge gap {
            addressed: true
        }))
        (ok true)
    )
)

(define-public (update-performance-metric 
    (student principal)
    (metric-type (string-ascii 20))
    (value uint)
    (trend (string-ascii 10))
)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (asserts! (is-some (map-get? students student)) err-student-not-found)
        (map-set performance-metrics { student: student, metric-type: metric-type } {
            value: value,
            last-updated: stacks-block-height,
            trend: trend
        })
        (ok true)
    )
)

(define-public (deactivate-student (student principal))
    (let
        (
            (profile (unwrap! (map-get? students student) err-student-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-not-authorized)
        (map-set students student (merge profile {
            active: false
        }))
        (ok true)
    )
)

