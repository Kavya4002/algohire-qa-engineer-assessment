# Part 2: Exploratory Testing Sessions

**Environment:** Windows (`Microsoft Windows NT 10.0.26300.0`), Chrome/Chromium `158.0.0.0` (Playwright MCP), Desktop (`1038×574`), Target: `https://automationintesting.online` (`restful-booker-platform v2.2`), Date/Time: `2026-12-07 17:02–17:08 IST (+05:30)` (plus contact capture at `13:11 IST`).

---

## Session 1: Public Booking, Availability & Contact Flows
- **Time-box:** 45 minutes
- **Charter:** Explore the public room browsing, reservation (`/reservation/:id`), and contact flows to uncover functional, validation, UX, and accessibility defects.
- **Heuristic Used:** **Boundary & State-Based Thinking** (testing empty inputs, reversed date boundaries, URL query manipulation, and form error states).
- **What I Tried:**
  1. Browsed `/` room cards, amenities, footer links, and breadcrumb navigation.
  2. Opened `/reservation/1?checkin=2026-12-10&checkout=2026-12-12`, clicked **Reserve Now**, and submitted empty guest fields.
  3. Manipulated reservation query parameters to reversed dates: `/reservation/1?checkin=2026-12-15&checkout=2026-12-10`.
  4. Submitted the **Send Us a Message** form (`#contact`) with valid fake data.
- **What I Saw & What Surprised Me:**
  - **Negative nights & negative total price in UI:** Reversed URL dates (`checkin=2026-12-15`, `checkout=2026-12-10`) rendered `£100 x -5 nights = £-500`, added `£25` cleaning + `£15` service fee, and displayed **`Total £-460`** (`evidence/EXP-01-negative-nights-price.png`).
  - **Raw backend validation dump on empty submit:** Submitting empty booking fields displayed an unmapped bullet list (`must not be empty`, `size must be between 3 and 18`, `size must be between 11 and 21`, `size must be between 3 and 30`) without naming which field failed (`evidence/EXP-01-booking-validation.png`, `400` on `POST /ui-api/booking`).
  - **Copy-pasted image alt text & broken `#` links:** On `/`, both `Double` and `Suite` room images used `alt="Single Room"`; footer Quick Links (`Home`, `Rooms`, `Booking`, `Contact`) and breadcrumb `Rooms` all pointed to `href="#"`; footer social icon links had no `aria-label` or text.
- **Bugs & Questions Raised:**
  - *Bug:* Negative nights/total price rendered when `checkout < checkin` in URL.
  - *Bug (UX):* Unhelpful raw Bean Validation messages on booking form; missing `<label>` elements (relying only on placeholders).
  - *Bug (A11y):* Duplicate wrong `alt="Single Room"` on Double/Suite cards and unlabeled social icon links.
  - *Question:* Should `/reservation/:id` clamp or reject `checkout <= checkin` on page load before rendering Price Summary?
- **Covered vs. Consciously Skipped:**
  - *Covered:* Public landing page, room cards, reservation form validation, date-bound URL manipulation, contact form.
  - *Consciously Skipped:* Completing a paid/real-looking checkout flow on multiple rooms (avoided polluting shared environment) and mobile viewport resizing (deferred to test case design/later pass).

---

## Session 2: Admin Area (`/admin`) & Public/Admin Sync
- **Time-box:** 45 minutes
- **Charter:** Explore `/admin` authentication, room inventory, messages inbox, and report view, checking how admin data corresponds to the public site.
- **Heuristic Used:** **SFDIPOT** (Structure, Function, Data, Interfaces, Platform, Operations, Time).
- **What I Tried:**
  1. Inspected `/admin` login page before logging in.
  2. Logged in with demo credentials (`admin` / `password`) → landed on `/admin/rooms`.
  3. Navigated to `/admin/message` (`Messages 2`) and then clicked **Report** (`/admin/report`).
