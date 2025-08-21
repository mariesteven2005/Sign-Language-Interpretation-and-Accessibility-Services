;; Sign Language Interpreter Certification Contract
;; Manages interpreter registration, certification levels, and credentials

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INTERPRETER-EXISTS (err u101))
(define-constant ERR-INTERPRETER-NOT-FOUND (err u102))
(define-constant ERR-INVALID-CERTIFICATION-LEVEL (err u103))
(define-constant ERR-INVALID-SPECIALIZATION (err u104))
(define-constant ERR-CERTIFICATION-EXPIRED (err u105))
(define-constant ERR-INVALID-INPUT (err u106))

;; Data Variables
(define-data-var next-interpreter-id uint u1)

;; Data Maps
(define-map interpreters
  { interpreter-id: uint }
  {
    principal: principal,
    name: (string-ascii 100),
    email: (string-ascii 100),
    phone: (string-ascii 20),
    certification-level: uint,
    specializations: (list 10 (string-ascii 50)),
    certification-date: uint,
    expiry-date: uint,
    status: (string-ascii 20),
    created-at: uint,
    updated-at: uint
  }
)

(define-map interpreter-by-principal
  { principal: principal }
  { interpreter-id: uint }
)

(define-map certification-levels
  { level: uint }
  {
    name: (string-ascii 50),
    requirements: (string-ascii 500),
    valid-years: uint
  }
)

;; Initialize certification levels
(map-set certification-levels { level: u1 }
  {
    name: "Basic Interpreter",
    requirements: "High school diploma, basic ASL proficiency test",
    valid-years: u2
  }
)

(map-set certification-levels { level: u2 }
  {
    name: "Certified Interpreter",
    requirements: "Associate degree or equivalent, intermediate ASL certification",
    valid-years: u3
  }
)

(map-set certification-levels { level: u3 }
  {
    name: "Professional Interpreter",
    requirements: "Bachelor's degree, advanced ASL certification, 100+ hours experience",
    valid-years: u4
  }
)

(map-set certification-levels { level: u4 }
  {
    name: "Specialist Interpreter",
    requirements: "Specialized training in medical/legal/educational interpretation",
    valid-years: u4
  }
)

(map-set certification-levels { level: u5 }
  {
    name: "Master Interpreter",
    requirements: "Master's degree, 5+ years experience, mentor certification",
    valid-years: u5
  }
)

;; Public Functions

;; Register new interpreter
(define-public (register-interpreter
  (name (string-ascii 100))
  (email (string-ascii 100))
  (phone (string-ascii 20))
  (certification-level uint)
  (specializations (list 10 (string-ascii 50))))

  (let ((interpreter-id (var-get next-interpreter-id))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1)))))

    ;; Validate inputs
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len email) u0) ERR-INVALID-INPUT)
    (asserts! (and (>= certification-level u1) (<= certification-level u5)) ERR-INVALID-CERTIFICATION-LEVEL)

    ;; Check if interpreter already exists
    (asserts! (is-none (map-get? interpreter-by-principal { principal: tx-sender })) ERR-INTERPRETER-EXISTS)

    ;; Get certification validity period
    (let ((cert-info (unwrap! (map-get? certification-levels { level: certification-level }) ERR-INVALID-CERTIFICATION-LEVEL))
          (valid-years (get valid-years cert-info))
          (expiry-date (+ current-time (* valid-years u31536000)))) ;; seconds in a year

      ;; Create interpreter record
      (map-set interpreters { interpreter-id: interpreter-id }
        {
          principal: tx-sender,
          name: name,
          email: email,
          phone: phone,
          certification-level: certification-level,
          specializations: specializations,
          certification-date: current-time,
          expiry-date: expiry-date,
          status: "active",
          created-at: current-time,
          updated-at: current-time
        }
      )

      ;; Map principal to interpreter ID
      (map-set interpreter-by-principal { principal: tx-sender } { interpreter-id: interpreter-id })

      ;; Increment next ID
      (var-set next-interpreter-id (+ interpreter-id u1))

      (ok interpreter-id)
    )
  )
)

