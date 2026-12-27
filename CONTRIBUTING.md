# Contributing

Thanks for helping improve ResoDeck. Keep changes focused, preserve offline use, and never commit credentials or personal data.

## Development setup

- Native apps: install Xcode and XcodeGen, then follow the [Apple app setup](README.md#apple-apps).
- Web app: use Node.js and npm, then run `cd web && npm ci`.
- Optional sync: configure Supabase using the schema and local configuration steps in the README. A Supabase project is not needed for local-only work.

## Checks

```sh
cd ResoDeck
xcodegen generate --spec project.yml
xcodebuild -project ResoDeck.xcodeproj -scheme ResoDeckTests \
  -destination 'platform=iOS Simulator,name=iPhone 16' test
```

```sh
cd web
npm run lint
npm run build
```

Use an installed iOS Simulator device name if `iPhone 16` is unavailable. Native builds can use `CODE_SIGNING_ALLOWED=NO`.

## Pull requests

- Explain the user-visible change and how it was verified.
- Add or update focused tests for behavior changes.
- Keep secrets out of source, screenshots, logs, and issue attachments.
- Do not add CloudKit or App Group entitlements as a requirement for local development.
- Update the README when setup or user-facing behavior changes.
