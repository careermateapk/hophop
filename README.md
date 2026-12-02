# HopHop — share the ride, split the cost

Carpool app (like BlaBlaCar) for India: city-to-city rides and daily office commute. Passengers pay drivers directly in cash/UPI.

| Part | Folder | Stack |
| --- | --- | --- |
| App (passengers + drivers) and HopHop Admin app | `app/` | Flutter (Android). `--dart-define=APP=admin` builds the admin app |
| Server | `server/` | Cloudflare Worker + D1 database, no npm packages at runtime |
| Privacy Policy, Terms, Delete-account page | `legal/` | Markdown → `node legal/build.mjs` makes the web pages and the in-app copy |
| Setup guide | `docs/SETUP_FROM_PHONE.md` | Google login, Cloudflare, Ola Maps |

## Features (v1)
- Google login, profile (mobile, gender, DOB 18+, photo), English / Hindi
- Search rides (city to city or office commute), date strip, filters (earliest, cheapest, instant, ladies-only)
- Place suggestions by typing (Ola Maps if a key is set, otherwise a built-in list of Indian cities). No map screen
- Book instantly or send a request; driver accepts/declines; cancel; seats are counted per date
- Driver verification: masked Aadhaar (front/back + last 4 digits), PAN (photo + number), DL (front/back + number), optional RC, car details. Admin approves in the Admin app
- Offer a ride: stops, city ride with date, or commute with weekdays + optional return ride, seats, price, instant/review, preferences, ladies-only (women drivers)
- My trips (as driver / as passenger), chat per booking, call after confirmation
- Trip safety: share a Google Maps location link to emergency contacts (WhatsApp/SMS), SOS (hold 3 s → call 112 + SMS location)
- Ratings and reviews both ways, report, block, notifications, earnings per month, help & support chat, delete account
- Admin app: dashboard, driver document review (approve / reject / remove), reports, users (block), support replies

## Server API
All under `/api`. Tests: `npm test` (runs the API on a SQLite copy of D1).

## Build
GitHub Actions (`.github/workflows/app.yml`) builds and signs `HopHop.apk` and `HopHop-Admin.apk` on every push to `app/` and publishes them under **Releases**. Server tests run in `server.yml`; Cloudflare deploys the Worker from this repo.

## Before the Play Store
- Make a new upload key (not in this repo) and use Play App Signing; add Play's SHA-1 to the Google Android client.
- Privacy Policy URL: `https://<worker>/privacy`, account deletion URL: `https://<worker>/delete-account`.
