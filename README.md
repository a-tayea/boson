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
