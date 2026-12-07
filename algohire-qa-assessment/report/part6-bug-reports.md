# Part 6: Bug Reports (10 Real Issues)

**Coverage Check:**
- **Total Reported:** 10 issues (minimum required: 8)
- **Kinds Included:** Bug (5), Documentation Mismatch (2), Data Problem (1), UX Problem (1), Accessibility Gap (1)
- **Non-obvious Areas (state changes, admin/public, UI vs. API):** 4 (`BUG-02`, `BUG-03`, `BUG-04`, `BUG-05`)
- **API Issues:** 3 (`BUG-06`, `BUG-07`, `BUG-08`)
- **SQL Data Issues:** 1 (`BUG-01`, plus `BUG-07` cross-proven from data to API)

---

### BUG-01 `[Data Problem]` — Double-booking allowed: overlapping confirmed bookings on Room 1 (`bookings.id` 1 & 2)
- **Environment:** PostgreSQL booking dataset (`2026-03-01 00:00` reference time), executed via PGlite on Windows (`NT 10.0.26300.0`), `2026-12-07 15:52 IST`.
- **Steps to Reproduce:**
  1. Load the assessment schema and seed data into PostgreSQL.
  2. Run `AUDIT-06` from `sql/queries.sql` to join `bookings b1` and `b2` on the same `room_id` where `LOWER(status) = 'confirmed'` and date ranges overlap (`b1.checkin < b2.checkout AND b1.checkout > b2.checkin`).
- **Actual Result:** Query returns `booking_1 = 1` (`2026-03-10` to `2026-03-14`, Guest 1) and `booking_2 = 2` (`2026-03-12` to `2026-03-15`, Guest 2), both `'confirmed'` on `room_id = 1` (Room `101`), overlapping on nights `2026-03-12` and `2026-03-13`.
- **Expected Result:** A physical room must never hold two overlapping confirmed bookings; the second conflicting reservation must be blocked (`409 Conflict`). *(Expectation source: standard hospitality domain rules & Part 1 risk model.)*
- **Severity / Priority:** **Critical / P0** — Guarantees a check-in conflict where two paying guests arrive for the same room, causing forced relocation, refunds, and severe trust loss.
- **Evidence:** `evidence/SQL-QUERY-OUTPUTS-01.txt` (`AUDIT-06`).

---

### BUG-02 `[Bug]` — Reversed URL dates render negative nights (`-5 nights`) and negative total (`£-460`) in Price Summary
- **Environment:** `https://automationintesting.online` (`restful-booker-platform v2.2`), Windows `NT 10.0.26300.0`, Chrome `158.0.0.0`, Desktop (`1038×574`), `2026-12-07 17:05 IST`.
- **Steps to Reproduce:**
  1. Navigate directly to `https://automationintesting.online/reservation/1?checkin=2026-12-15&checkout=2026-12-10`.
  2. Scroll to the **Price Summary** panel under **Book This Room**.
- **Actual Result:** The UI displays `£100 x -5 nights`, `£-500`, adds `Cleaning fee £25` and `Service fee £15`, and shows **`Total £-460`**.
- **Expected Result:** The UI should validate `checkout > checkin` on load, reject or swap invalid query dates, and never display negative nights or a negative total price. *(Expectation source: basic booking domain logic & Part 3 `TC-23`.)*
- **Severity / Priority:** **High / P1** — Directly corrupts displayed financial totals on the checkout screen and undermines user trust (even though `POST /ui-api/booking` later rejects it with `409`).
- **Evidence:** `evidence/EXP-01-negative-nights-price.png`.

---

### BUG-03 `[Bug]` — Expired admin session triggers `500` on `/ui-api/report` and silently redirects to login without feedback
- **Environment:** `https://automationintesting.online/admin`, Windows `NT 10.0.26300.0`, Chrome `158.0.0.0`, `2026-12-07 17:07 IST`.
- **Steps to Reproduce:**
  1. Log in at `/admin` with valid admin credentials and browse `/admin/rooms` and `/admin/message`.
  2. Wait ~90 seconds (or until token expires/resets) and click **Report** (`/admin/report`).
- **Actual Result:** Browser console logs `403` on `/ui-api/auth/validate` and `500 Internal Server Error` on `/ui-api/report`, and the user is silently kicked back to `/admin` Login with no error or "Session expired" message.
- **Expected Result:** Unauthenticated/expired requests to `/ui-api/report` should return `401`/`403` (never `500`), and the UI should display an explicit "Session expired, please log in again" banner. *(Expectation source: HTTP status semantics & standard auth UX.)*
- **Severity / Priority:** **High / P1** — Leaves staff confused about whether their work failed or the server crashed, and exposes a `500` server error on a core admin page.
- **Evidence:** `evidence/EXP-02-admin-report.png` (plus DevTools console log from Session 2).

