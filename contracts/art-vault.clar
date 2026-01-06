;; ArtVault: On-Chain Digital Art Museum - NFT-backed exhibitions
;; No cross-contract calls, no traits. Self-contained NFT + exhibitions.

(define-constant CONTRACT-NAME "ArtVault")
(define-constant CONTRACT-VERSION u1)

;; ------------------------------
;; Error codes
;; ------------------------------
(define-constant ERR-NOT-OWNER u100)
(define-constant ERR-NOT-CURATOR u101)
(define-constant ERR-NOT-FOUND u102)
(define-constant ERR-ALREADY-EXISTS u103)
(define-constant ERR-INVALID-ARG u104)
(define-constant ERR-NOT-MEMBER u105)
(define-constant ERR-IN-MEMBER u106)
(define-constant ERR-HAS-MEMBERSHIPS u107)

;; ------------------------------
(define-data-var next-token-id uint u1)
(define-data-var next-exhibit-id uint u1)

;; ------------------------------
;; Data maps
;; ------------------------------
(define-map token-owners
  { id: uint }
  { owner: principal })

(define-map token-uris
  { id: uint }
  { uri: (string-utf8 256), name: (string-utf8 64) })

(define-map token-membership-count
  { id: uint }
  { count: uint })

(define-map exhibitions
  { id: uint }
  { title: (string-utf8 64),
    curator: principal,
    status: uint,                ;; 0=planned,1=live,2=archived
    start-height: uint,
    end-height: uint,
    note: (string-utf8 128),
    member-count: uint })

(define-map exhibit-membership
  { exhibit-id: uint, token-id: uint }
  { present: bool })

;; ------------------------------
;; Helpers (read-only)
;; ------------------------------
(define-read-only (contract-name) CONTRACT-NAME)
(define-read-only (contract-version) CONTRACT-VERSION)

(define-read-only (token-exists? (token-id uint))
  (is-some (map-get? token-owners { id: token-id })))

(define-read-only (exhibit-exists? (exhibit-id uint))
  (is-some (map-get? exhibitions { id: exhibit-id })))

(define-read-only (get-owner (token-id uint))
  (match (map-get? token-owners { id: token-id })
    entry (some (get owner entry))
    none))

(define-read-only (get-token-uri (token-id uint))
  (match (map-get? token-uris { id: token-id })
    entry (some (get uri entry))
    none))

(define-read-only (get-token-name (token-id uint))
  (match (map-get? token-uris { id: token-id })
    entry (some (get name entry))
    none))

(define-read-only (get-exhibition (exhibit-id uint))
  (map-get? exhibitions { id: exhibit-id }))

(define-read-only (is-member (exhibit-id uint) (token-id uint))
  (match (map-get? exhibit-membership { exhibit-id: exhibit-id, token-id: token-id })
    entry (get present entry)
    false))

(define-read-only (count-members (exhibit-id uint))
  (match (map-get? exhibitions { id: exhibit-id })
    ex (get member-count ex)
    u0))

(define-read-only (count-token-memberships (token-id uint))
  (match (map-get? token-membership-count { id: token-id })
    row (get count row)
    u0))

(define-read-only (next-token) (var-get next-token-id))
(define-read-only (next-exhibit) (var-get next-exhibit-id))

(define-read-only (valid-status? (status uint))
  (or (or (is-eq status u0) (is-eq status u1)) (is-eq status u2)))

(define-read-only (is-owner? (who principal) (token-id uint))
  (match (map-get? token-owners { id: token-id })
    entry (is-eq who (get owner entry))
    false))

(define-read-only (is-curator? (who principal) (exhibit-id uint))
  (match (map-get? exhibitions { id: exhibit-id })
    ex (is-eq who (get curator ex))
    false))

