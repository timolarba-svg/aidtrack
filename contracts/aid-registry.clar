;; AidTrack Aid Registry Contract
;; Manages emergency crisis registration, aid package creation, and donor tracking

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-EMERGENCY-NOT-FOUND (err u101))
(define-constant ERR-PACKAGE-NOT-FOUND (err u102))
(define-constant ERR-DONOR-NOT-FOUND (err u103))
(define-constant ERR-INVALID-PRIORITY (err u104))
(define-constant ERR-INVALID-STATUS (err u105))
(define-constant ERR-ALREADY-EXISTS (err u106))
(define-constant ERR-INSUFFICIENT-AMOUNT (err u107))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data variables
(define-data-var next-emergency-id uint u1)
(define-data-var next-package-id uint u1)
(define-data-var next-donor-id uint u1)
(define-data-var total-emergencies uint u0)
(define-data-var total-aid-packages uint u0)
(define-data-var total-registered-donors uint u0)

;; Emergency data structure
(define-map emergencies uint {
  title: (string-ascii 100),
  description: (string-ascii 500),
  priority: uint, ;; 1-5 scale (5 = most urgent)
  location: (string-ascii 50),
  status: (string-ascii 20), ;; "active", "resolved", "closed"
  registered-by: principal,
  created-at: uint,
  total-aid-needed: uint,
  total-aid-received: uint,
  affected-population: uint
})

;; Aid package data structure
(define-map aid-packages uint {
  emergency-id: uint,
  package-type: (string-ascii 30), ;; "medical", "food", "shelter", "infrastructure"
  description: (string-ascii 200),
  quantity: uint,
  estimated-value: uint,
  donor-id: uint,
  status: (string-ascii 20), ;; "pledged", "collected", "shipped", "delivered"
  created-at: uint,
  delivery-deadline: uint
})

;; Donor data structure
(define-map donors uint {
  address: principal,
  name: (string-ascii 50),
  contact-info: (string-ascii 100),
  verified: bool,
  reputation-score: uint,
  total-donations: uint,
  total-packages-donated: uint,
  registration-date: uint
})

;; Donor lookup by address
(define-map donor-by-address principal uint)

;; Emergency requirements tracking
(define-map emergency-requirements {emergency-id: uint, requirement-type: (string-ascii 30)} {
  quantity-needed: uint,
  quantity-fulfilled: uint,
  priority: uint
})

;; Aid package categories and their priorities
(define-map aid-categories (string-ascii 30) {
  base-priority: uint,
  description: (string-ascii 100)
})

;; Initialize aid categories
(map-set aid-categories "medical" {
  base-priority: u5,
  description: "Medical supplies, equipment, and medications"
})

(map-set aid-categories "food" {
  base-priority: u4,
  description: "Food supplies, water, and nutrition"
})

(map-set aid-categories "shelter" {
  base-priority: u3,
  description: "Shelter materials, clothing, and bedding"
})

(map-set aid-categories "infrastructure" {
  base-priority: u2,
  description: "Equipment for infrastructure repair and support"
})

;; Register a new emergency situation
(define-public (register-emergency 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (priority uint)
  (location (string-ascii 50))
  (affected-population uint))
  (let ((emergency-id (var-get next-emergency-id)))
    ;; Validate priority (1-5 scale)
    (asserts! (and (>= priority u1) (<= priority u5)) ERR-INVALID-PRIORITY)
    
    ;; Create emergency record
    (map-set emergencies emergency-id {
      title: title,
      description: description,
      priority: priority,
      location: location,
      status: "active",
      registered-by: tx-sender,
      created-at: stacks-block-height,
      total-aid-needed: u0,
      total-aid-received: u0,
      affected-population: affected-population
    })
    
    ;; Update counters
    (var-set next-emergency-id (+ emergency-id u1))
    (var-set total-emergencies (+ (var-get total-emergencies) u1))
    
    (ok emergency-id)))

;; Register a new donor
(define-public (register-donor 
  (name (string-ascii 50))
  (contact-info (string-ascii 100)))
  (let ((donor-id (var-get next-donor-id)))
    ;; Check if donor already registered
    (asserts! (is-none (map-get? donor-by-address tx-sender)) ERR-ALREADY-EXISTS)
    
    ;; Create donor record
    (map-set donors donor-id {
      address: tx-sender,
      name: name,
      contact-info: contact-info,
      verified: false,
      reputation-score: u100, ;; Starting score
      total-donations: u0,
      total-packages-donated: u0,
      registration-date: stacks-block-height
    })
    
    ;; Map address to donor ID
    (map-set donor-by-address tx-sender donor-id)
    
    ;; Update counters
    (var-set next-donor-id (+ donor-id u1))
    (var-set total-registered-donors (+ (var-get total-registered-donors) u1))
    
    (ok donor-id)))

