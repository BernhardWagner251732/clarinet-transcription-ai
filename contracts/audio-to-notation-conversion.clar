;; Audio-to-Notation Conversion Smart Contract
;; AI-powered clarinet transcription system with deep learning model integration
;; Manages recording uploads, notation generation, and confidence scoring

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-recording (err u103))
(define-constant err-processing-failed (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-invalid-confidence (err u106))
(define-constant err-invalid-format (err u107))

;; Minimum confidence score threshold (0-100)
(define-constant min-confidence-threshold u75)

;; Data Variables
(define-data-var recording-counter uint u0)
(define-data-var model-version uint u1)
(define-data-var total-recordings-processed uint u0)
(define-data-var total-successful-transcriptions uint u0)

;; Recording data structure
(define-map recordings
  { recording-id: uint }
  {
    owner: principal,
    audio-hash: (string-ascii 64),
    duration-seconds: uint,
    upload-timestamp: uint,
    processing-status: (string-ascii 20),
    sample-rate: uint,
    bit-depth: uint
  }
)

;; Transcription output structure
(define-map transcriptions
  { recording-id: uint }
  {
    notation-hash: (string-ascii 64),
    musicxml-hash: (string-ascii 64),
    midi-hash: (string-ascii 64),
    pdf-hash: (string-ascii 64),
    overall-confidence: uint,
    note-count: uint,
    transcription-timestamp: uint,
    model-version-used: uint
  }
)

;; Advanced technique detection
(define-map detected-techniques
  { recording-id: uint, technique-id: uint }
  {
    technique-name: (string-ascii 50),
    start-measure: uint,
    end-measure: uint,
    confidence-score: uint,
    detection-timestamp: uint
  }
)

;; Individual note analysis
(define-map note-analysis
  { recording-id: uint, note-id: uint }
  {
    pitch: (string-ascii 10),
    duration-ms: uint,
    start-time-ms: uint,
    confidence: uint,
    dynamic-level: (string-ascii 10),
    articulation: (string-ascii 20)
  }
)

;; Model performance metrics
(define-map model-metrics
  { version: uint }
  {
    accuracy-rate: uint,
    training-recordings: uint,
    deployment-timestamp: uint,
    avg-processing-time-ms: uint
  }
)

;; Public Functions

;; Upload a new recording for transcription
(define-public (upload-recording (audio-hash (string-ascii 64)) (duration uint) (sample-rate uint) (bit-depth uint))
  (let
    (
      (recording-id (+ (var-get recording-counter) u1))
      (timestamp stacks-block-height)
    )
    (asserts! (> duration u0) err-invalid-recording)
    (asserts! (>= sample-rate u44100) err-invalid-recording)
    (asserts! (or (is-eq bit-depth u16) (is-eq bit-depth u24)) err-invalid-recording)
    
    (map-set recordings
      { recording-id: recording-id }
      {
        owner: tx-sender,
        audio-hash: audio-hash,
        duration-seconds: duration,
        upload-timestamp: timestamp,
        processing-status: "pending",
        sample-rate: sample-rate,
        bit-depth: bit-depth
      }
    )
    (var-set recording-counter recording-id)
    (ok recording-id)
  )
)

;; Process recording and generate transcription
(define-public (process-transcription 
    (recording-id uint)
    (notation-hash (string-ascii 64))
    (musicxml-hash (string-ascii 64))
    (midi-hash (string-ascii 64))
    (pdf-hash (string-ascii 64))
    (overall-confidence uint)
    (note-count uint)
  )
  (let
    (
      (recording (unwrap! (map-get? recordings { recording-id: recording-id }) err-not-found))
      (timestamp stacks-block-height)
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= overall-confidence u100) err-invalid-confidence)
    (asserts! (> note-count u0) err-processing-failed)
    
    (map-set recordings
      { recording-id: recording-id }
      (merge recording { processing-status: "completed" })
    )
    
    (map-set transcriptions
      { recording-id: recording-id }
      {
        notation-hash: notation-hash,
        musicxml-hash: musicxml-hash,
        midi-hash: midi-hash,
        pdf-hash: pdf-hash,
        overall-confidence: overall-confidence,
        note-count: note-count,
        transcription-timestamp: timestamp,
        model-version-used: (var-get model-version)
      }
    )
    
    (var-set total-recordings-processed (+ (var-get total-recordings-processed) u1))
    (if (>= overall-confidence min-confidence-threshold)
      (var-set total-successful-transcriptions (+ (var-get total-successful-transcriptions) u1))
      true
    )
    
    (ok true)
  )
)

