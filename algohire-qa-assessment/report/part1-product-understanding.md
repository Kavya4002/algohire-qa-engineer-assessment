# Part 1: Product Understanding — Shady Meadows B&B (`automationintesting.online`)

**Product:** Shady Meadows B&B (`restful-booker-platform v2.2`) — a bed-and-breakfast web application consisting of a public guest-facing site (`/`) and an authenticated owner/staff portal (`/admin`), backed by JSON APIs (`/ui-api/...`).

---

## 1. Users & Their Goals

| User Type | Access Area | Main Goals |
| :--- | :--- | :--- |
| **1. Prospective Guest (First-Time Visitor)** | Public site (`/`, `/reservation/:id`) | Check room availability for desired dates, compare room types/amenities/nightly rates (Single £100, Double £150, Suite £225), submit a reservation, or ask a pre-booking question via the Contact form. |
| **2. Returning / Modifying Guest & Accessibility-Focused Traveler** | Public site (`/`, `#contact`, `#rooms`) | Confirm accessibility or amenity details (e.g., wheelchair access, WiFi, TV, Safe), verify location/contact details, and reach the owner regarding special requests, late check-in, or cancellations/refunds. |
| **3. B&B Owner / Admin** | Admin portal (`/admin`) | Authenticate securely, create/update/delete room inventory and pricing, review and manage incoming bookings, read and track guest contact messages, and ensure changes sync accurately to the public site. |

---

## 2. Core Flows

```mermaid
flowchart LR
    subgraph Public ["Public Site (/)"]
        A["Browse Rooms & Amenities"] --> B["Check Availability (Check In / Check Out)"]
        B --> C["Open /reservation/:id & Submit Booking"]
        A --> D["Submit 'Send Us a Message' Form"]
    end

    subgraph Admin ["Admin Area (/admin)"]
        E["Admin Login"] --> F["Manage Rooms (Create / Edit / Delete)"]
        E --> G["Manage Bookings (View / Update / Cancel)"]
        E --> H["Manage Messages (Read / Mark Read / Delete)"]
    end

    F -. "Syncs inventory & rates" .-> A
    C -. "Creates booking record" .-> G
    D -. "Delivers message to inbox" .-> H
```

1. **Browsing Rooms & Availability:** Guest views room cards (`Single`, `Double`, `Suite`), amenities, and nightly prices on `/`, or enters `Check In` and `Check Out` dates and clicks **Check Availability** to filter/select dates before navigating to `/reservation/:id?checkin=...&checkout=...`.
2. **Booking a Room:** Guest selects dates, enters personal/contact details on the reservation page, and submits a booking request (`POST /ui-api/booking`), receiving confirmation or a conflict/validation error.
3. **Contacting the Owner:** Guest fills out **Send Us a Message** (`Name`, `Email`, `Phone`, `Subject`, `Message`) and submits (`POST /ui-api/message`), which routes the inquiry to the admin inbox.
4. **Admin — Managing Rooms, Bookings & Messages:** Owner logs in at `/admin`, adds or edits rooms (type, number, accessibility, amenities, price), views/manages room bookings, and reads/deletes guest messages.

---

## 3. Top 5 Risks (Ranked by Business & Guest Impact)

1. **Rank 1 — Double-Booking / Overlapping Confirmed Stays (Critical):**
   - *Why it hurts:* Allowing two guests to book the same room for overlapping dates guarantees an operational crisis at check-in, forced cancellations, refunds, and severe reputation damage.
2. **Rank 2 — UI, API & Database Disagreement / Silent Validation Bypass (High):**
   - *Why it hurts:* If the API accepts invalid data the UI blocks (e.g., `checkout <= checkin`, negative/zero prices, malformed phone/email) or admin room edits fail to propagate to the public site, guests see stale availability/prices and downstream reporting/billing breaks.
3. **Rank 3 — Pricing & Payment Calculation Errors (High):**
   - *Why it hurts:* Trusting client-supplied totals, miscalculating nights (e.g., checkout day or cross-month stays), or double-charging/failing to reconcile payment status with booking status causes direct financial loss and chargebacks.
4. **Rank 4 — Broken Booking or Contact Submission / Missing Feedback (Medium-High):**
   - *Why it hurts:* Unclear error messages, silent failures, or slow/unresponsive forms cause prospective guests to abandon bookings, directly reducing occupancy and revenue.
5. **Rank 5 — Admin Authentication / Authorization & Data Exposure Gaps (Medium-High):**
   - *Why it hurts:* Weak access control on `/admin` endpoints or missing/ambiguous auth responses (`403` vs `401`, `200` on bad credentials) risks unauthorized modification/deletion of rooms, bookings, or guest contact messages.

---

## 4. Assumptions & Questions for the Product Owner

### Assumptions
- Checkout day frees the room for a new guest checking in that same day (standard hotel night-based `[checkin, checkout)` logic).
- Only one confirmed booking should exist per physical room per night.
- Guest contact messages and bookings must be persisted reliably and visible immediately in `/admin`.
- Admin updates to room details or pricing should reflect on the public site without requiring a manual cache clear or restart.

### Questions for the Product Owner
1. **Booking & Pricing Rules:** Are prices strictly `nights × price_per_night`, or are there weekend rates, taxes, or minimum/maximum stay limits? Is same-day check-in/check-out (0 nights) ever valid?
2. **Cancellation & Refund Policy:** When a booking is cancelled, should the room immediately become available on the public site, and is a refund record automatically created if a deposit was captured?
3. **Timezones & Cutoffs:** Which timezone governs `checkin`/`checkout` dates and "same-day" booking cutoffs (hotel local time vs. UTC)?
4. **Contact Form Expectations:** What exact phone number formats (international `+` codes, lengths) and email rules should both the UI and `/ui-api/message` enforce consistently?
5. **Accessibility & Compliance:** Which WCAG level (e.g., WCAG 2.1 AA) is required for public booking and contact flows, and are there retention/redaction rules for guest PII?