;; Create an aid package
(define-public (create-aid-package 
  (emergency-id uint)
  (package-type (string-ascii 30))
  (description (string-ascii 200))
  (quantity uint)
  (estimated-value uint)
  (delivery-deadline uint))
  (let ((package-id (var-get next-package-id))
        (donor-address tx-sender)
        (maybe-donor-id (map-get? donor-by-address donor-address))
        (maybe-emergency (map-get? emergencies emergency-id)))
    
    ;; Validate emergency exists
    (asserts! (is-some maybe-emergency) ERR-EMERGENCY-NOT-FOUND)
    
    ;; Validate donor exists
    (asserts! (is-some maybe-donor-id) ERR-DONOR-NOT-FOUND)
    
    ;; Validate quantity
    (asserts! (> quantity u0) ERR-INSUFFICIENT-AMOUNT)
    
    (let ((donor-id (unwrap-panic maybe-donor-id)))
      ;; Create aid package
      (map-set aid-packages package-id {
        emergency-id: emergency-id,
        package-type: package-type,
        description: description,
        quantity: quantity,
        estimated-value: estimated-value,
        donor-id: donor-id,
        status: "pledged",
        created-at: stacks-block-height,
        delivery-deadline: delivery-deadline
      })
      
      ;; Update donor statistics
      (match (map-get? donors donor-id)
        donor-data (map-set donors donor-id (merge donor-data {
          total-donations: (+ (get total-donations donor-data) estimated-value),
          total-packages-donated: (+ (get total-packages-donated donor-data) u1)
        }))
        false)
      
      ;; Update emergency aid received
      (match (map-get? emergencies emergency-id)
        emergency-data (map-set emergencies emergency-id (merge emergency-data {
          total-aid-received: (+ (get total-aid-received emergency-data) estimated-value)
        }))
        false)
      
      ;; Update counters
      (var-set next-package-id (+ package-id u1))
      (var-set total-aid-packages (+ (var-get total-aid-packages) u1))
      
      (ok package-id))))

;; Update aid package status
(define-public (update-package-status 
  (package-id uint)
  (new-status (string-ascii 20)))
  (let ((maybe-package (map-get? aid-packages package-id)))
    ;; Validate package exists
    (asserts! (is-some maybe-package) ERR-PACKAGE-NOT-FOUND)
    
    ;; Validate status
    (asserts! (or (is-eq new-status "pledged")
                  (is-eq new-status "collected")
                  (is-eq new-status "shipped")
                  (is-eq new-status "delivered")) ERR-INVALID-STATUS)
    
    (let ((package-data (unwrap-panic maybe-package)))
      ;; Update package status
      (map-set aid-packages package-id (merge package-data {
        status: new-status
      }))
      
      (ok true))))

;; Update emergency status
(define-public (update-emergency-status 
  (emergency-id uint)
  (new-status (string-ascii 20)))
  (let ((maybe-emergency (map-get? emergencies emergency-id)))
    ;; Validate emergency exists
    (asserts! (is-some maybe-emergency) ERR-EMERGENCY-NOT-FOUND)
    
    ;; Validate status
    (asserts! (or (is-eq new-status "active")
                  (is-eq new-status "resolved")
                  (is-eq new-status "closed")) ERR-INVALID-STATUS)
    
    (let ((emergency-data (unwrap-panic maybe-emergency)))
      ;; Only emergency creator or contract owner can update status
      (asserts! (or (is-eq tx-sender (get registered-by emergency-data))
                    (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
      
      ;; Update emergency status
      (map-set emergencies emergency-id (merge emergency-data {
        status: new-status
      }))
      
      (ok true))))

;; Verify donor (admin only)
(define-public (verify-donor (donor-id uint))
  (let ((maybe-donor (map-get? donors donor-id)))
    ;; Only contract owner can verify donors
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    ;; Validate donor exists
    (asserts! (is-some maybe-donor) ERR-DONOR-NOT-FOUND)
    
    (let ((donor-data (unwrap-panic maybe-donor)))
      ;; Update donor verification status
      (map-set donors donor-id (merge donor-data {
        verified: true,
        reputation-score: (+ (get reputation-score donor-data) u50)
      }))
      
      (ok true))))

;; Add emergency requirement
(define-public (add-emergency-requirement 
  (emergency-id uint)
  (requirement-type (string-ascii 30))
  (quantity-needed uint)
  (priority uint))
  (let ((maybe-emergency (map-get? emergencies emergency-id)))
    ;; Validate emergency exists
    (asserts! (is-some maybe-emergency) ERR-EMERGENCY-NOT-FOUND)
    
    ;; Validate priority
    (asserts! (and (>= priority u1) (<= priority u5)) ERR-INVALID-PRIORITY)
    
    ;; Create or update requirement
    (map-set emergency-requirements {emergency-id: emergency-id, requirement-type: requirement-type} {
      quantity-needed: quantity-needed,
      quantity-fulfilled: u0,
      priority: priority
    })
    
    (ok true)))

;; Read-only functions

;; Get emergency details
(define-read-only (get-emergency (emergency-id uint))
  (map-get? emergencies emergency-id))

;; Get aid package details
(define-read-only (get-aid-package (package-id uint))
  (map-get? aid-packages package-id))

;; Get donor details
(define-read-only (get-donor (donor-id uint))
  (map-get? donors donor-id))

;; Get donor by address
(define-read-only (get-donor-by-address (donor-address principal))
  (match (map-get? donor-by-address donor-address)
    donor-id (map-get? donors donor-id)
    none))

;; Get emergency requirement
(define-read-only (get-emergency-requirement (emergency-id uint) (requirement-type (string-ascii 30)))
  (map-get? emergency-requirements {emergency-id: emergency-id, requirement-type: requirement-type}))

;; Get aid category info
(define-read-only (get-aid-category (category (string-ascii 30)))
  (map-get? aid-categories category))

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-emergencies: (var-get total-emergencies),
    total-aid-packages: (var-get total-aid-packages),
    total-registered-donors: (var-get total-registered-donors),
    next-emergency-id: (var-get next-emergency-id),
    next-package-id: (var-get next-package-id),
    next-donor-id: (var-get next-donor-id)
  })

;; Check if donor is verified
(define-read-only (is-donor-verified (donor-address principal))
  (match (get-donor-by-address donor-address)
    donor-data (get verified donor-data)
    false))

;; Get emergency priority level
(define-read-only (get-emergency-priority (emergency-id uint))
  (match (map-get? emergencies emergency-id)
    emergency-data (some (get priority emergency-data))
    none))