# CHANGES-11: SOLID and design patterns, round 1 (branch `phase-11-solid-patterns-round1`)

- `lib/features/games/presentation/game_player_page.dart`: the game screens are chosen from a table (`_stepsByType`, type -> list of `_Step`) instead of a `switch`. Unknown types still fall back to "say it". Open/closed: a new game type is one `_Step` class and one line.
- Status: syntax-checked only (no Flutter SDK in this environment). Run `flutter analyze` and `flutter test` on the team machine.
- `docs/PROJECT-TRUTH.md` and `docs/DOCS-INDEX.md` synced. Details and the book section 5.7 are in `Portage_Nodejs/docs/CHANGES-11.md`.