;; ------------------------------
;; Private helpers (state updates)
;; ------------------------------
(define-private (incr-exhibit-member-count (exhibit-id uint))
  (match (map-get? exhibitions { id: exhibit-id })
    ex (begin
         (map-set exhibitions { id: exhibit-id }
           { title: (get title ex),
             curator: (get curator ex),
             status: (get status ex),
             start-height: (get start-height ex),
             end-height: (get end-height ex),
             note: (get note ex),
             member-count: (+ u1 (get member-count ex)) })
         true)
    false))

(define-private (decr-exhibit-member-count (exhibit-id uint))
  (match (map-get? exhibitions { id: exhibit-id })
    ex (begin
         (let ((mc (get member-count ex)))
           (if (> mc u0)
               (begin
                 (map-set exhibitions { id: exhibit-id }
                   { title: (get title ex),
                     curator: (get curator ex),
                     status: (get status ex),
                     start-height: (get start-height ex),
                     end-height: (get end-height ex),
                     note: (get note ex),
                     member-count: (- mc u1) })
                 true)
               false)) )
    false))

(define-private (incr-token-membership (token-id uint))
  (match (map-get? token-membership-count { id: token-id })
    row (begin
          (map-set token-membership-count { id: token-id } { count: (+ u1 (get count row)) })
          true)
    (begin
      (map-set token-membership-count { id: token-id } { count: u1 })
      true)))

(define-private (decr-token-membership (token-id uint))
  (match (map-get? token-membership-count { id: token-id })
    row (let ((c (get count row)))
          (if (> c u0)
              (begin
                (map-set token-membership-count { id: token-id } { count: (- c u1) })
                true)
              false))
    false))

;; ------------------------------
;; Public functions - NFT operations
;; ------------------------------
(define-public (mint (recipient principal) (uri (string-utf8 256)) (name (string-utf8 64)))
  (let ((token-id (var-get next-token-id)))
    (begin
      (map-set token-owners { id: token-id } { owner: recipient })
      (map-set token-uris { id: token-id } { uri: uri, name: name })
      (map-set token-membership-count { id: token-id } { count: u0 })
      (var-set next-token-id (+ token-id u1))
      (ok token-id))))

(define-public (transfer (token-id uint) (to principal))
  (begin
    (if (not (token-exists? token-id))
        (err ERR-NOT-FOUND)
        (if (not (is-owner? tx-sender token-id))
            (err ERR-NOT-OWNER)
            (begin
              (map-set token-owners { id: token-id } { owner: to })
              (ok true))))))

(define-public (burn (token-id uint))
  (begin
    (if (not (token-exists? token-id))
        (err ERR-NOT-FOUND)
        (if (not (is-owner? tx-sender token-id))
            (err ERR-NOT-OWNER)
            (if (> (count-token-memberships token-id) u0)
                (err ERR-HAS-MEMBERSHIPS)
                (begin
                  (map-delete token-owners { id: token-id })
                  (map-delete token-uris { id: token-id })
                  (map-delete token-membership-count { id: token-id })
                  (ok true)))))))

;; ------------------------------
;; Public functions - Exhibition operations
;; ------------------------------
(define-public (create-exhibition (title (string-utf8 64)) (start-height uint) (end-height uint) (note (string-utf8 128)))
  (if (> start-height end-height)
      (err ERR-INVALID-ARG)
      (let ((exhibit-id (var-get next-exhibit-id)))
        (begin
          (map-set exhibitions { id: exhibit-id }
            { title: title,
              curator: tx-sender,
              status: u0,
              start-height: start-height,
              end-height: end-height,
              note: note,
              member-count: u0 })
          (var-set next-exhibit-id (+ exhibit-id u1))
          (ok exhibit-id)))))

