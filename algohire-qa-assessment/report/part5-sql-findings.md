# Part 5: SQL Data Verification Findings

All queries were executed on PostgreSQL (`sql/queries.sql`) with `2026-03-01 00:00` treated as "now". Exact outputs are saved in `evidence/SQL-QUERY-OUTPUTS-01.txt`.

---

## 1. Required Queries Summary (`REQ-1` to `REQ-4`)
- **REQ-1 (Room booking count & value):** Used `LEFT JOIN` with `LOWER(b.status) = 'confirmed'` and `COALESCE(SUM(...), 0)` so rooms `5` (`202`) and `7` (`203`) show `0`, and room `4` (`201`) correctly includes booking `8` (`'Confirmed'`).
- **REQ-2 (Guests with >1 booking):** `GROUP BY` + `HAVING COUNT(b.id) > 1` returns Guest `1` (Rahul Verma, 2), Guest `2` (Meera Nair, 2), and Guest `6` (Daniel Joseph, 2). *(Note: Guest `4` is a case-duplicate of Guest `1`, giving Rahul Verma 3 actual bookings across 2 guest IDs.)*
- **REQ-3 (Rooms free 2026-03-12 to morning of 2026-03-14):** Rooms `2`, `3`, `4`, `5`, `7` are free (Room `3`'s booking `9` is `'cancelled'`; Room `1` is occupied by bookings `1` & `2`; Room `6` is occupied by booking `11`).
- **REQ-4 (Nights booked in March 2026):** Room `1` shows `7` booked nights (4 + 3 from overlapping bookings `1` and `2`), Room `2` shows `3`, Room `4` shows `3`, Room `6` shows `1`, and Rooms `3`, `5`, `7` show `0` (excluding `checkout <= checkin` booking `4` and `cancelled` booking `9`).

---

## 2. Data Audit (14 Problems Found)

| ID | Problem & Query Output Summary | Probable Application Bug | Preventive DB Constraint / Check |
| :--- | :--- | :--- | :--- |
| **AUDIT-01** | Duplicate `room_number = '101'` on `rooms.id` `1` and `6` | Admin room creation lacks uniqueness check on room number | `ALTER TABLE rooms ADD CONSTRAINT uq_room_number UNIQUE (room_number);` |
| **AUDIT-02** | `rooms.id=5` has `price_per_night = NULL`; `id=7` has `0` | Room form allows blank/zero price without validation | `ALTER TABLE rooms ALTER COLUMN price_per_night SET NOT NULL, ADD CHECK (price_per_night > 0);` |
| **AUDIT-03** | Duplicate guest `rahul.verma@example.com` (`id=1`) vs `Rahul.Verma@example.com` (`id=4`) | Guest lookup/registration does case-sensitive email comparison | `CREATE UNIQUE INDEX uq_guests_email_lower ON guests (LOWER(email));` |
| **AUDIT-04** | `guests.id=3` has `phone = NULL`; `id=5` has invalid email `fatima.khanexample.com` | Missing required phone & email regex/format validation | `ALTER TABLE guests ALTER COLUMN phone SET NOT NULL, ADD CHECK (email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$');` |
| **AUDIT-05** | `bookings.id=3` (`03-05` to `03-03`, `-2` nights); `id=4` (`03-20` to `03-20`, `0` nights) | Booking API/UI fails to validate `checkout > checkin` | `ALTER TABLE bookings ADD CHECK (checkout > checkin);` |
| **AUDIT-06** | Overlapping confirmed bookings on `room_id=1`: `id=1` (`03-10..03-14`) & `id=2` (`03-12..03-15`) | Missing availability/overlap lock during concurrent or sequential booking | PostgreSQL `btree_gist` + `EXCLUDE USING gist (room_id WITH =, daterange(checkin, checkout, '[)') WITH &&) WHERE (LOWER(status) = 'confirmed')` |
| **AUDIT-07** | `bookings.id=5` has `checkin=2026-02-10` but `created_at=2026-02-20` | Backdated/past checkin dates accepted without authorization | `ALTER TABLE bookings ADD CHECK (checkin >= created_at::DATE);` |
| **AUDIT-08** | Orphaned FKs: `bookings.id=6` (`room_id=9`), `id=7` (`guest_id=42`) | Booking created without verifying parent room/guest existence | `FOREIGN KEY (room_id) REFERENCES rooms(id)` and `FOREIGN KEY (guest_id) REFERENCES guests(id)` |
| **AUDIT-09** | `bookings.id=8` has `status = 'Confirmed'` while others use `'confirmed'`/`'cancelled'` | Free-text status string written instead of normalized enum | `CHECK (status IN ('pending','confirmed','cancelled'))` or PostgreSQL `ENUM` |
| **AUDIT-10** | `totalprice` mismatch on `id=3` (`8000` vs `-8000`), `id=4` (`3800` vs `0`), `id=8` (`21000` vs `19500`) | Client-supplied `totalprice` trusted instead of server-side calculation | Compute `totalprice` server-side + `CHECK (totalprice > 0)` |
| **AUDIT-11** | Duplicate captured payments on `booking_id=2`: `payments.id` `2` and `3` (`7500` each = `15000`) | Missing idempotency key / double-click charge protection | Unique partial index `CREATE UNIQUE INDEX uq_captured_charge ON payments (booking_id) WHERE (kind = 'charge' AND status = 'captured');` |
| **AUDIT-12** | `payments.id=5` captured `25000` for `bookings.id=8` (`totalprice=21000`) | Payment gateway amount not reconciled with booking total | Application reconciliation check + DB trigger/check comparing sum of captured payments |
| **AUDIT-13** | `booking_id=9` is `'cancelled'` with `'captured'` payment `6`; `booking_id=11` is `'confirmed'` (`depositpaid=TRUE`) with `'failed'` payment `8` | Webhook/cancellation flow out of sync with booking state machine | Transactional state machine updating `bookings.status`/`depositpaid` atomically with `payments` |
| **AUDIT-14** | Orphaned `payments.id=7` (`booking_id=15`) and `messages.id=3` (`guest_id=99`) | Missing FK constraints on `payments` and `messages` | `FOREIGN KEY (booking_id) REFERENCES bookings(id)` and `FOREIGN KEY (guest_id) REFERENCES guests(id)` |

---

## 3. From Data to API (`evidence/SQL-TO-API-01.txt`)
Both tested data problems **can be created** on `https://restful-booker.herokuapp.com/booking`:
1. **Reversed dates (`checkout < checkin`):** `POST /booking` with `checkin: "2026-03-05", checkout: "2026-03-03"` returned **`200 OK`** (`bookingid: 755`).
2. **Zero price & same-day stay (`totalprice: 0`, `checkin == checkout`):** `POST /booking` with `totalprice: 0`, `2026-03-20` to `2026-03-20` returned **`200 OK`** (`bookingid: 767`).

---

## 4. Developer Bug Report (Most Serious Data Problem)
- **Title:** `[Data Integrity] Double-booking allowed: overlapping confirmed bookings on Room 1 (bookings.id 1 & 2)`
- **Environment:** PostgreSQL booking database (reference time `2026-03-01 00:00`)
- **Severity / Priority:** **Critical / P0** — Two different guests (`guest_id=1` Rahul Verma and `guest_id=2` Meera Nair) hold confirmed bookings for the same physical room (`room_id=1`, Room `101`) on overlapping nights (`2026-03-12` and `2026-03-13`), causing guaranteed check-in conflict, customer trust loss, and revenue/refund liability.
- **Query (`AUDIT-06`):**
  ```sql
  SELECT b1.id AS booking_1, b2.id AS booking_2, b1.room_id,
         b1.checkin AS b1_in, b1.checkout AS b1_out,
         b2.checkin AS b2_in, b2.checkout AS b2_out
  FROM bookings b1
  JOIN bookings b2
    ON b1.room_id = b2.room_id AND b1.id < b2.id
   AND LOWER(b1.status) = 'confirmed' AND LOWER(b2.status) = 'confirmed'
   AND b1.checkin < b2.checkout AND b1.checkout > b2.checkin;
  ```
- **Actual Result (Evidence):**
  `booking_1=1, booking_2=2, room_id=1, b1_in=2026-03-10, b1_out=2026-03-14, b2_in=2026-03-12, b2_out=2026-03-15`
- **Expected Result:** Only one confirmed booking should be allowed per `room_id` for any overlapping `[checkin, checkout)` date range; any conflicting attempt must be rejected (`409 Conflict`).
- **Recommended Fix:** Enforce a PostgreSQL `EXCLUDE USING gist` constraint on `(room_id, daterange(checkin, checkout, '[)')) WHERE (LOWER(status) = 'confirmed')` and perform availability checks inside a serializable/locked transaction.