---

### BUG-04 `[Bug]` — Frontend hardcodes `Max 2 Guests` for Single Room and hides `accessible` attribute on homepage
- **Environment:** `https://automationintesting.online`, Windows `NT 10.0.26300.0`, Chrome `158.0.0.0`, `2026-12-07 17:03–17:06 IST`.
- **Steps to Reproduce:**
  1. Capture `GET https://automationintesting.online/ui-api/room` in DevTools.
  2. Compare the JSON response for `roomid: 1` (`"type": "Single"`, `"accessible": true`, no `maxGuests` field) against `/` and `/reservation/1`.
- **Actual Result:** Homepage `/` hides the `accessible: true` badge on all room cards, while `/reservation/1` displays **`Max 2 Guests`** on a **Single** room even though `GET /ui-api/room` has no capacity field.
- **Expected Result:** UI room attributes (capacity and accessibility) should be driven strictly by API data rather than hardcoded frontend strings, and accessibility status should be visible while browsing rooms. *(Expectation source: UI-API data agreement & `GET /ui-api/room` contract.)*
- **Severity / Priority:** **Medium / P2** — Misleads guests about Single room occupancy and hides accessibility info until extra clicks.
- **Evidence:** `evidence/EXP-02-admin-rooms.png` and `GET /ui-api/room` payload captured in Session 3.

---

### BUG-05 `[Bug]` — Website `/ui-api/message` API accepts non-numeric phone (`not-a-phone-12345`) and TLD-less email (`a@b`)
- **Environment:** `https://automationintesting.online/ui-api/message`, Windows `NT 10.0.26300.0`, Node `v24.14.0`, `2026-12-07 13:12 IST`.
- **Steps to Reproduce:**
  1. Capture `POST https://automationintesting.online/ui-api/message` from the public **Send Us a Message** form.
  2. Replay the request in Postman/Node with `"email": "a@b"` and `"phone": "not-a-phone-12345"`.
- **Actual Result:** API returns **`200 OK`** with `{"success":true}` and stores the message, even though `ContactEmail` uses `<input type="email">` and `ContactPhone` uses `<input type="tel">` in the UI.
- **Expected Result:** Backend validation should reject alphabetic phone strings and emails without a valid domain/TLD with `400 Bad Request`. *(Expectation source: contact form field types & server-side input validation standards.)*
- **Severity / Priority:** **Medium / P2** — Allows junk/unreachable contact leads into the admin inbox, preventing owners from replying to guests.
- **Evidence:** `evidence/API-VS-UI-01-message-replay.txt`.

---

### BUG-06 `[Documentation Mismatch]` — `GET /booking?checkin=...&checkout=...` uses exclusive bounds (`>` / `<`), missing exact-date matches
- **Environment:** `https://restful-booker.herokuapp.com`, Windows `NT 10.0.26300.0`, `2026-12-07 13:13 IST`.
- **Steps to Reproduce:**
  1. `POST /booking` with `checkin: "2026-04-10"`, `checkout: "2026-04-12"` (created `bookingid: 5269`).
  2. Call `GET /booking?checkin=2026-04-10&checkout=2026-04-12`.
  3. Call `GET /booking?checkin=2026-04-09&checkout=2026-04-13`.
- **Actual Result:** Exact-date query returns `[]` (empty array); widening by 1 day on both ends returns `[{"bookingid":5269}]`.
- **Expected Result:** Querying by a booking's exact `checkin` and `checkout` dates should include that booking (`>=` / `<=`). *(Expectation source: `restful-booker.herokuapp.com/apidoc/index.html#api-Booking-GetBookings`.)*
- **Severity / Priority:** **High / P1** — Breaks date-based search integrations and causes false-negative "no bookings found" results.
- **Evidence:** `evidence/API-DOC-MISMATCH-01.txt`.

---

### BUG-07 `[Bug]` — `POST /booking` returns `500` on empty `{}` and accepts `checkout < checkin` and negative/zero `totalprice` (`200 OK`)
- **Environment:** `https://restful-booker.herokuapp.com`, Windows `NT 10.0.26300.0`, `2026-12-07 13:13 & 15:53 IST`.
- **Steps to Reproduce:**
  1. Send `POST /booking` with body `{}`.
  2. Send `POST /booking` with `totalprice: -500`, `checkin: "2026-05-10"`, `checkout: "2026-05-01"` (and also `totalprice: 0`, `2026-03-20` to `2026-03-20`).