;; Record detected advanced techniques
(define-public (record-technique 
    (recording-id uint)
    (technique-id uint)
    (technique-name (string-ascii 50))
    (start-measure uint)
    (end-measure uint)
    (confidence uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= confidence u100) err-invalid-confidence)
    (asserts! (<= start-measure end-measure) err-processing-failed)
    
    (map-set detected-techniques
      { recording-id: recording-id, technique-id: technique-id }
      {
        technique-name: technique-name,
        start-measure: start-measure,
        end-measure: end-measure,
        confidence-score: confidence,
        detection-timestamp: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Record individual note analysis
(define-public (record-note-analysis
    (recording-id uint)
    (note-id uint)
    (pitch (string-ascii 10))
    (duration-ms uint)
    (start-time-ms uint)
    (confidence uint)
    (dynamic-level (string-ascii 10))
    (articulation (string-ascii 20))
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= confidence u100) err-invalid-confidence)
    
    (map-set note-analysis
      { recording-id: recording-id, note-id: note-id }
      {
        pitch: pitch,
        duration-ms: duration-ms,
        start-time-ms: start-time-ms,
        confidence: confidence,
        dynamic-level: dynamic-level,
        articulation: articulation
      }
    )
    (ok true)
  )
)

;; Update model version and metrics
(define-public (update-model-version 
    (new-version uint)
    (accuracy uint)
    (training-count uint)
    (avg-processing-time uint)
  )
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= accuracy u100) err-invalid-confidence)
    
    (var-set model-version new-version)
    (map-set model-metrics
      { version: new-version }
      {
        accuracy-rate: accuracy,
        training-recordings: training-count,
        deployment-timestamp: stacks-block-height,
        avg-processing-time-ms: avg-processing-time
      }
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get recording details
(define-read-only (get-recording (recording-id uint))
  (ok (map-get? recordings { recording-id: recording-id }))
)

;; Get transcription details
(define-read-only (get-transcription (recording-id uint))
  (ok (map-get? transcriptions { recording-id: recording-id }))
)

;; Get detected technique
(define-read-only (get-technique (recording-id uint) (technique-id uint))
  (ok (map-get? detected-techniques { recording-id: recording-id, technique-id: technique-id }))
)

;; Get note analysis
(define-read-only (get-note-analysis (recording-id uint) (note-id uint))
  (ok (map-get? note-analysis { recording-id: recording-id, note-id: note-id }))
)

;; Get model metrics
(define-read-only (get-model-metrics (version uint))
  (ok (map-get? model-metrics { version: version }))
)

;; Get current model version
(define-read-only (get-current-model-version)
  (ok (var-get model-version))
)

;; Get total statistics
(define-read-only (get-statistics)
  (ok {
    total-recordings: (var-get recording-counter),
    processed-recordings: (var-get total-recordings-processed),
    successful-transcriptions: (var-get total-successful-transcriptions),
    current-model-version: (var-get model-version)
  })
)

;; Check if recording belongs to user
(define-read-only (is-recording-owner (recording-id uint) (user principal))
  (match (map-get? recordings { recording-id: recording-id })
    recording (ok (is-eq (get owner recording) user))
    (ok false)
  )
)
