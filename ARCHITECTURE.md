# StraySpark Architecture Guide

This document defines the folder layout, separation of concerns, naming conventions, and reusable Dart/Flutter coding patterns for **StraySpark**.

## Folder Structure

```text
lib/
  main.dart                 # Application entry point (StraySparkApp)
  config/                   # Environment config and Material 3 theme
    app_config.dart
    app_theme.dart
    config.dart
  constants/                # Compile-time constants and storage keys
    app_constants.dart
    storage_keys.dart
    constants.dart
  core/                     # Framework-level primitives (errors, Result)
    errors/app_exception.dart
    result/result.dart
    core.dart
  dev/                      # Explicitly temporary UI preview fixtures only
    dashboard_preview_data.dart
  models/                   # Pure immutable domain/data models
    base_model.dart
    activity_log_model.dart
    dashboard_role.dart
    feeding_point_model.dart
    feeding_report_model.dart
    feeding_schedule_model.dart
    model_converters.dart
    notification_model.dart
    supply_inventory_model.dart
    supply_request_model.dart
    supply_stock_movement_model.dart
    user_model.dart
    profile_activity.dart
    user_role.dart
    volunteer_assignment_model.dart
    models.dart
  services/                 # Low-level DB, network, and platform contracts
    database_service.dart
    sqlite_database_service.dart
    database_schema.dart
    sqlite_entity_service.dart
    user_service.dart
    profile_activity_service.dart
    feeding_point_service.dart
    schedule_service.dart
    assignment_service.dart
    feeding_report_service.dart
    supply_service.dart
    notification_service.dart
    activity_log_service.dart
    onboarding_storage_service.dart
    services.dart
  repositories/             # Data access layer returning Result<T>
    base_repository.dart
    sqlite_repository.dart
    user_repository.dart
    profile_repository.dart
    feeding_point_repository.dart
    schedule_repository.dart
    assignment_repository.dart
    feeding_report_repository.dart
    supply_repository.dart
    notification_repository.dart
    activity_log_repository.dart
    onboarding_repository.dart
    repositories.dart
  providers/                # UI-independent state management (ChangeNotifier)
    base_provider.dart
    feeding_point_provider.dart
    onboarding_provider.dart
    profile_provider.dart
    supply_inventory_provider.dart
    providers.dart
  routes/                   # Named routes and centralized route generation
    app_routes.dart
    app_router.dart
    routes.dart
  screens/                  # Full-page UI screens
    home_screen.dart
    login_screen.dart
    registration_screen.dart
    forgot_password_screen.dart
    reset_password_screen.dart
    role_selection_screen.dart
    dashboard_role_selection_screen.dart
    dashboard_screen.dart
    profile_screen.dart
    feeding_point_screen.dart
<<<<<<< HEAD
    feeding_point_approval_screen.dart
=======
    food_inventory_screen.dart
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
    onboarding_screen.dart
    splash_screen.dart
    welcome_screen.dart
    screens.dart
  widgets/                  # Reusable stateless/shared UI components
    app_scaffold.dart
    app_button.dart
    app_card.dart
    app_confirmation_dialog.dart
    app_empty_state.dart
    app_error_state.dart
    app_loading_indicator.dart
    dashboard_bar_chart.dart
    brand_mark.dart
    onboarding_illustration.dart
    auth/                    # Shared authentication form components
    widgets.dart
  utils/                    # Pure helper functions and BuildContext extensions
    extensions.dart
    validators.dart
    utils.dart
```

## Layer Dependency Rules

```text
UI (screens / widgets)
  -> State (providers)
    -> Data Abstraction (repositories)
      -> Infrastructure / DB (services)
```

- **UI (`screens/`, `widgets/`)** must never import database drivers or `services/` directly.
- **Providers (`providers/`)** hold application state and call `repositories/`, exposing `ViewState` (`initial`, `loading`, `ready`, `error`).
- **Repositories (`repositories/`)** coordinate `services/` and map raw errors into `AppException` wrapped inside `Result<T>`.
- **Services (`services/`)** encapsulate database, storage, network, and platform APIs behind abstract interfaces.
- **Models (`models/`)** remain immutable Dart classes with database-row and
  JSON serialization, validation, and zero UI/driver imports.
- **Core / Constants / Utils** contain shared, side-effect-free primitives usable across layers.

## Visual Design System

- `AppTheme.light()` and `AppTheme.dark()` define the Material 3 component themes.
- `AppColors` is the source of truth for the StraySpark palette; widget styling
  should use the active `ColorScheme` rather than hard-coded colors.
- `AppConstants` provides reusable spacing, radius, icon-size, and control-height
  tokens.
- Typography uses Flutter's platform Material typeface; add and declare bundled
  fonts only when the product requires custom typography.

## Onboarding Flow

- The splash screen reads completion state through `OnboardingProvider`,
  `OnboardingRepository`, and `OnboardingStorageService`.