- **Actual Result:** Empty `{}` returns **`500 Internal Server Error`** (whereas `PUT /booking/:id` with missing fields returns `400 Bad Request`). Reversed dates + `-500` price and `0` price + same-day stay both return **`200 OK`** and persist invalid bookings.
- **Expected Result:** Missing required fields should return `400 Bad Request`, and `checkout <= checkin` or `totalprice <= 0` should be rejected with `400`/`422`. *(Expectation source: REST validation standards & `PUT /booking/:id` behavior.)*
- **Severity / Priority:** **High / P1** — Unhandled `500` on malformed client input and corrupt financial/date records persisted in the backend.
- **Evidence:** `evidence/API-DOC-MISMATCH-03.txt` and `evidence/SQL-TO-API-01.txt`.

---

### BUG-08 `[Documentation Mismatch]` — `Accept: application/xml` returns `Content-Type: text/html`, and `Accept: text/plain` returns `418`
- **Environment:** `https://restful-booker.herokuapp.com`, Windows `NT 10.0.26300.0`, `2026-12-07 13:13 IST`.
- **Steps to Reproduce:**
  1. Send `GET /booking/:id` with header `Accept: application/xml`.
  2. Send `GET /booking/:id` with header `Accept: text/plain`.
- **Actual Result:** Step 1 returns an XML body (`<?xml version='1.0'?>...`) with response header **`Content-Type: text/html; charset=utf-8`**. Step 2 returns **`418 I'm a teapot`** (`I'm a Teapot`).
- **Expected Result:** XML responses should return `Content-Type: application/xml` (or `text/xml`), and unsupported `Accept` headers should return `406 Not Acceptable`. *(Expectation source: `/apidoc/index.html#api-Booking-GetBooking` & HTTP RFC 9110.)*
- **Severity / Priority:** **Medium / P2** — Breaks strict XML client parsers expecting `application/xml` and surprises API consumers with an undocumented `418` status.
- **Evidence:** `evidence/API-DOC-MISMATCH-02.txt`.

---

### BUG-09 `[UX Problem]` — Booking form dumps raw unmapped validation errors and `/admin` login shows `Logout` button
- **Environment:** `https://automationintesting.online/reservation/1` & `/admin`, Windows `NT 10.0.26300.0`, Chrome `158.0.0.0`, `2026-12-07 17:04–17:06 IST`.
- **Steps to Reproduce:**
  1. Open `/reservation/1?checkin=2026-12-10&checkout=2026-12-12`, click **Reserve Now**, leave all 4 fields blank, and click **Reserve Now**.
  2. Open `/admin` in an unauthenticated session.
- **Actual Result:** Step 1 renders an unsorted alert list (`must not be empty`, `size must be between 3 and 18`, `size must be between 11 and 21`, `size must be between 3 and 30`) without identifying which field failed. Step 2 displays a `Logout` button in the navbar before the user has logged in.
- **Expected Result:** Validation errors should map to each specific field in plain language, and `Logout` should only appear when authenticated. *(Expectation source: standard form usability & auth state UI conventions.)*
- **Severity / Priority:** **Medium / P2** — Increases form abandonment during checkout and creates confusing admin navigation state.
- **Evidence:** `evidence/EXP-01-booking-validation.png`.

---

### BUG-10 `[Accessibility Gap]` — Wrong copy-pasted image `alt` text, unlabeled booking inputs, and unlabeled footer icon links
- **Environment:** `https://automationintesting.online/` & `/reservation/1`, Windows `NT 10.0.26300.0`, Chrome `158.0.0.0`, `2026-12-07 17:03–17:04 IST`.
- **Steps to Reproduce:**
  1. Inspect accessibility tree/DOM on `/` under **Our Rooms** and the footer social links.
  2. Inspect reservation guest inputs (`Firstname`, `Lastname`, `Email`, `Phone`) on `/reservation/1`.
- **Actual Result:** On `/`, both **Double** and **Suite** room images have `alt="Single Room"`; footer social links contain only icon glyphs (``, ``, ``) with no `aria-label` or link text; reservation inputs rely on placeholders/icons without visible `<label>` elements.
- **Expected Result:** Every image should have accurate descriptive `alt` text, every icon link should have an accessible name (`aria-label`), and every form input should have a programmatic `<label>`. *(Expectation source: WCAG 2.1 Level A — 1.1.1 Non-text Content, 1.3.1 Info and Relationships, 4.1.2 Name, Role, Value.)*
- **Severity / Priority:** **Medium / P2** — Screen-reader users hear "Single Room" for all room types and cannot identify social links or reliably navigate form fields.
- **Evidence:** Accessibility snapshots from Exploratory Session 1 (`2026-12-07 17:03 IST`).
