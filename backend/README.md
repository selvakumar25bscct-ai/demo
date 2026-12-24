# StraySpark authentication server

This is a small standalone Dart HTTP service. It owns account credentials,
password reset codes, and server-side sessions in its own SQLite database; the
Flutter app stores only the opaque session token in secure platform storage.

## Run locally

From `backend/`:

```powershell
dart pub get
$env:AUTH_HOST = '0.0.0.0'
$env:AUTH_PORT = '8080'
$env:AUTH_DB_PATH = 'data\strayspark-auth.db'
dart run bin\server.dart
```

`AUTH_HOST` defaults to `127.0.0.1`. Binding to `0.0.0.0` is for trusted local
development networks only. Keep the database file private and backed up.

Password recovery requires SMTP configuration. Supply these environment
variables to enable it; values are intentionally not stored in this repository:

```powershell
$env:SMTP_HOST = '<your SMTP host>'
$env:SMTP_PORT = '587'
$env:SMTP_USERNAME = '<your SMTP username>'
$env:SMTP_PASSWORD = '<your SMTP password>'
$env:SMTP_FROM = '<verified sender email>'
```

Without SMTP configuration, registration and sign-in still work, while recovery
returns an explicit `503` for every address. This avoids falsely claiming a
recovery email was sent or disclosing whether an account exists. SMTP delivery
uses TLS/STARTTLS and rejects insecure fallback.

The Android emulator can reach a development server using
`--dart-define=API_BASE_URL=http://10.0.2.2:8080`. HTTP is permitted only by the
debug manifest; production builds must use HTTPS. Build for production with
`--dart-define=APP_ENV=production` and an HTTPS
`--dart-define=API_BASE_URL=https://<your API host>`. Deploy the server behind a
TLS-terminating reverse proxy and do not expose its plain HTTP listener to the
public internet.

## Administrator provisioning

Public registration accepts only Volunteer and Community Member roles. Create
an Administrator from the trusted server host with:

```powershell
dart run bin\create_admin.dart
```

The command prompts for account details and hides password input. It uses the
same `AUTH_DB_PATH` as the server. Authenticated administrators can change
account roles through the role-management endpoint; the server rejects role
changes from other accounts and prevents demoting the last active administrator.

Sessions expire after seven days and are revocable at logout. Passwords are
hashed with bcrypt; reset codes are random, one-use, stored only as SHA-256
hashes, and expire after 30 minutes. Password reset revokes all sessions for
the account. Never expose SMTP credentials, the server database, or the server
listener to untrusted clients.

Authenticated profile endpoints expose the signed-in account's own name,
phone, address, role, and photo only. Users may update their name, phone, and
address, but cannot change their role or email through profile editing. Photos
are stored in the auth SQLite database, limited to 4 MB, and accepted only as
JPEG, PNG, or WebP. The Flutter profile tab gets role/activity counts from the
device-local SQLite domain database; a local user is linked by matching the
account email, and those historical activity records do not synchronize across
devices.

Before exposing this minimal service publicly, add deployment-level request
rate limits and monitoring for authentication and password recovery endpoints.

Run the server checks with `dart test` from this directory. The test suite uses
an in-memory SQLite database and a fake email sender.
