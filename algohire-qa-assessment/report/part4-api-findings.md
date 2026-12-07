# Part 4: API Testing Findings (`restful-booker.herokuapp.com`)

## 1. Collection & Chained Flow Summary
- **Collection:** `api/collection.json` (18 requests, 40 assertions, 0 secrets/tokens).
- **Environment:** `api/environment.json` (secrets blanked; credentials supplied at runtime).
- **Chained E2E Flow (7 dependent requests):**
  1. `POST /auth` → extracts `{{token}}`
  2. `POST /booking` → extracts `{{bookingId}}`
  3. `GET /booking/{{bookingId}}` → verifies created fields
  4. `PUT /booking/{{bookingId}}` → full update using `Cookie: token={{token}}`
  5. `PATCH /booking/{{bookingId}}` → partial update using `Cookie: token={{token}}`
  6. `DELETE /booking/{{bookingId}}` → deletes booking (`201 Created`)
  7. `GET /booking/{{bookingId}}` → confirms `404 Not Found`
- Every step asserts **status code, response body, headers (`Content-Type`), and response time (< 3000 ms)**. Verified via Newman (`18/18` requests, `40/40` assertions passed).

---

## 2. Authentication Analysis (`evidence/API-AUTH-01-auth-behavior.txt`)
- **Accepted Auth Mechanisms:**
  1. **Cookie token:** `Cookie: token=<token>` obtained from `POST /auth`.
  2. **Basic Auth header:** `Authorization: Basic YWRtaW46cGFzc3dvcmQxMjM=` (documented on `PUT`, `PATCH`, `DELETE`).
- **Missing Credentials:** Calling `PUT /booking/:id` (or `PATCH` / `DELETE`) with no `Cookie` or `Authorization` header returns `403 Forbidden` (rather than `401 Unauthorized`).
- **Wrong Credentials / Wrong Scheme:**
  - `POST /auth` with invalid password or empty `{}` returns `200 OK` with `{"reason": "Bad credentials"}` instead of `401 Unauthorized`.
  - `PUT /booking/:id` with `Cookie: token=badtoken123` returns `403 Forbidden`.
  - `PUT /booking/:id` with `Authorization: Bearer <token>` returns `403 Forbidden` (Bearer scheme is not supported).
- **Wrong / Public Endpoint:** Sending `Cookie: token=badtoken123` to a public read endpoint (`GET /booking/:id`) is ignored and still returns `200 OK`.

---

## 3. Documentation vs. API Mismatches (5 Found)
1. **Date Query Filter Uses Exclusive Bounds (`evidence/API-DOC-MISMATCH-01.txt`)**
   - *Doc:* `GET /booking?checkin=...&checkout=...` returns bookings matching those dates.
   - *Actual:* Searching the exact dates of booking `5269` (`checkin=2026-04-10&checkout=2026-04-12`) returns `[]`; widening by 1 day (`2026-04-09` to `2026-04-13`) returns `[{"bookingid":5269}]`.
2. **XML Response Returns `Content-Type: text/html` (`evidence/API-DOC-MISMATCH-02.txt`)**
   - *Doc:* `Accept: application/xml` returns XML response.
   - *Actual:* Body is XML (`<?xml version='1.0'?>...`), but `Content-Type` header is `text/html; charset=utf-8` instead of `application/xml`.
3. **Undocumented `418 I'm a teapot` on Unsupported `Accept` Header (`evidence/API-DOC-MISMATCH-02.txt`)**
   - *Doc:* No error response documented for unsupported `Accept` headers.
   - *Actual:* `GET /booking/:id` with `Accept: text/plain` returns `418 I'm a teapot` instead of `406 Not Acceptable`.
4. **Empty `POST /booking` Returns `500` Instead of `400` (`evidence/API-DOC-MISMATCH-03.txt`)**
   - *Actual:* `POST /booking` with `{}` returns `500 Internal Server Error`, whereas `PUT /booking/:id` with missing required fields returns `400 Bad Request`.
5. **`CreateToken` Doc Omits `PATCH` & `POST /auth` Returns `200` on Failure (`evidence/API-AUTH-01-auth-behavior.txt`)**
   - *Doc:* States token is for `PUT` and `DELETE /booking`, omitting `PATCH /booking/:id` which also requires auth. Also `POST /auth` returns `200 OK` on bad credentials.

*(Additional validation defect: `POST /booking` accepts `checkout < checkin` and `totalprice: -500` with `200 OK`.)*

---

## 4. Website vs. API Comparison (`evidence/API-VS-UI-01-message-replay.txt`)
- **Action Captured:** Submitted the "Send Us a Message" form on `https://automationintesting.online/` (`POST https://automationintesting.online/ui-api/message`).
- **Replay & Variation Findings:**
  - The backend enforces message length (`20–2000` chars) and basic email format (`not-an-email` → `400`), **but accepts**:
    - Non-numeric phone strings (`"phone": "not-a-phone-12345"` → `200 {"success":true}`)
    - TLD-less email (`"email": "a@b"` → `200 {"success":true}`)
  - Cross-checking booking validation: `automationintesting.online/ui-api/booking` rejects reversed dates (`409`), whereas `restful-booker.herokuapp.com/booking` accepts them (`200 OK`).