(define-public (set-exhibition-status (exhibit-id uint) (status uint))
  (if (not (valid-status? status))
      (err ERR-INVALID-ARG)
      (match (map-get? exhibitions { id: exhibit-id })
        ex (if (is-eq tx-sender (get curator ex))
               (begin
                 (map-set exhibitions { id: exhibit-id }
                   { title: (get title ex),
                     curator: (get curator ex),
                     status: status,
                     start-height: (get start-height ex),
                     end-height: (get end-height ex),
                     note: (get note ex),
                     member-count: (get member-count ex) })
                 (ok true))
               (err ERR-NOT-CURATOR))
        (err ERR-NOT-FOUND))))

(define-public (update-exhibition (exhibit-id uint)
                                 (title (string-utf8 64))
                                 (note (string-utf8 128))
                                 (start-height uint)
                                 (end-height uint))
  (if (> start-height end-height)
      (err ERR-INVALID-ARG)
      (match (map-get? exhibitions { id: exhibit-id })
        ex (if (is-eq tx-sender (get curator ex))
               (begin
                 (map-set exhibitions { id: exhibit-id }
                   { title: title,
                     curator: (get curator ex),
                     status: (get status ex),
                     start-height: start-height,
                     end-height: end-height,
                     note: note,
                     member-count: (get member-count ex) })
                 (ok true))
               (err ERR-NOT-CURATOR))
        (err ERR-NOT-FOUND))))

(define-public (add-to-exhibition (exhibit-id uint) (token-id uint))
  (if (not (exhibit-exists? exhibit-id))
      (err ERR-NOT-FOUND)
      (if (not (token-exists? token-id))
          (err ERR-NOT-FOUND)
          (if (not (is-curator? tx-sender exhibit-id))
              (err ERR-NOT-CURATOR)
              (match (map-get? exhibit-membership { exhibit-id: exhibit-id, token-id: token-id })
                row (if (get present row)
                        (err ERR-ALREADY-EXISTS)
                        (begin
                          (map-set exhibit-membership { exhibit-id: exhibit-id, token-id: token-id } { present: true })
                          (begin (incr-exhibit-member-count exhibit-id) (incr-token-membership token-id))
                          (ok true)))
                (begin
                  (map-set exhibit-membership { exhibit-id: exhibit-id, token-id: token-id } { present: true })
                  (begin (incr-exhibit-member-count exhibit-id) (incr-token-membership token-id))
                  (ok true)))))))

(define-public (remove-from-exhibition (exhibit-id uint) (token-id uint))
  (if (not (exhibit-exists? exhibit-id))
      (err ERR-NOT-FOUND)
      (if (not (token-exists? token-id))
          (err ERR-NOT-FOUND)
          (if (not (is-curator? tx-sender exhibit-id))
              (err ERR-NOT-CURATOR)
              (match (map-get? exhibit-membership { exhibit-id: exhibit-id, token-id: token-id })
                row (if (get present row)
                        (begin
                          (map-set exhibit-membership { exhibit-id: exhibit-id, token-id: token-id } { present: false })
                          (begin (decr-exhibit-member-count exhibit-id) (decr-token-membership token-id))
                          (ok true))
                        (err ERR-NOT-MEMBER))
                (err ERR-NOT-MEMBER))))))

;; ------------------------------
;; Utility checks
;; ------------------------------
(define-read-only (is-live (exhibit-id uint))
  (match (map-get? exhibitions { id: exhibit-id })
    ex (is-eq (get status ex) u1)
    false))

(define-read-only (is-planned (exhibit-id uint))
  (match (map-get? exhibitions { id: exhibit-id })
    ex (is-eq (get status ex) u0)
    false))

(define-read-only (is-archived (exhibit-id uint))
  (match (map-get? exhibitions { id: exhibit-id })
    ex (is-eq (get status ex) u2)
    false))

;; ------------------------------
;; Simple read-only previews
;; ------------------------------
(define-read-only (preview-transfer-allowed (who principal) (token-id uint))
  (is-owner? who token-id))

(define-read-only (preview-curator-actions (who principal) (exhibit-id uint))
  (is-curator? who exhibit-id))

;; End of contract
