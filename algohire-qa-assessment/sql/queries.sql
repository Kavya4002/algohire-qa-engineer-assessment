-- ============================================================================
-- Part 5: SQL Data Verification (MySQL 8+ Compatible | Reference "now": 2026-03-01 00:00)
-- Note: In MySQL 8+, wrap `accessible` in backticks in CREATE TABLE rooms.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. REQUIRED QUERIES
-- ----------------------------------------------------------------------------

-- REQ-1: List every room with its confirmed booking count and total booked value, defaulting unused rooms to 0 (case-insensitive status match).
SELECT r.id AS room_id, r.room_number, r.room_type,
       COUNT(b.id) AS confirmed_bookings,
       COALESCE(SUM(b.totalprice), 0) AS total_booked_value
FROM rooms r
LEFT JOIN bookings b
  ON b.room_id = r.id AND LOWER(b.status) = 'confirmed'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;

-- REQ-2: Find guests who have more than one booking using GROUP BY and HAVING.
SELECT g.id AS guest_id, g.firstname, g.lastname, g.email,
       COUNT(b.id) AS booking_count
FROM guests g
JOIN bookings b ON b.guest_id = g.id
GROUP BY g.id, g.firstname, g.lastname, g.email
HAVING COUNT(b.id) > 1
ORDER BY booking_count DESC, g.id;

-- REQ-3: Find rooms free for every night from 2026-03-12 to morning of 2026-03-14 (checkout frees the room that day).
SELECT r.id AS room_id, r.room_number, r.room_type, r.price_per_night
FROM rooms r
WHERE NOT EXISTS (
  SELECT 1 FROM bookings b
  WHERE b.room_id = r.id
    AND LOWER(b.status) = 'confirmed'
    AND b.checkin < '2026-03-14'
    AND b.checkout > '2026-03-12'
)
ORDER BY r.id;

-- REQ-4: Calculate total confirmed nights booked per room in March 2026, clipping cross-month stays and excluding invalid checkout <= checkin rows.
SELECT r.id AS room_id, r.room_number, r.room_type,
       COALESCE(SUM(
         CASE WHEN b.id IS NOT NULL AND b.checkout > b.checkin
              THEN GREATEST(0, DATEDIFF(LEAST(b.checkout, '2026-04-01'), GREATEST(b.checkin, '2026-03-01')))
              ELSE 0 END
       ), 0) AS march_2026_nights
FROM rooms r
LEFT JOIN bookings b
  ON b.room_id = r.id
 AND LOWER(b.status) = 'confirmed'
 AND b.checkin < '2026-04-01'
 AND b.checkout > '2026-03-01'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;

-- ----------------------------------------------------------------------------
-- 2. DATA AUDIT QUERIES
-- ----------------------------------------------------------------------------

-- AUDIT-01: Detect duplicate room_number values in the rooms table.
SELECT room_number, COUNT(*) AS occurrences,
       GROUP_CONCAT(id ORDER BY id SEPARATOR ', ') AS room_ids
FROM rooms
GROUP BY room_number
HAVING COUNT(*) > 1;

-- AUDIT-02: Detect rooms with NULL or non-positive (<= 0) price_per_night.
SELECT id, room_number, room_type, price_per_night
FROM rooms
WHERE price_per_night IS NULL OR price_per_night <= 0
ORDER BY id;

-- AUDIT-03: Detect duplicate guest accounts that differ only by email letter casing.
SELECT LOWER(email) AS normalized_email, COUNT(*) AS cnt,
       GROUP_CONCAT(CONCAT(id, ':', email) ORDER BY id SEPARATOR ' | ') AS records
FROM guests
GROUP BY LOWER(email)
HAVING COUNT(*) > 1;

-- AUDIT-04: Detect guests with NULL phone numbers or malformed email addresses.
SELECT id, firstname, lastname, email, phone
FROM guests
WHERE phone IS NULL OR email IS NULL OR email NOT REGEXP '^[^@[:space:]]+@[^@[:space:]]+\\.[^@[:space:]]+$'
ORDER BY id;

-- AUDIT-05: Detect bookings where checkout is on or before checkin (zero or negative stay duration).
SELECT id, room_id, guest_id, checkin, checkout,
       DATEDIFF(checkout, checkin) AS nights, totalprice, status
FROM bookings
WHERE checkout <= checkin
ORDER BY id;

