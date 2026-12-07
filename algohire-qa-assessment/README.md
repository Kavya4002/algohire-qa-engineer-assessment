# Algohire Technologies — QA Engineer Take-Home Assessment

## Walkthrough Video

- **Link:** `<ADD_GOOGLE_DRIVE_OR_LOOM_LINK_HERE>` _(≤ (https://www.loom.com/share/82d7236f8a634ae7bc62a623fbc24b5d))_

## Scope & Targets Tested

- **Web Application (Parts 1, 2, 3, 6, 7 & Bonus):** `https://automationintesting.online` (hosted `restful-booker-platform v2.2`, public booking site + `/admin` portal)
- **Booking API (Parts 4, 6):** `https://restful-booker.herokuapp.com` (documented at `/apidoc/index.html`)
- **SQL Verification (Parts 5, 6):** PostgreSQL schema & dataset (`2026-03-01 00:00` treated as "now")

## Test Environment

- **OS:** Windows (`Microsoft Windows NT 10.0.26300.0`, Win64 x64)
- **Browser:** Chromium / Chrome `158.0.0.0` (Playwright, Desktop `1038×574`)
- **Runtime & Tools:** Node.js `v24.14.0`, Newman (Postman CLI), Playwright Test `1.50.0`, PGlite (PostgreSQL), Git `2.45.2`
- **Test Date/Time:** `2026-12-07 12:42–17:30 IST (+05:30)`

## Repository Index

| # | Deliverable                                                      | Path                                                                                       |
| :- | :--------------------------------------------------------------- | :----------------------------------------------------------------------------------------- |
| 1 | Index, scope, environment, video link & AI note                  | [README.md](./README.md)                                                                    |
| 2 | Full assessment report (Parts 1, 2, 4, 5, 6, 7)                  | [report/report.pdf](./report/report.pdf)                                                    |
| 3 | Test case spreadsheet (35 cases + top 8 marked)                  | [test-cases/test-cases.xlsx](./test-cases/test-cases.xlsx)                                  |
| 4 | Postman collection (18 requests) & sanitized env                 | [api/collection.json](./api/collection.json), [api/environment.json](./api/environment.json) |
| 5 | SQL queries (MySQL 8+ compatible) & data audit with explanations | [sql/queries.sql](./sql/queries.sql)                                                        |
| 6 | Evidence (screenshots, req/resp logs, SQL outputs)               | [evidence/](./evidence/)                                                                    |
| 7 | Bonus Playwright automation suite & README                       | [automation/](./automation/), [automation/README.md](./automation/README.md)                 |
