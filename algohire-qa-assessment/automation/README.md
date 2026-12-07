# Bonus Automation Suite (Playwright)

Automates 3 high-value test cases from Part 3 (`TC-10`, `TC-12`, `TC-16`) against `https://automationintesting.online`:
1. **`TC-10`** — Public contact form submission, HTTP `200` verification, and confirmation UX.
2. **`TC-12`** — Reservation Price Summary calculation (`£100 x 2 nights + £25 + £15 = £240`).
3. **`TC-16`** — Admin login flow reading `ADMIN_USERNAME` and `ADMIN_PASSWORD` from environment variables.

## Setup & Run

```powershell
cd automation
npm install
npx playwright install chromium
```

Set credentials via environment variables (never commit secrets):

```powershell
$env:ADMIN_USERNAME = "admin"
$env:ADMIN_PASSWORD = "password"
npm test
```