-- AUDIT-06: Detect overlapping confirmed bookings on the same room (double-bookings).
SELECT b1.id AS booking_1, b2.id AS booking_2, b1.room_id,
       b1.checkin AS b1_in, b1.checkout AS b1_out,
       b2.checkin AS b2_in, b2.checkout AS b2_out
FROM bookings b1
JOIN bookings b2
  ON b1.room_id = b2.room_id
 AND b1.id < b2.id
 AND LOWER(b1.status) = 'confirmed'
 AND LOWER(b2.status) = 'confirmed'
 AND b1.checkin < b2.checkout
 AND b1.checkout > b2.checkin;

-- AUDIT-07: Detect bookings whose created_at timestamp is later than their checkin date.
SELECT id, room_id, guest_id, checkin, created_at
FROM bookings
WHERE DATE(created_at) > checkin
ORDER BY id;

-- AUDIT-08: Detect bookings referencing non-existent room_id or guest_id records.
SELECT b.id AS booking_id, b.room_id,
       CASE WHEN r.id IS NULL THEN 'MISSING_ROOM' ELSE 'OK' END AS room_check,
       b.guest_id,
       CASE WHEN g.id IS NULL THEN 'MISSING_GUEST' ELSE 'OK' END AS guest_check
FROM bookings b
LEFT JOIN rooms r ON r.id = b.room_id
LEFT JOIN guests g ON g.id = b.guest_id
WHERE r.id IS NULL OR g.id IS NULL
ORDER BY b.id;

-- AUDIT-09: Detect inconsistent status casing across bookings (e.g., 'Confirmed' vs 'confirmed').
SELECT status, COUNT(*) AS cnt,
       GROUP_CONCAT(id ORDER BY id SEPARATOR ', ') AS booking_ids
FROM bookings
GROUP BY status
ORDER BY status;

-- AUDIT-10: Detect bookings where totalprice does not equal (nights * room price_per_night).
SELECT b.id AS booking_id, r.room_number, r.price_per_night,
       DATEDIFF(b.checkout, b.checkin) AS nights,
       b.totalprice,
       DATEDIFF(b.checkout, b.checkin) * r.price_per_night AS expected_total
FROM bookings b
JOIN rooms r ON r.id = b.room_id
WHERE b.totalprice <> DATEDIFF(b.checkout, b.checkin) * r.price_per_night
ORDER BY b.id;

-- AUDIT-11: Detect duplicate captured payments for the same booking_id.
SELECT booking_id, COUNT(*) AS captured_count, SUM(amount) AS total_captured,
       GROUP_CONCAT(CONCAT(id, ' ($', amount, ')') ORDER BY id SEPARATOR ', ') AS payment_ids
FROM payments
WHERE status = 'captured'
GROUP BY booking_id
HAVING COUNT(*) > 1;

-- AUDIT-12: Detect captured payments whose amount does not match the linked booking's totalprice.
SELECT p.id AS payment_id, p.booking_id, p.amount AS paid_amount, b.totalprice AS booking_total,
       (p.amount - b.totalprice) AS difference
FROM payments p
JOIN bookings b ON b.id = p.booking_id
WHERE p.status = 'captured' AND p.amount <> b.totalprice
ORDER BY p.id;

-- AUDIT-13: Detect contradictions between booking status/depositpaid and payment status.
SELECT b.id AS booking_id, b.status AS booking_status, b.depositpaid,
       p.id AS payment_id, p.status AS payment_status, p.amount
FROM bookings b
JOIN payments p ON p.booking_id = b.id
WHERE (LOWER(b.status) = 'cancelled' AND p.status = 'captured')
   OR (LOWER(b.status) = 'confirmed' AND b.depositpaid = TRUE AND p.status = 'failed')
ORDER BY b.id;

-- AUDIT-14: Detect orphaned foreign keys in payments (missing booking_id) and messages (missing guest_id).
SELECT 'payment' AS entity, p.id AS record_id, CONCAT('booking_id=', p.booking_id) AS missing_ref
FROM payments p
LEFT JOIN bookings b ON b.id = p.booking_id
WHERE b.id IS NULL
UNION ALL
SELECT 'message' AS entity, m.id AS record_id, CONCAT('guest_id=', m.guest_id) AS missing_ref
FROM messages m
LEFT JOIN guests g ON g.id = m.guest_id
WHERE g.id IS NULL;
