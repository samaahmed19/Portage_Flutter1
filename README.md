# Smart Portage: app (Flutter)

Android, iOS, Web and Windows app of **Smart Portage**: follow-up of children with Down syndrome through the Portage method, from the center to home.
The API lives in [`samaahmed19/Portage_Nodejs`](https://github.com/samaahmed19/Portage_Nodejs).

- Working rules: [`CLAUDE.md`](CLAUDE.md) · Knowledge base: [`docs/reference/00-INDEX.md`](docs/reference/00-INDEX.md) · Changes: [`docs/CHANGES-1.md`](docs/CHANGES-1.md)

## Run locally
```bash
flutter create . --project-name smart_portage --platforms=android,ios,web,windows   # once: adds the platform folders, keeps lib/
python3 tool/l10n/gen.py                     # strings.py → lib/l10n/app_en.arb + app_ar.arb (+ checks)
flutter pub get && flutter gen-l10n
flutter run -d chrome --web-port 8080 --dart-define-from-file=env/dev.json
```
The API must be running on `http://localhost:5000` (see the backend README). On a real phone, set the server address from the sign-in screen (server icon) or build with `--dart-define=API_BASE_URL=http://<your-ip>:5000/api`.

## Checks
```bash
python3 tool/l10n/gen.py      # every l10n key used in lib/ exists in both languages
python3 tool/check_dart.py    # brackets, imports, packages vs pubspec
flutter analyze && flutter test
```

## Structure
`lib/core` (network, session, DI, theme, share actions, widgets) · `lib/features/<feature>/{data,presentation}` · `lib/l10n` (generated from `tool/l10n/strings.py`).