- **What I Saw & What Surprised Me:**
  - **Logout button shown while logged out:** On `/admin` login page, the navbar already rendered a clickable `Logout` button before any login occurred.
  - **Admin rooms vs. public site mismatch:** `/admin/rooms` showed `101 (Single, Accessible=true, £100)`, `102 (Double, Accessible=true, £150)`, `103 (Suite, Accessible=true, £225)` (`evidence/EXP-02-admin-rooms.png`). On the public `/` page, `Accessible` and `Room #` are hidden from room cards, while `/reservation/1` displays `Max 2 Guests` for a `Single` room.
  - **Silent session expiry / `403` + `500` on Report:** Clicking **Report** triggered `403` on `/ui-api/auth/validate` and `500` on `/ui-api/report`, silently kicking the user back to `/admin` Login with zero session-expired notification (`evidence/EXP-02-admin-report.png`).
  - **Shared environment reset:** Earlier contact message (`Test Guest`) was no longer in `/admin/message`, which instead showed `James Dean` and `ttt ttt` (`evidence/EXP-02-admin-messages.png`).
- **Bugs & Questions Raised:**
  - *Bug:* `Logout` button visible on unauthenticated `/admin` login page.
  - *Bug:* `/ui-api/report` returned `500` and `/ui-api/auth/validate` returned `403` without displaying a "Session expired" banner.
  - *Question:* Where does `Max 2 Guests` on `/reservation/1` come from when `/admin/rooms` has no guest-capacity field?
- **Covered vs. Consciously Skipped:**
  - *Covered:* Login screen, `/admin/rooms`, `/admin/message`, `/admin/report` navigation, and public-vs-admin data comparison.
  - *Consciously Skipped:* Creating/deleting rooms in `/admin/rooms` and editing `/admin/branding` so shared room data remained intact for other testers.

---

## Session 3: Browser DevTools Network Inspection (UI vs. API Agreement)
- **Time-box:** 45 minutes
- **Charter:** Watch network requests in DevTools during public and admin flows and compare exact JSON API payloads/responses against what the UI renders.
- **Heuristic Used:** **Interface & Data Tour** (comparing API contract vs. rendered DOM/console).
- **What I Tried:**
  1. Monitored `/ui-api/room`, `/ui-api/branding`, `/ui-api/message`, `/ui-api/message/count`, `/ui-api/auth/login`, `/ui-api/auth/validate`, `/ui-api/booking`, and `/ui-api/report`.
  2. Compared raw JSON fields from `GET /ui-api/room` and `GET /ui-api/message` against the rendered UI.
- **What I Saw & What Surprised Me:**
  - `GET /ui-api/room` returns distinct `image` paths (`/images/room1.jpg`, `room2.jpg`, `room3.jpg`) and `type` (`Single`, `Double`, `Suite`), yet the homepage DOM rendered `alt="Single Room"` for all three.
  - `GET /ui-api/room` has **no `maxGuests` / `beds` field** (`{"accessible":true,"features":[...],"roomName":"101","roomPrice":100,"roomid":1,"type":"Single"}`), proving `Max 2 Guests` on `/reservation/1` is hardcoded in the frontend!
  - `GET /ui-api/message` returns `{"id":1,"name":"James Dean","read":false,"subject":"Booking enquiry"}` matching the `Messages 2` badge and inbox rows, while `POST /ui-api/message` accepts non-numeric phone strings (`not-a-phone-12345`) and TLD-less emails (`a@b`) with `200 {"success":true}`.
  - Console logged `400` on `POST /ui-api/booking` (empty form), `403` on `POST /ui-api/auth/validate`, and `500` on `GET /ui-api/report`.
- **Bugs & Questions Raised:**
  - *Bug (UI vs API):* Frontend hardcodes `Max 2 Guests` regardless of room type (`Single` vs `Double`/`Suite`) because the API does not return capacity.
  - *Bug:* `GET /ui-api/report` returns `500 Internal Server Error` when auth expires/is missing instead of `401`/`403`.
- **Covered vs. Consciously Skipped:**
  - *Covered:* Network payloads & status codes for rooms, messages, auth, booking validation, and report.
  - *Consciously Skipped:* `PUT /ui-api/branding` and `DELETE /ui-api/room/:id` mutation calls.