- First-time users see the welcome screen and four swipeable onboarding steps.
  Skip and Get Started persist completion before navigating to the existing home
  screen; returning users go directly to home.

## Authentication UI

- The welcome screen links to login and registration; authentication routes are
  registered centrally in `AppRouter`.
- Login, registration, forgot-password, reset-password, and role-selection
  screens use `AuthProvider` and `AuthRepository` to call the Dart auth server.
  Public registration can assign only Volunteer or Community Member; account
  role selection never offers Administrator.
- `backend/` is a standalone Dart HTTP service. It owns auth accounts, bcrypt
  password hashes, one-use recovery codes, and revocable expiring sessions in a
  server-side SQLite database. Only a token is persisted in
  `flutter_secure_storage`; startup validates that token with the server.
- Password recovery sends a time-limited code through configured SMTP. Without
  SMTP settings, recovery returns an explicit unavailable response without
  revealing whether an email belongs to an account. Admin account creation is
  a trusted server-side CLI operation; admin role changes require an active
  administrator session and are checked by the server.
- `AppRouter` guards dashboard routes by the server-validated account role and
  redirects unauthorized deep links to the account's own dashboard. Logout
  clears local token storage and revokes the server session. Production builds
  require HTTPS; local HTTP is enabled only in the Android debug manifest.
- Profile name, phone, and address updates and profile-photo reads/uploads use
  authenticated, self-scoped server endpoints. The server persists contact
  fields and bounded image bytes in the auth SQLite database; role and email
  remain read-only in the profile UI.
- Volunteer history is read from the app's local feeding assignments/reports.
  `auth_user_links` maps a server account UUID to a local user row only when
  its normalized account email matches. No auth password or token is copied to
  this mapping. Device-local activity is not synchronized across devices.

## Persistent Database

- StraySpark uses the already-configured `sqflite` SQLite engine and the
  app-managed database directory (`strayspark.db`)   on Android. On the web,
  `sqflite_common_ffi_web` runs SQLite through WebAssembly and persists the
  database in IndexedDB. Browser data is local to its origin; multi-device
  synchronization requires a network backend.
- `SqliteDatabaseService` lazily opens and shares one connection, enables
  foreign keys and a busy timeout, supports idempotent close/reopen, and
  exposes the database to repositories. `DatabaseSchema.version` and its
  numbered upgrade callback own schema evolution.
- All tables use auto-incrementing `INTEGER` primary keys and foreign keys.
  Timestamps are UTC ISO-8601 `TEXT`; `created_at` defaults are database
  generated and `updated_at` triggers keep mutable records current.
- Schema tables and relationships:
  - `users`: required full name, case-insensitive unique email, unique phone,
    password hash, role, status, and timestamps.
  - `auth_user_links`: maps a server account UUID to an optional local user
    row, with unique mapping constraints and a foreign key that clears the
    local link if that user is removed.
  - `feeding_points`: creator user and optional server-account ID, required
    name/address/animal type/feeding requirements, animal count, optional
    bounded latitude/longitude pair and location-photo bytes, approval status,
    rejection reason, operational status, and timestamps.
  - `feeding_point_approval_history`: feeding point, reviewing administrator,
    previous and resulting approval/operational statuses, optional rejection
    reason, and decision timestamp.
  - `feeding_schedules`: feeding point, creator, required start/end times,
    optional notes, status, and timestamps.
  - `volunteer_assignments`: schedule, volunteer, assigning user, status,
    assigned time, and timestamps.
  - `feeding_reports`: one report per assignment, reporter, outcome,
    optional notes/food quantity/photo, reported time, and timestamps.
  - `supply_inventory`: feeding point, item/category, nonnegative quantity/unit,
    low-stock threshold, optional expiry date, updater, and timestamps.
  - `supply_stock_movements`: item snapshot, addition/usage amount and resulting
    balance, acting user, optional notes, and timestamp. Deleted zero-stock
    items keep their movement history through nullable item references.
  - `supply_requests`: feeding point, requester/reviewer, item quantity/unit,
    status, optional notes, request/resolution times, and timestamps.
  - `notifications`: recipient, category, required title/body, optional
    polymorphic related-record pair, read time, and creation time.
  - `activity_logs`: optional actor, action, polymorphic entity reference,
    optional details, and creation time.
- Unique constraints prevent duplicate emails/phones, duplicate assignments
  for one schedule and volunteer, duplicate reports per assignment, and
  duplicate inventory entries per point/item/unit. Foreign-key indexes support
  dashboard joins, schedule lookups, notifications, and audit history.
- `sqflite_common_ffi` is dev-only and exercises the same schema with a real
  SQLite engine in tests. `sqflite_common_ffi_web` is used only by the browser
  target; mobile continues using the native `sqflite` engine.
- Domain models convert SQLite integer IDs to string IDs at the application
  boundary and convert persisted timestamps to UTC `DateTime` values.
  `UserModel.toJson()` intentionally omits `password_hash`; it is included only
  in the database row serializer. The app-local SQLite `users` table remains
  part of the domain storage layer; authentication credentials and authoritative
  roles are managed separately by the Dart auth server.
