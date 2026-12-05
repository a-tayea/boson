# boson

## Run

Copy `config/dart_defines.json.example` to `config/dart_defines.json` and set `SUPABASE_PUBLISHABLE_KEY`.

```sh
flutter run --dart-define-from-file=config/dart_defines.json
```

The example URL is `http://127.0.0.1:54321`. On a phone, forward that port with `adb reverse tcp:54321 tcp:54321`.
