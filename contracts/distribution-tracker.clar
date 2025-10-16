;; AidTrack Distribution Tracker Contract
;; Manages aid shipment tracking, distribution points, and delivery verification

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-SHIPMENT-NOT-FOUND (err u201))
(define-constant ERR-DISTRIBUTION-POINT-NOT-FOUND (err u202))
(define-constant ERR-BENEFICIARY-NOT-FOUND (err u203))
(define-constant ERR-INVALID-STATUS (err u204))
(define-constant ERR-ALREADY-EXISTS (err u205))
(define-constant ERR-INVALID-COORDINATES (err u206))
(define-constant ERR-DELIVERY-NOT-CONFIRMED (err u207))
(define-constant ERR-INSUFFICIENT-CAPACITY (err u208))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data variables
(define-data-var next-shipment-id uint u1)
(define-data-var next-distribution-point-id uint u1)
(define-data-var next-beneficiary-id uint u1)
(define-data-var total-shipments uint u0)
(define-data-var total-distribution-points uint u0)
(define-data-var total-beneficiaries uint u0)
(define-data-var total-aid-delivered uint u0)

;; Shipment tracking data structure
(define-map shipments uint {
  package-id: uint,
  origin-point: uint,
  destination-point: uint,
  status: (string-ascii 20), ;; "prepared", "in-transit", "arrived", "distributed", "delayed"
  current-location: (string-ascii 100),
  estimated-arrival: uint,
  actual-arrival: (optional uint),
  carrier-info: (string-ascii 100),
  tracking-number: (string-ascii 50),
  created-at: uint,
  last-updated: uint
})

;; Distribution point data structure
(define-map distribution-points uint {
  name: (string-ascii 50),
  location: (string-ascii 100),
  coordinates: {latitude: int, longitude: int},
  capacity: uint,
  current-inventory: uint,
  manager: principal,
  status: (string-ascii 20), ;; "active", "inactive", "full", "emergency"
  contact-info: (string-ascii 100),
  operating-hours: (string-ascii 50),
  created-at: uint
})

;; Beneficiary data structure
(define-map beneficiaries uint {
  name: (string-ascii 50),
  identification: (string-ascii 30),
  emergency-id: uint,
  distribution-point-id: uint,
  needs-assessment: (string-ascii 200),
  priority-level: uint, ;; 1-5 scale
  registered-by: principal,
  verified: bool,
  total-aid-received: uint,
  registration-date: uint
})

;; Delivery confirmation data structure
(define-map delivery-confirmations {shipment-id: uint, beneficiary-id: uint} {
  quantity-received: uint,
  condition: (string-ascii 20), ;; "excellent", "good", "damaged", "unusable"
  confirmation-method: (string-ascii 30), ;; "signature", "photo", "biometric", "witness"
  confirmed-by: principal,
  confirmation-time: uint,
  notes: (string-ascii 200)
})

;; Distribution reports
(define-map distribution-reports {point-id: uint, report-date: uint} {
  total-packages-received: uint,
  total-packages-distributed: uint,
  total-beneficiaries-served: uint,
  reported-by: principal,
  summary: (string-ascii 300),
  created-at: uint
})

;; Shipment route tracking
(define-map route-checkpoints {shipment-id: uint, checkpoint-index: uint} {
  location: (string-ascii 100),
  timestamp: uint,
  status: (string-ascii 20),
  notes: (string-ascii 100)
})

;; Create a new shipment
(define-public (create-shipment 
  (package-id uint)
  (origin-point uint)
  (destination-point uint)
  (carrier-info (string-ascii 100))
  (tracking-number (string-ascii 50))
  (estimated-arrival uint))
  (let ((shipment-id (var-get next-shipment-id)))
    ;; Validate distribution points exist
    (asserts! (is-some (map-get? distribution-points origin-point)) ERR-DISTRIBUTION-POINT-NOT-FOUND)
    (asserts! (is-some (map-get? distribution-points destination-point)) ERR-DISTRIBUTION-POINT-NOT-FOUND)
    
    ;; Create shipment record
    (map-set shipments shipment-id {
      package-id: package-id,
      origin-point: origin-point,
      destination-point: destination-point,
      status: "prepared",
      current-location: "Origin warehouse",
      estimated-arrival: estimated-arrival,
      actual-arrival: none,
      carrier-info: carrier-info,
      tracking-number: tracking-number,
      created-at: stacks-block-height,
      last-updated: stacks-block-height
    })
    
    ;; Update counters
    (var-set next-shipment-id (+ shipment-id u1))
    (var-set total-shipments (+ (var-get total-shipments) u1))
    
    (ok shipment-id)))

