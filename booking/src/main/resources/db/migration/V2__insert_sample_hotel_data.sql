INSERT INTO hotels (name, city) VALUES
    ('Open Harbor Inn', 'Test City'),
    ('Busy Harbor Inn', 'Test City'),
    ('Checkout Day Inn', 'Test City');

INSERT INTO rooms (hotel_id, capacity)
SELECT id, 2
FROM hotels
WHERE city = 'Test City'
  AND name IN ('Open Harbor Inn', 'Busy Harbor Inn', 'Checkout Day Inn');

INSERT INTO bookings (room_id, check_in, check_out, status)
SELECT r.id, DATE '2027-01-10', DATE '2027-01-13', 'CONFIRMED'
FROM rooms r
JOIN hotels h ON h.id = r.hotel_id
WHERE h.name = 'Busy Harbor Inn'
  AND h.city = 'Test City';

INSERT INTO bookings (room_id, check_in, check_out, status)
SELECT r.id, DATE '2027-01-12', DATE '2027-01-14', 'CONFIRMED'
FROM rooms r
JOIN hotels h ON h.id = r.hotel_id
WHERE h.name = 'Checkout Day Inn'
  AND h.city = 'Test City';