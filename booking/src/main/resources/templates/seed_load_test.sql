-- seed_load_test.sql  (load-test data only; NOT a Flyway migration)
-- Run on an empty, already-migrated database:
--   psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f scripts/seed_load_test.sql
-- Creates 500 users, 50 hotels in 5 cities, 1,000 rooms, ~18k bookings.
-- Login for k6: loaduser1..loaduser500@example.com / LoadTest@123
-- password_hash is raw BCrypt. With DelegatingPasswordEncoder, prefix it with {bcrypt}.

BEGIN;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM users) OR EXISTS (SELECT 1 FROM hotels) THEN
        RAISE EXCEPTION 'Refusing to seed: database is not empty';
    END IF;
END $$;

SELECT setseed(0.42);

INSERT INTO users (name, email, password_hash)
SELECT 'Load User ' || n,
       'loaduser' || n || '@example.com',
       '$2a$10$mrSlj.Qr9hFSnwB6r2PjDOca6dFMDFdPvCuV2LtQAPwpUbIcrjQci'
FROM generate_series(1, 500) AS n;

INSERT INTO hotels (name, city, address)
SELECT city || ' Stay ' || n,
       city,
       n || ' Main Road, ' || city
FROM unnest(ARRAY['Delhi', 'Mumbai', 'Bengaluru', 'Jaipur', 'Goa']) AS city
CROSS JOIN generate_series(1, 10) AS n;

-- 20 rooms per hotel: 12 STANDARD, 6 DELUXE, 2 SUITE. About 2% inactive.
INSERT INTO rooms (hotel_id, room_number, room_type, max_guests, price_per_night, is_active)
SELECT h.id,
       (100 + n)::text,
       CASE WHEN n <= 12 THEN 'STANDARD' WHEN n <= 18 THEN 'DELUXE' ELSE 'SUITE' END,
       CASE WHEN n <= 12 THEN 2 WHEN n <= 18 THEN 3 ELSE 4 END,
       CASE WHEN n <= 12 THEN 1500 WHEN n <= 18 THEN 3000 ELSE 6000 END
           + floor(random() * 20) * 100,
       random() > 0.02
FROM hotels h
CROSS JOIN generate_series(1, 20) AS n;

-- Each room's calendar is cut into 5-day slots from 30 days ago to 120 days ahead.
-- A stay is 1-4 nights inside one slot, so stays can never overlap.
CREATE TEMP TABLE seed_bookings ON COMMIT DROP AS
SELECT r.id AS room_id,
       r.price_per_night,
       1 + floor(random() * 500)::int        AS user_no,
       CURRENT_DATE - 30 + slot * 5          AS check_in,
       1 + floor(random() * 4)::int          AS nights,
       1 + floor(random() * r.max_guests)::int AS guests,
       CURRENT_TIMESTAMP - random() * INTERVAL '60 days' AS created_at
FROM rooms r
CROSS JOIN generate_series(0, 29) AS slot
WHERE r.is_active
  AND random() < 0.60;

INSERT INTO bookings (user_id, room_id, check_in, check_out, guests, total_amount, created_at)
SELECT u.id, s.room_id, s.check_in, s.check_in + s.nights, s.guests,
       s.price_per_night * s.nights, s.created_at
FROM seed_bookings s
JOIN users u ON u.email = 'loaduser' || s.user_no || '@example.com';

INSERT INTO booking_nights (booking_id, room_id, stay_date)
SELECT b.id, b.room_id, b.check_in + n
FROM bookings b
CROSS JOIN LATERAL generate_series(0, b.check_out - b.check_in - 1) AS n;

-- Cancel about 8%, exactly as the application does.
UPDATE bookings
SET status = 'CANCELLED', cancelled_at = CURRENT_TIMESTAMP
WHERE random() < 0.08;

DELETE FROM booking_nights bn
USING bookings b
WHERE b.id = bn.booking_id
  AND b.status = 'CANCELLED';

COMMIT;

ANALYZE users;
ANALYZE hotels;
ANALYZE rooms;
ANALYZE bookings;
ANALYZE booking_nights;