;; Register a distribution point
(define-public (register-distribution-point 
  (name (string-ascii 50))
  (location (string-ascii 100))
  (latitude int)
  (longitude int)
  (capacity uint)
  (contact-info (string-ascii 100))
  (operating-hours (string-ascii 50)))
  (let ((point-id (var-get next-distribution-point-id)))
    ;; Validate coordinates (basic range check)
    (asserts! (and (>= latitude -90000000) (<= latitude 90000000)) ERR-INVALID-COORDINATES)
    (asserts! (and (>= longitude -180000000) (<= longitude 180000000)) ERR-INVALID-COORDINATES)
    
    ;; Create distribution point
    (map-set distribution-points point-id {
      name: name,
      location: location,
      coordinates: {latitude: latitude, longitude: longitude},
      capacity: capacity,
      current-inventory: u0,
      manager: tx-sender,
      status: "active",
      contact-info: contact-info,
      operating-hours: operating-hours,
      created-at: stacks-block-height
    })
    
    ;; Update counters
    (var-set next-distribution-point-id (+ point-id u1))
    (var-set total-distribution-points (+ (var-get total-distribution-points) u1))
    
    (ok point-id)))

;; Register a beneficiary
(define-public (register-beneficiary 
  (name (string-ascii 50))
  (identification (string-ascii 30))
  (emergency-id uint)
  (distribution-point-id uint)
  (needs-assessment (string-ascii 200))
  (priority-level uint))
  (let ((beneficiary-id (var-get next-beneficiary-id)))
    ;; Validate distribution point exists
    (asserts! (is-some (map-get? distribution-points distribution-point-id)) ERR-DISTRIBUTION-POINT-NOT-FOUND)
    
    ;; Validate priority level
    (asserts! (and (>= priority-level u1) (<= priority-level u5)) ERR-INVALID-STATUS)
    
    ;; Create beneficiary record
    (map-set beneficiaries beneficiary-id {
      name: name,
      identification: identification,
      emergency-id: emergency-id,
      distribution-point-id: distribution-point-id,
      needs-assessment: needs-assessment,
      priority-level: priority-level,
      registered-by: tx-sender,
      verified: false,
      total-aid-received: u0,
      registration-date: stacks-block-height
    })
    
    ;; Update counters
    (var-set next-beneficiary-id (+ beneficiary-id u1))
    (var-set total-beneficiaries (+ (var-get total-beneficiaries) u1))
    
    (ok beneficiary-id)))

;; Update shipment status and location
(define-public (update-shipment-status 
  (shipment-id uint)
  (new-status (string-ascii 20))
  (current-location (string-ascii 100)))
  (let ((maybe-shipment (map-get? shipments shipment-id)))
    ;; Validate shipment exists
    (asserts! (is-some maybe-shipment) ERR-SHIPMENT-NOT-FOUND)
    
    ;; Validate status
    (asserts! (or (is-eq new-status "prepared")
                  (is-eq new-status "in-transit")
                  (is-eq new-status "arrived")
                  (is-eq new-status "distributed")
                  (is-eq new-status "delayed")) ERR-INVALID-STATUS)
    
    (let ((shipment-data (unwrap-panic maybe-shipment)))
      ;; Update shipment
      (map-set shipments shipment-id (merge shipment-data {
        status: new-status,
        current-location: current-location,
        last-updated: stacks-block-height,
        actual-arrival: (if (is-eq new-status "arrived") (some stacks-block-height) (get actual-arrival shipment-data))
      }))
      
      ;; Add route checkpoint
      (try! (add-route-checkpoint shipment-id current-location new-status ""))
      
      (ok true))))

