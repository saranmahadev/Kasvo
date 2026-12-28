# Process

Specs describe the application, tests pin the behaviour, code follows. This is the working agreement of the sibling projects Patty and Moment: strict test-first, small slices, a gate before every phase closes.

## The loop (one pass per slice)

A slice is the smallest usable piece, for example "add a cash expense and see the balance fall".

1. **Spec.** Write or update the feature spec in `specs/features/`. Commit alone: `spec(accounts): ...`.
2. **Red.** Write the tests, named after the criterion IDs (`ACC-1`, ...). Commit: `test(accounts): ...`. This commit is allowed to fail.
3. **Green.** Write the least code that passes. Commit: `feat(accounts): ...`, with the criteria ticked `[x]` in the spec and the roadmap updated. Refactors get their own `refactor:` commit and never change behaviour.
4. **Gate.** Before pushing, all of these pass:
   - `dart format --set-exit-if-changed lib test tool`
   - `flutter analyze` (no issues)
   - `flutter test`
   - `dart run tool/check_manifest.dart`
   - `scripts/spec_check.sh` (every `[x]` criterion has a test)
5. **Push** after each green slice.

If the code must differ from a spec or a design board, change the spec first in its own commit. They never disagree.

## Spec format

Each feature file: purpose, screens, data, edge cases, numbered criteria.

```
- [x] ACC-1 Done and tested
- [ ] ACC-2 Todo
- [?] ACC-3 Built but unverified (needs a device, an emulator or a real person)
```

## Phase exit gate

A phase closes only when its exit gate in `ROADMAP.md` is met and the full gate above passes, plus `flutter build apk --debug`. Then: update `CHANGELOG.md`, tag `phase-N` (tags may not reach the remote from a cloud session; say so in the report), and report: what works, what the tests cover, what is `[?]`.

## Git

- One working branch. No other branch, pull request, merge or force-push unless asked.
- Conventional Commits: `type(scope): summary`, imperative, 72 characters or fewer. Types: `feat fix test refactor spec docs chore ci build`.
- Never commit generated `*.g.dart` files, keys or user data.

## Rules (enforced by tests where possible)

- No network permission, analytics or tracking. `tool/check_manifest.dart` and `scripts/check_apk_permissions.sh` guard it.
- Screens never write a colour; they read `KasvoTokens`.
- Money is stored and calculated in integer minor units.
- Every number on screen comes from stored data; every device-facing package sits behind an interface with a fake in `test/`.
- A new kind of record goes into backup and delete-everything before it can be created in the UI; money movements also go into CSV export.
- Migrations are additive; never drop user tables.
- Anything not verifiable in the container (device, biometrics, Keystore) is marked `[?]`.

## Checkpoints

Report at the end of each phase. Stop and ask only for real decisions, recorded in `specs/decisions/`.

## Release flow

Work happens on a branch and reaches `main` through a pull request that passes CI. Publishing APKs is added in the release phase, and only when the owner asks.
