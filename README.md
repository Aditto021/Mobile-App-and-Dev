# FeriWala

A refined Flutter shopping demo with a Bangladeshi cycle-vendor identity, quiet violet and champagne surfaces, and high-refresh-rate Android support.

## Final submission (CSE 464, Group G-10)

| What | Where |
|---|---|
| Final report (Word, editable) | [`submission/report/FeriWala_Final_Report_G-10.docx`](submission/report/FeriWala_Final_Report_G-10.docx) |
| Report LaTeX source | [`submission/report/latex/`](submission/report/latex/) (`main.tex`, chapters, figures) |
| Presentation (10 HTML slides) | [`submission/presentation/index.html`](submission/presentation/index.html): download the folder and open `index.html` in Chrome (F full screen, arrow keys, N speaker notes) |
| Web shop | https://feriwala.web.app |
| Android app download | https://feriwala.web.app/get |
| Admin dashboard | https://feriwala-admin.web.app |

## Run and verify

Use Flutter 3.47.7 / Dart 3.13.5 and Java 21. Run `flutter pub get`, `flutter analyze`, `flutter test`, then `flutter run`.

The catalogue ships with the app; product photos need internet. Accounts, carts, wishlists and orders are stored in Google Firebase (below); without internet the app still works on the device and syncs later. Payment methods are demonstrations: no money is charged.

## Backend (Firebase)

The app uses the Firebase project `feriwala-g10-shop` (Firestore in Mumbai, asia-south1):

| Firebase | What it holds |
|---|---|
| Authentication (email/password) | Shopper accounts. Mobile numbers sign in as `<01XXXXXXXXX>@phone.feriwala.app` behind the scenes |
| `products/{id}` | Catalogue with live stock and sold counts (seeded from `assets/data/products.json`) |
| `users/{uid}` | Profile, delivery address, saved cart, voucher and wishlist |
| `users/{uid}/orders/{FWxxxxxxxx}` | Orders with status: placed → confirmed → shipped → delivered, or cancelled |
| `admins/{uid}` | Who may use the admin dashboard (the owner account always may) |

Checkout runs in one Firestore transaction: it checks stock, writes the order, lowers stock and empties the cart. `firestore.rules` lets shoppers touch only their own data, lets a checkout only lower stock, and lets only admins change an order's status or edit products. The app stays offline-first: changes show at once, are saved on the device, and sync when there is a connection.

`--dart-define=BACKEND=firebase` is the default; `BACKEND=rest` uses the Dart REST server in `server/` (`dart run bin/server.dart`, port 8090, set `API_URL` for a phone) and `BACKEND=off` keeps everything on the device.

### Admin dashboard

A separate Flutter web app (`lib/admin/`) for the shop team, live at **https://feriwala-admin.web.app**:

- **Overview**: revenue, orders waiting for confirmation, customers, low stock, 14-day revenue chart, orders by status.
- **Orders**: every shopper's orders live, filter and search, open one to confirm, ship, deliver or cancel it (cancelling puts the stock back). The shopper's Orders screen shows the new status.
- **Products**: search, add, edit price/discount/stock/photo, delete.
- **Customers**: accounts with orders and spend; "Make admin".
- **Admins**: who has access; remove access.

Sign in with the owner account `catalogue-admin@feriwala.app` (its password is in `../keys/firebase-catalogue-admin.txt`, outside Git), then make team members admins from the Customers page after they sign up in the app.

### Set up and deploy

```
firebase login
node tool/seed_firestore.mjs                 # creates the owner account, uploads missing products (--reset rewrites all)
./scripts/deploy_firebase.ps1                # builds the web shop + admin, deploys rules, indexes, auth and hosting
./scripts/deploy_firebase.ps1 -Only admin    # just the dashboard
```

The web shop is served at https://feriwala.web.app (privacy policy and account deletion pages at `/legal/...`, copied from `docs/` on deploy) and can be installed from the browser (it always loads the newest version). https://feriwala.web.app/get is the page to share: it downloads the newest Android APK (which then updates itself) or installs the web app. The old address feriwala-g10-shop.web.app forwards there. The /get page is styled with Tailwind CSS: after editing `web/get.html`, rebuild `web/get.css` with the command at the top of `tool/tailwind/tailwind.config.js`. `lib/firebase_options.dart` and `android/app/google-services.json` hold the public client config (safe to commit; access is controlled by the rules).

## Google Play

The default build is the Google Play build: no self-updater, no install-packages permission, https only, signed with the upload key in `android/key.properties` (kept out of Git; see `store/PLAY_STORE.md`).

```
./scripts/build_play.ps1
```

It writes a verified `.aab` to `release/play/` (add `-Version 1.3.19+124` to match a phone release). `store/PLAY_STORE.md` has the listing text, Data safety and content-rating answers, screenshots, feature graphic and icon. The privacy policy and account-deletion pages live in `docs/` and are served at https://feriwala.web.app/legal/...; the app shows the same policy under Account → Privacy policy and deletes accounts under Account → Delete account.