;; Add route checkpoint
(define-public (add-route-checkpoint 
  (shipment-id uint)
  (location (string-ascii 100))
  (status (string-ascii 20))
  (notes (string-ascii 100)))
  (let ((maybe-shipment (map-get? shipments shipment-id)))
    ;; Validate shipment exists
    (asserts! (is-some maybe-shipment) ERR-SHIPMENT-NOT-FOUND)
    
    ;; Find next checkpoint index (simplified - using block height as index)
    (let ((checkpoint-index stacks-block-height))
      (map-set route-checkpoints {shipment-id: shipment-id, checkpoint-index: checkpoint-index} {
        location: location,
        timestamp: stacks-block-height,
        status: status,
        notes: notes
      })
      
      (ok checkpoint-index))))

;; Confirm delivery to beneficiary
(define-public (confirm-delivery 
  (shipment-id uint)
  (beneficiary-id uint)
  (quantity-received uint)
  (condition (string-ascii 20))
  (confirmation-method (string-ascii 30))
  (notes (string-ascii 200)))
  (let ((maybe-shipment (map-get? shipments shipment-id))
        (maybe-beneficiary (map-get? beneficiaries beneficiary-id)))
    
    ;; Validate shipment and beneficiary exist
    (asserts! (is-some maybe-shipment) ERR-SHIPMENT-NOT-FOUND)
    (asserts! (is-some maybe-beneficiary) ERR-BENEFICIARY-NOT-FOUND)
    
    ;; Validate condition
    (asserts! (or (is-eq condition "excellent")
                  (is-eq condition "good")
                  (is-eq condition "damaged")
                  (is-eq condition "unusable")) ERR-INVALID-STATUS)
    
    ;; Create delivery confirmation
    (map-set delivery-confirmations {shipment-id: shipment-id, beneficiary-id: beneficiary-id} {
      quantity-received: quantity-received,
      condition: condition,
      confirmation-method: confirmation-method,
      confirmed-by: tx-sender,
      confirmation-time: stacks-block-height,
      notes: notes
    })
    
    ;; Update beneficiary aid received
    (let ((beneficiary-data (unwrap-panic maybe-beneficiary)))
      (map-set beneficiaries beneficiary-id (merge beneficiary-data {
        total-aid-received: (+ (get total-aid-received beneficiary-data) quantity-received)
      })))
    
    ;; Update total aid delivered
    (var-set total-aid-delivered (+ (var-get total-aid-delivered) quantity-received))
    
    (ok true)))

;; Create distribution report
(define-public (create-distribution-report 
  (point-id uint)
  (packages-received uint)
  (packages-distributed uint)
  (beneficiaries-served uint)
  (summary (string-ascii 300)))
  (let ((maybe-point (map-get? distribution-points point-id)))
    ;; Validate distribution point exists
    (asserts! (is-some maybe-point) ERR-DISTRIBUTION-POINT-NOT-FOUND)
    
    (let ((point-data (unwrap-panic maybe-point))
          (report-date stacks-block-height))
      ;; Only point manager can create reports
      (asserts! (is-eq tx-sender (get manager point-data)) ERR-NOT-AUTHORIZED)
      
      ;; Create distribution report
      (map-set distribution-reports {point-id: point-id, report-date: report-date} {
        total-packages-received: packages-received,
        total-packages-distributed: packages-distributed,
        total-beneficiaries-served: beneficiaries-served,
        reported-by: tx-sender,
        summary: summary,
        created-at: stacks-block-height
      })
      
      (ok report-date))))