;; Update interpreter profile
(define-public (update-profile
  (name (string-ascii 100))
  (email (string-ascii 100))
  (phone (string-ascii 20))
  (specializations (list 10 (string-ascii 50))))

  (let ((interpreter-lookup (unwrap! (map-get? interpreter-by-principal { principal: tx-sender }) ERR-INTERPRETER-NOT-FOUND))
        (interpreter-id (get interpreter-id interpreter-lookup))
        (current-interpreter (unwrap! (map-get? interpreters { interpreter-id: interpreter-id }) ERR-INTERPRETER-NOT-FOUND))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1)))))

    ;; Validate inputs
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len email) u0) ERR-INVALID-INPUT)

    ;; Update interpreter record
    (map-set interpreters { interpreter-id: interpreter-id }
      (merge current-interpreter {
        name: name,
        email: email,
        phone: phone,
        specializations: specializations,
        updated-at: current-time
      })
    )

    (ok true)
  )
)

;; Renew certification
(define-public (renew-certification (new-certification-level uint))
  (let ((interpreter-lookup (unwrap! (map-get? interpreter-by-principal { principal: tx-sender }) ERR-INTERPRETER-NOT-FOUND))
        (interpreter-id (get interpreter-id interpreter-lookup))
        (current-interpreter (unwrap! (map-get? interpreters { interpreter-id: interpreter-id }) ERR-INTERPRETER-NOT-FOUND))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1)))))

    ;; Validate certification level
    (asserts! (and (>= new-certification-level u1) (<= new-certification-level u5)) ERR-INVALID-CERTIFICATION-LEVEL)

    ;; Get new certification validity period
    (let ((cert-info (unwrap! (map-get? certification-levels { level: new-certification-level }) ERR-INVALID-CERTIFICATION-LEVEL))
          (valid-years (get valid-years cert-info))
          (new-expiry-date (+ current-time (* valid-years u31536000))))

      ;; Update certification
      (map-set interpreters { interpreter-id: interpreter-id }
        (merge current-interpreter {
          certification-level: new-certification-level,
          certification-date: current-time,
          expiry-date: new-expiry-date,
          status: "active",
          updated-at: current-time
        })
      )

      (ok true)
    )
  )
)

;; Update interpreter status (admin only)
(define-public (update-status (interpreter-principal principal) (new-status (string-ascii 20)))
  (let ((interpreter-lookup (unwrap! (map-get? interpreter-by-principal { principal: interpreter-principal }) ERR-INTERPRETER-NOT-FOUND))
        (interpreter-id (get interpreter-id interpreter-lookup))
        (current-interpreter (unwrap! (map-get? interpreters { interpreter-id: interpreter-id }) ERR-INTERPRETER-NOT-FOUND))
        (current-time (unwrap-panic (get-block-info? time (- block-height u1)))))

    ;; Only contract owner can update status
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Update status
    (map-set interpreters { interpreter-id: interpreter-id }
      (merge current-interpreter {
        status: new-status,
        updated-at: current-time
      })
    )

    (ok true)
  )
)

;; Read-only Functions

;; Get interpreter by principal
(define-read-only (get-interpreter-by-principal (interpreter-principal principal))
  (match (map-get? interpreter-by-principal { principal: interpreter-principal })
    interpreter-lookup (map-get? interpreters { interpreter-id: (get interpreter-id interpreter-lookup) })
    none
  )
)

;; Get interpreter by ID
(define-read-only (get-interpreter-by-id (interpreter-id uint))
  (map-get? interpreters { interpreter-id: interpreter-id })
)

;; Check if certification is valid
(define-read-only (is-certification-valid (interpreter-principal principal))
  (match (get-interpreter-by-principal interpreter-principal)
    interpreter-data
      (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1))))
            (expiry-date (get expiry-date interpreter-data))
            (status (get status interpreter-data)))
        (and (< current-time expiry-date) (is-eq status "active"))
      )
    false
  )
)

;; Get certification level info
(define-read-only (get-certification-level-info (level uint))
  (map-get? certification-levels { level: level })
)

;; Get interpreter specializations
(define-read-only (get-interpreter-specializations (interpreter-principal principal))
  (match (get-interpreter-by-principal interpreter-principal)
    interpreter-data (some (get specializations interpreter-data))
    none
  )
)

;; Check if interpreter has specialization
(define-read-only (has-specialization (interpreter-principal principal) (specialization (string-ascii 50)))
  (match (get-interpreter-specializations interpreter-principal)
    specializations-list
      (is-some (index-of specializations-list specialization))
    false
  )
)

;; Get total registered interpreters
(define-read-only (get-total-interpreters)
  (- (var-get next-interpreter-id) u1)
)

;; Get interpreter status
(define-read-only (get-interpreter-status (interpreter-principal principal))
  (match (get-interpreter-by-principal interpreter-principal)
    interpreter-data (some (get status interpreter-data))
    none
  )
)