**Look.** The app always opens in the dark look (deep space); the Dark mode switch under Account changes to the light look (the logo colours) until the app is closed; all colours come from `AppColors` in `lib/core/theme/app_theme.dart`.

**Logo.** The source logo is `tool/brand/feriwala_logo.webp`. `flutter test tool/gen_icons_test.dart` turns it into the in-app logo (`assets/brand/logo_emblem.png`, shown as a still cream tile), the launcher, web and splash images, and the Play icon and feature graphic; then run `dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`.

## Build a signed APK (direct download)

Run `flutter build apk --release -P sideload=true --dart-define=SIDELOAD=true`, then `./scripts/package_release.ps1 -SkipBuild` (or let the script build it). Only this build contains the in-app updater.

The packaging script verifies the package identity, version, original signing certificate, and APK alignment. It writes a SHA-256 checksum and update manifest and keeps only the current APK in `release/`. Android 7.0 or later is required. APKs and signing keys are excluded from source control.

Preserve the existing signing keystore. The direct-install app currently uses the original Android debug certificate; the Google Play build uses its own upload key instead. A different signing key cannot update existing installations.

## Publish online updates

The app checks public GitHub Releases on storefront launch/resume, at most once every 15 minutes. Account > App updates checks immediately. Downloads are verified by size, checksum, package, version, Android compatibility, and signing certificate before Android opens its installation confirmation.

The Android release workflow runs on pushes to main or manual dispatch. Configure repository secret `ANDROID_KEYSTORE_BASE64` with the EXISTING signing keystore encoded as Base64. Optional secrets are `ANDROID_STORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, and `ANDROID_KEY_ALIAS`; when omitted, existing debug-keystore defaults are used. Never commit signing material.

Every push to `main` that changes the app becomes an update; edits to Markdown, `docs/`, `store/` or `server/` do not. The workflow numbers the build itself (in its own copy of `pubspec.yaml`): version code = pubspec code + 100 + run number, and the patch number grows the same way (1.3.0 → 1.3.6, 1.3.7 …). The first line of the commit message becomes the update note phones show. It tests, builds, verifies, uploads a draft release, and publishes after both the APK and metadata have uploaded. Phones see it on the next app launch or resume (checked at most every 15 minutes) and install it with one tap plus Android's confirmation. Raise `version:` yourself only for a new major or minor version. The repository must be public for phones to read the feed. The workflow never changes repository visibility.

For manual publishing, authenticate with `GITHUB_TOKEN` (Contents: write), then run `./scripts/publish_release.ps1`. The feed remains unavailable until a release is published. Editing source files alone does not change an installed app.

## Product catalogue

`assets/data/products.json` holds 210 real products across 14 categories: phones, laptops, gadgets, tablets, watches, smartwatches, fragrance, beauty, skin care, men's and women's fashion, bags, jewellery and shoes. Each product keeps its price in Taka, discount, rating, number of ratings, units sold, seller, ship-from city, spec highlights and product photo (loaded from a remote image server).

`node tool/build_catalogue.mjs` rebuilds the file from saved public search results in `.catalogue-cache/` (not committed). It drops replicas and off-topic results, mixes sellers, and tidies the titles. With `--fetch` it can request missing searches, slowly, and it stops at once if the source site asks for a bot check.

## Design and validation

- The splash decodes the logo before the main reveal and requests high refresh rate after the first frame.
- The default background avoids live shader compilation during startup. Live motion remains optional.
- Product images decode near their displayed size. Tabs use repaint boundaries and inactive tickers pause.
- Reduced-motion settings are supported by the splash, page transitions, onboarding illustration, and success celebration.
- Tests cover the backend end to end (in-process, through Dio), persistence, malformed saved data, validation, update prompts, and 13 screens at normal and 140% text size.
- Local visual previews are generated in `build/qa/`. Remote images use offline placeholders in tests.

Physical-device checks are still needed for sustained 120 fps and installation through a live update feed. Hardware, thermal limits, and Android settings determine actual frame rate.

## Code layout

```
lib/
  main.dart, app.dart   entry point and MaterialApp
  core/                 brand config, theme, validators, formatters, services
  data/api/             ShopBackend interface, REST client (Dio)
  data/firebase/        Firebase backend (Auth + Firestore)
  data/models/          Product, Review, Category, CartItem, Order
  data/state/           Shop — all app state (Provider + shared_preferences + backend sync)
  admin/                admin dashboard web app (admin_main.dart, pages/, data/)
  features/<name>/      one folder per screen group
  shared/widgets/       reusable glass, product, logo and background widgets
server/                 optional REST backend (bin/server.dart, lib/src/, test/)
firestore.rules, firestore.indexes.json, firebase.json   Firebase security rules and deploy config
tool/seed_firestore.mjs  uploads the catalogue to Firestore
```

Every Dart file opens with a `/// MODULE:` header naming the module and its classes.