- Feeding point registrations are stored in the same SQLite database. Their
  status is `pending`, `approved`, or `rejected`; editing a submission sends it
  back to `pending`. Administrator review decisions and operational status
  changes are recorded in `feeding_point_approval_history`. Only approved and
  active points can be scheduled; SQLite insert/update triggers enforce this
  constraint. Location photographs are stored as bounded SQLite BLOBs.
  Authenticated accounts are linked to local user rows for existing foreign-key
  relationships using an auth-managed marker, never a copied password or token.
- Inventory schema version 8 adds food categories, expiry dates, and stock
  movement history. Administrators can view all inventory; other active
  signed-in roles see inventory at approved active points. Only active
  administrators can manage items or adjust stock.
  Quantity changes and their movement/audit records commit in one transaction.
  Direct quantity edits are rejected, usage cannot exceed available stock, and
  deletion requires a zero balance.
- `SqliteEntityService<T>` implements typed create/read/list/update/delete
  operations over a fixed table mapping. Domain services bind each model to its
  schema table; `SupplyService` exposes separate typed services for inventory
  and supply requests. Inserts return the database-generated ID and timestamps.
  Updates preserve `created_at`; database triggers maintain `updated_at`.
- `SqliteRepository<T>` validates through its service and returns `Result<T>`.
  Domain repositories bind their service, while `SupplyRepository` exposes
  separate inventory and request repositories. Validation and missing-record
  failures remain `AppException` values; SQLite and row-conversion exceptions
  are surfaced as `StorageException`. Database constraint violations (for
  example duplicate unique values or invalid foreign keys) are not silently
  ignored.

## Dashboard Navigation

- `AppRouter` keeps named routes centralized, including role-specific dashboard
  paths for Administrator, Volunteer, and Community Member.
- `DashboardScreen` provides each role's own bottom-navigation destinations,
  including the authenticated profile;
  role switching and tab changes are local UI state.
- Feeding point registration is available from the dashboard, stores records
  through the provider/repository/service layers, and scopes viewing and edits
  to the submitting account.
- The administrator Feeding points destination loads all submissions, shows
  their submitted details and photographs, and supports approval, rejection
  with a required reason, and active/inactive status changes through the same
  database-backed provider/repository/service layers.
- The dashboard interface selector is a preview, not authorization. Account
  identity, permissions, and live dashboard data require later service work.
- `lib/dev/dashboard_preview_data.dart` contains temporary, immutable UI
  fixtures for the three dashboard previews. It is not a repository or
  production data source; replace it with repository-backed state before
  enabling live dashboard features. Preview values are rendered only in debug
  builds; release builds show an explicit not-connected state.

## Shared UI Components

- `AppButton`, `AppCard`, `AppConfirmationDialog`, `AppLoadingIndicator`,
  `AppEmptyState`, and `AppErrorState` provide reusable themed UI primitives.
- The existing `AuthTextField` is exported from the shared widgets barrel and
  remains the common validated text-input widget; don't add a duplicate field.

## Naming Conventions

| Kind | File Name | Symbol Name |
| --- | --- | --- |
| Constant group | `*_constants.dart` / `*_keys.dart` | `AppConstants`, `StorageKeys` (`abstract final class`) |
| Model | `<entity>_model.dart` | `<Entity>` implementing `BaseModel` |
| Service | `<name>_service.dart` | `<Name>Service` interface + implementation |
| Repository | `<entity>_repository.dart` | `<Entity>Repository` implementing `BaseRepository<T>` |
| Provider | `<feature>_provider.dart` | `<Feature>Provider` extending `BaseProvider` |
| Screen | `<name>_screen.dart` | `<Name>Screen` |
| Shared widget | `<name>.dart` | Descriptive `PascalCase` widget |
| Route table | `app_routes.dart` / `app_router.dart` | `AppRoutes`, `AppRouter` |
| Barrel export | `<folder>.dart` | Re-exports public files in that folder |

## Reusable Coding Patterns

1. **Explicit error handling**: Return `Future<Result<T>>` (`Success<T>` / `Failure<T>`) from repositories and async actions using the sealed `AppException` hierarchy.
2. **Guarded async state updates**: Extend `BaseProvider` and use `runGuarded(...)` so `loading` → `ready`/`error` transitions and disposal checks remain uniform.
3. **Theme & layout consistency**: Use `AppTheme` (Material 3 light/dark), `AppConstants` spacing tokens, `BuildContextExtensions`, and `AppScaffold`.
4. **Centralized routing**: Declare route names in `AppRoutes` and construct routes inside `AppRouter.onGenerateRoute`.
5. **Single source of imports**: Prefer `package:material_ui/material_ui.dart` for Material 3 UI widgets and `package:strayspark/...` absolute imports across layers.
