# boson

## Run

Copy `config/dart_defines.json.example` to `config/dart_defines.json` and set `SUPABASE_PUBLISHABLE_KEY`.

```sh
flutter run --dart-define-from-file=config/dart_defines.json
```

The example URL is `http://127.0.0.1:54321`. Cleartext for that HTTP URL is allowed in debug builds only. On a phone, run this in PowerShell after `supabase start` is healthy and the phone is authorized, and again after the cable is replugged or the phone reboots:

```powershell
adb reverse tcp:54321 tcp:54321
```

## Local Supabase

The Supabase CLI is pinned to 3.5.0. CI installs that exact version and talks only to the local stack.

```sh
supabase start
supabase test db
bash supabase/tests/concurrency.sh
supabase stop
```

These commands use the local database. The concurrency script needs that stack running. `--remote` is the v3 flag for a hosted project. Hosted setup comes in a later milestone.

## Order status

Dashboard changes may only move `pending → confirmed → shipped → delivered`. A dashboard cancel is blocked by the status trigger. Users cancel only through `cancel_order`, and only while the order is pending.