;; Update distribution point inventory
(define-public (update-inventory 
  (point-id uint)
  (new-inventory uint))
  (let ((maybe-point (map-get? distribution-points point-id)))
    ;; Validate distribution point exists
    (asserts! (is-some maybe-point) ERR-DISTRIBUTION-POINT-NOT-FOUND)
    
    (let ((point-data (unwrap-panic maybe-point)))
      ;; Only point manager can update inventory
      (asserts! (is-eq tx-sender (get manager point-data)) ERR-NOT-AUTHORIZED)
      
      ;; Check capacity
      (asserts! (<= new-inventory (get capacity point-data)) ERR-INSUFFICIENT-CAPACITY)
      
      ;; Update inventory and status
      (let ((new-status (if (>= new-inventory (get capacity point-data)) "full" "active")))
        (map-set distribution-points point-id (merge point-data {
          current-inventory: new-inventory,
          status: new-status
        }))
        
        (ok true)))))

;; Verify beneficiary (admin only)
(define-public (verify-beneficiary (beneficiary-id uint))
  (let ((maybe-beneficiary (map-get? beneficiaries beneficiary-id)))
    ;; Only contract owner can verify beneficiaries
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    
    ;; Validate beneficiary exists
    (asserts! (is-some maybe-beneficiary) ERR-BENEFICIARY-NOT-FOUND)
    
    (let ((beneficiary-data (unwrap-panic maybe-beneficiary)))
      ;; Update beneficiary verification status
      (map-set beneficiaries beneficiary-id (merge beneficiary-data {
        verified: true
      }))
      
      (ok true))))

;; Read-only functions

;; Get shipment details
(define-read-only (get-shipment (shipment-id uint))
  (map-get? shipments shipment-id))

;; Get distribution point details
(define-read-only (get-distribution-point (point-id uint))
  (map-get? distribution-points point-id))

;; Get beneficiary details
(define-read-only (get-beneficiary (beneficiary-id uint))
  (map-get? beneficiaries beneficiary-id))

;; Get delivery confirmation
(define-read-only (get-delivery-confirmation (shipment-id uint) (beneficiary-id uint))
  (map-get? delivery-confirmations {shipment-id: shipment-id, beneficiary-id: beneficiary-id}))

;; Get distribution report
(define-read-only (get-distribution-report (point-id uint) (report-date uint))
  (map-get? distribution-reports {point-id: point-id, report-date: report-date}))

;; Get route checkpoint
(define-read-only (get-route-checkpoint (shipment-id uint) (checkpoint-index uint))
  (map-get? route-checkpoints {shipment-id: shipment-id, checkpoint-index: checkpoint-index}))

;; Get system statistics
(define-read-only (get-system-stats)
  {
    total-shipments: (var-get total-shipments),
    total-distribution-points: (var-get total-distribution-points),
    total-beneficiaries: (var-get total-beneficiaries),
    total-aid-delivered: (var-get total-aid-delivered),
    next-shipment-id: (var-get next-shipment-id),
    next-distribution-point-id: (var-get next-distribution-point-id),
    next-beneficiary-id: (var-get next-beneficiary-id)
  })

;; Check if beneficiary is verified
(define-read-only (is-beneficiary-verified (beneficiary-id uint))
  (match (map-get? beneficiaries beneficiary-id)
    beneficiary-data (get verified beneficiary-data)
    false))

;; Get distribution point capacity status
(define-read-only (get-point-capacity-status (point-id uint))
  (match (map-get? distribution-points point-id)
    point-data (some {
      capacity: (get capacity point-data),
      current-inventory: (get current-inventory point-data),
      utilization-rate: (/ (* (get current-inventory point-data) u100) (get capacity point-data)),
      status: (get status point-data)
    })
    none))

;; Get shipment tracking summary
(define-read-only (get-shipment-summary (shipment-id uint))
  (match (map-get? shipments shipment-id)
    shipment-data (some {
      package-id: (get package-id shipment-data),
      status: (get status shipment-data),
      current-location: (get current-location shipment-data),
      progress: (if (is-eq (get status shipment-data) "distributed") "100%" 
                (if (is-eq (get status shipment-data) "arrived") "90%"
                (if (is-eq (get status shipment-data) "in-transit") "50%" "10%"))),
      estimated-arrival: (get estimated-arrival shipment-data),
      actual-arrival: (get actual-arrival shipment-data)
    })
    none))
