# Part 7: Test Strategy & Improvements

## 1. Test Pyramid & Layer Split

```mermaid
flowchart TB
    E["Manual Exploratory Testing (10%)<br/>UX, Accessibility, Visual Glitches, Ad-hoc Edge Tours"]
    UI["UI End-to-End Tests (15%)<br/>Critical Revenue & Admin-Sync Flows (Playwright)"]
    API["API & Integration Tests (30%)<br/>Auth, Booking CRUD, Overlap/409, Contract & DB Sync"]
    UNIT["Unit Tests (45%)<br/>Date Math, Night Pricing, Input Validators, Status Enums"]
    E --> UI --> API --> UNIT
```

- **Unit Tests (45%):** Test pure business logic in milliseconds—night-count calculation, `checkout > checkin` validation, fee/total pricing, email/phone regexes, and status normalization (`confirmed`/`cancelled`).
- **API & Integration Tests (30%):** Verify `/auth`, `/booking`, `/ui-api/room`, `/ui-api/message`, and DB constraints (double-booking `409` rejection, auth `401`/`403`, schema/contract, and admin-to-public persistence) without slow browser overhead.
- **UI End-to-End Tests (15%):** Keep lean and focused on high-value user journeys that APIs alone cannot prove—date picker → Price Summary calculation → booking confirmation, contact submission, and admin room price updates appearing on `/`.
- **Manual Exploratory Testing (10%):** Time-boxed charters for UX friction, accessibility (screen-reader labels, alt text), layout/responsiveness, and unexpected state transitions (like session expiry).

---

## 2. Smoke Suite, Regression Suite & Release Checklist

- **Smoke Suite (~5 min, runs on every PR/deploy):**
  1. `GET /ping` returns `201`, `GET /ui-api/room` returns non-empty rooms.
  2. Homepage `/` renders room cards and Check Availability.
  3. Chained API CRUD (`POST /auth` → `POST /booking` → `GET` → `DELETE`).
  4. Admin login (`/admin`) loads `/admin/rooms`.
  5. Contact form submission returns `200`.
- **Regression Suite (~20–30 min, nightly / pre-release):**
  - Full API positive/negative/edge matrix (auth `403`, `PUT`/`PATCH`, date filters, invalid payloads), overlap/double-booking conflict tests, all 35 website test cases (UI/UX/Functional/Edge/Integration/Non-functional), and SQL data integrity checks.
- **Release Checklist:**
  - [ ] Smoke + Regression suites green (0 P0/P1 open defects).
  - [ ] Zero `500` responses on invalid client inputs or expired sessions.
  - [ ] DB constraints verified (no orphaned FKs, unique room numbers, `checkout > checkin`).
  - [ ] Admin room/price edits verified visible on public `/` and `/reservation/:id`.
  - [ ] No secrets/tokens in repo or client bundle; environment variables configured.

---

## 3. Handling Test Data & Flaky Tests in a Shared, Resetting Environment

1. **Self-Contained Data Creation:** Never hardcode existing booking/room IDs (`1`, `2`, etc.) because shared environments reset without warning. Every test creates its own unique room/booking (e.g., `TestUser-${timestamp}` and far-future dates like `2026-12-22..24`) and deletes it in teardown.
2. **API Seeding Over UI Setup:** Create prerequisites (auth tokens, test rooms, bookings) via fast API calls rather than clicking through UI forms, reducing test time and UI flakiness.
3. **Resilience to Resets & Contention:** Use dynamic date offsets per worker/run so parallel or shared testers don't collide on the same room/date range; treat `404` during cleanup as non-fatal if a reset occurred mid-run.
4. **Eliminate Timing Flakiness:** Use Playwright web-first assertions (`expect(locator).toBeVisible()`) and wait on specific network responses (`/ui-api/room`, `/ui-api/booking`) instead of fixed `sleep()` calls.

---

## 4. Top 3 Quality Measures to Track First

1. **Booking & Contact Failure Rate (`4xx`/`5xx` % on `/ui-api/booking` & `/ui-api/message`):** Directly measures whether real guests are blocked from converting or hitting server errors (`500`s).
2. **Escaped Defects & UI/API/DB Mismatch Count per Release:** Tracks how often frontend, API, and database disagree (our highest-risk failure mode at Algohire).
3. **Smoke/Regression Flake Rate & Mean Time to Diagnose:** If automated tests fail randomly due to shared data or timing, engineers stop trusting the suite; keeping flake rate < 2% preserves CI signal.

---

## 5. Five Prioritised Improvements

| Priority | Problem | Proposed Change | Effort vs. Value |
| :---: | :--- | :--- | :--- |
| **1** | **Double-bookings & invalid dates/prices** (`BUG-01`, `BUG-02`, `BUG-07`) | Enforce `checkout > checkin`, `totalprice > 0`, and PostgreSQL `EXCLUDE USING gist` overlap constraint + server-side price calculation. | **Medium effort / Critical value** — eliminates P0 financial & operational failures. |
| **2** | **Admin session expiry & `500` on `/ui-api/report`** (`BUG-03`) | Return `401`/`403` cleanly on expired auth and show an explicit "Session expired" banner in `/admin`. | **Low effort / High value** — stops silent logouts and `500`s. |
| **3** | **Unhelpful raw booking validation errors & missing `<label>`s** (`BUG-09`, `BUG-10`) | Map backend validation errors to specific form fields with `<label>` elements and fix wrong `alt` text / icon `aria-label`s. | **Low effort / High value** — improves conversion and WCAG compliance. |
| **4** | **Website vs. API validation drift** (`BUG-05`, `BUG-06`) | Share validation schemas for phone/email and fix `GET /booking` date filter to use inclusive `>=` / `<=` bounds. | **Low–Medium effort / High value** — ensures UI and API enforce one source of truth. |
| **5** | **Fragile tests on shared resetting environment** | Add CI containerised `restful-booker-platform` (`docker compose`) for isolated PR runs with API test-data factories. | **Medium effort / High long-term value** — removes shared-env flakiness completely. |
