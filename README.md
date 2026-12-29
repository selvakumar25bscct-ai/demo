# StraySpark

**Feed Together. Care Together. Make Every Life Count.**

StraySpark is a Flutter and Dart application for coordinating community stray animal feeding, volunteer duties, feeding point registrations and approvals, food inventory, supply shortage requests and distributions, notifications, and live database-driven analytics. It supports Android and browser use.

---

## Features

- **Splash & Onboarding**: First-time welcome flow and 4-step onboarding persisted locally.
- **Authentication & Role-Based Authorization**: Login, registration, password reset, and role-protected dashboards for **Administrator**, **Volunteer**, and **Community Member**.
- **User Profiles**: View and update profile details and photo with role and email protection.
- **Feeding Point Registration & Approval**:
  - Community members and volunteers register feeding points with GPS coordinates, animal type, count, feeding requirements, and location photo.
  - Administrators review, filter (`All`, `Pending`, `Approved`, `Rejected`), approve, or reject registrations with review notes.
- **Interactive Map & GPS**: Explore approved active feeding locations with foreground GPS support.
- **Volunteer Management & Feeding Schedules**:
  - Administrators manage volunteer accounts, create once/daily/weekly feeding schedules, and assign active volunteers.
  - Volunteers browse available duties, accept assignments, start tasks, upload proof photos, and submit completion reports.
  - Administrators verify or flag feeding completion reports.
- **Food Inventory Management**: Track stock items, food categories, units, low-stock thresholds, expiry dates, additions, usage, and full transaction movement history.
- **Supply Requests & Distribution**:
  - Volunteers report food shortages by selecting an approved feeding point, food category, item name, quantity, unit, and description.
  - Exact statuses: `Pending`, `Approved`, `Assigned`, `Delivered`, `Rejected`.
  - Administrators approve/reject (with required rejection reason), assign active volunteers, and confirm deliveries.
  - Inventory is **never** deducted on submit or approval — only atomically during confirmed delivery with duplicate-confirmation and negative-stock prevention inside SQLite transactions.
  - Full delivery history recorded in `supply_deliveries` and `supply_stock_movements`.
- **Notifications System**:
  - Persisted database notifications with read/unread state, timestamps, unread badge counts, mark-as-read, mark-all-as-read, and administrator announcements.
  - Automated notifications for new feeding assignments, upcoming/missed schedules, completed duties, report reviews, feeding point submissions/approvals/rejections, supply shortages, approvals/rejections, volunteer delivery assignments, and deliveries.
  - Duplicate notification prevention and role/user scoping.
- **Database-Driven Analytics Dashboard**:
  - Administrator analytics computed strictly from live SQLite records (zero hardcoded production statistics).
  - Weekly and Monthly filters.
  - Metrics for volunteers, approved feeding points, completed/pending/missed duties, feeding location coverage %, supply requests/quantities, inventory health & category summaries, volunteer participation, and bar charts.

---

## Technology Stack

- **Application**: Flutter `3.50+` & Dart `3.14+` (Material Design 3)
- **State Management**: `ChangeNotifier` providers with guarded `ViewState` transitions
- **Local Persistence**: SQLite via `sqflite` on Android and SQLite WebAssembly persisted in IndexedDB in browsers, with foreign-key enforcement, triggers, indexes, and transactional upgrades
- **Maps & Location**: `flutter_map`, `latlong2`, `geolocator`
- **Media & Permissions**: `image_picker`, `permission_handler`
- **Secure Session Storage**: `flutter_secure_storage`, `shared_preferences`
- **Auth Backend (Optional companion Dart package)**: Standalone Dart HTTP server under `backend/`
- **Testing**: `flutter_test`, `sqflite_common_ffi`, `flutter_lints`

---

## Project Structure

```text
lib/
  main.dart                 # App entry point and dependency wiring
  config/                   # Environment config and Material 3 theme
  constants/                # Design tokens and storage keys
  core/                     # Sealed AppException hierarchy and Result<T>
  models/                   # Immutable domain models and SQLite/JSON converters
  services/                 # SQLite schema, DB service, and domain services
  repositories/             # Repository layer returning Result<T>
  providers/                # ChangeNotifier state management
  routes/                   # Named routes and RBAC route guards
  screens/                  # Full-page Material 3 UI screens
  widgets/                  # Reusable shared UI components and charts
  utils/                    # Validators and extensions
android/                    # Android project configuration and manifest
assets/                     # Bundled image and icon assets
backend/                    # Standalone Dart authentication HTTP service
test/                       # Unit, database, widget, and end-to-end workflow tests
```

---

## Installation & Setup

### Prerequisites

- Flutter SDK (`3.50.4` or compatible)
- Dart SDK (`3.14.4` or compatible)
- Android SDK / JDK 17 for building Android APKs, or a supported browser for web use

### Steps

1. Extract the source archive or open the project directory.
2. Fetch dependencies:
   ```bash
   flutter pub get
   ```
3. Run the application:
   ```bash
   flutter run
   ```

   To run in Chrome, use a stable local origin so the browser's IndexedDB data
   remains available on later runs:
   ```powershell
   flutter run -d chrome --web-port 5173
   ```

   The web database is local to that browser origin and does not synchronize
   with other browsers or devices. Browser location access requires permission
   and a secure context (HTTPS or localhost).

---

## Configuration

### Database Configuration

StraySpark uses a persistent, versioned SQLite database (`strayspark.db`) managed automatically by `SqliteDatabaseService` at schema version **10**:

- Foreign keys enabled (`PRAGMA foreign_keys = ON`) with `busy_timeout = 5000`.
- Automatic migrations from versions 1 through 10.
- Core tables: `users`, `auth_user_links`, `feeding_points`, `feeding_schedules`, `volunteer_assignments`, `feeding_reports`, `feeding_report_photos`, `supply_inventory`, `supply_stock_movements`, `supply_requests`, `supply_deliveries`, `notifications`, `activity_logs`.

### Backend / Environment Configuration

Runtime configuration uses compile-time `--dart-define` flags (see `lib/config/app_config.dart`):

```bash
flutter run \
  --dart-define=APP_ENV=production \
  --dart-define=API_BASE_URL=https://your-auth-server.example.com
```

| Flag | Default | Description |
| --- | --- | --- |
| `APP_ENV` | `development` | `development`, `staging`, or `production` |
| `APP_NAME` | `StraySpark` | Display name |
| `API_BASE_URL` | `""` | Base URL for the Dart auth server (HTTPS required in production) |
| `ENABLE_LOGGING` | `true` (dev) | Enables diagnostic logging |

No API keys, passwords, or private signing keys are bundled in this source archive.

---

## Android Permissions

Configured in `android/app/src/main/AndroidManifest.xml`:

- `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` — foreground GPS for feeding point coordinates and map view
- `INTERNET` — map tiles and optional auth API communication
- `POST_NOTIFICATIONS` — Android 13+ notification delivery permission
- `CAMERA` (optional hardware feature) — capturing proof and feeding point photos
- `READ_MEDIA_IMAGES` / `READ_EXTERNAL_STORAGE` (max SDK 32) — selecting images from the gallery

---

## Testing & Verification

Run static analysis:

```bash
flutter analyze
```

Run the full automated test suite (including SQLite persistence, migrations, supply request/distribution atomicity, notifications, analytics, RBAC, and the full end-to-end workflow):

```bash
flutter test
```

---

## Building the Android Release APK

```bash
flutter build apk --release
```

The generated APK is located at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

For store distribution, replace the default debug signing config in `android/app/build.gradle.kts` with your own release keystore kept outside version control.
# c o m p a s s   p l a n i s p h e r e  
 