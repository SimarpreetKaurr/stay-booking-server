-- Statements executed by the Spring services (named parameters).
-- Run them with JdbcClient: it joins the @Transactional JPA transaction.
-- CAST() is used instead of "::" so named-parameter parsing is never confused.
-- Isolation level: READ COMMITTED (PostgreSQL default).

-- =========================================================
-- 1. PAGINATED ROOM SEARCH
-- Validate first: check_out > check_in, guests >= 1, size capped (e.g. 50).
-- Pass :limit = size + 1 to detect a next page without a COUNT query.
-- =========================================================
SELECT h.id AS hotel_id, h.name AS hotel_name, h.city, h.address,
       r.id AS room_id, r.room_number, r.room_type, r.max_guests, r.price_per_night
FROM hotels h
JOIN rooms r ON r.hotel_id = h.id
WHERE LOWER(h.city) = LOWER(:city)
  AND r.is_active = TRUE
  AND r.max_guests >= :guests
  AND NOT EXISTS (
        SELECT 1
        FROM booking_nights bn
        WHERE bn.room_id = r.id
          AND bn.stay_date >= :checkIn
          AND bn.stay_date <  :checkOut
  )
ORDER BY r.price_per_night, r.id
LIMIT :limit OFFSET :offset;

-- =========================================================
-- 2. BOOKING CONFIRMATION (one transaction, in this order)
-- =========================================================

-- 2a. Claim the key. 1 row = new request, continue.
--     0 rows = duplicate: run 2a-replay and stop.
INSERT INTO idempotency_keys (user_id, idempotency_key, request_hash)
VALUES (:userId, :idempotencyKey, :requestHash)
ON CONFLICT (user_id, idempotency_key) DO NOTHING;

-- 2a-replay. Different request_hash => 422. Otherwise return the stored response.
SELECT request_hash, response_status, CAST(response_body AS text) AS response_body
FROM idempotency_keys
WHERE user_id = :userId AND idempotency_key = :idempotencyKey;

-- 2b. Lock the room. No row => 404. Then check guests <= max_guests
--     and compute total_amount = price_per_night * nights on the server.
SELECT id, max_guests, price_per_night
FROM rooms
WHERE id = :roomId AND is_active = TRUE
FOR UPDATE;

-- 2c. Create the booking.
INSERT INTO bookings (user_id, room_id, check_in, check_out, guests, total_amount)
VALUES (:userId, :roomId, :checkIn, :checkOut, :guests, :totalAmount)
RETURNING id, created_at;

-- 2d. All nights in one statement.
--     Violation of uq_booking_nights_room_date => roll back, return 409.
INSERT INTO booking_nights (booking_id, room_id, stay_date)
SELECT :bookingId, :roomId, CAST(:checkIn AS date) + n
FROM generate_series(0, CAST(:checkOut AS date) - CAST(:checkIn AS date) - 1) AS n;

-- 2e. Cache the response, then COMMIT.
UPDATE idempotency_keys
SET response_status = :responseStatus,
    response_body   = CAST(:responseBody AS jsonb)
WHERE user_id = :userId AND idempotency_key = :idempotencyKey;

-- =========================================================
-- 3. CANCELLATION (one transaction)
-- =========================================================

-- 3a. Lock. No row => 404. Already CANCELLED => return it unchanged.
SELECT id, status, check_in
FROM bookings
WHERE id = :bookingId AND user_id = :userId
FOR UPDATE;

-- 3b.
UPDATE bookings
SET status = 'CANCELLED', cancelled_at = CURRENT_TIMESTAMP
WHERE id = :bookingId AND status = 'CONFIRMED';

-- 3c. Required: ON DELETE CASCADE does not fire on a status update.
DELETE FROM booking_nights
WHERE booking_id = :bookingId;