# ResoDeck

ResoDeck is an open-source, local-first space for habits, goals, everyday items, focus sessions, and expenses. The native SwiftUI app runs on iPhone, iPad, and Mac; an optional Next.js web app can share data through Supabase.

Your native data is stored in SwiftData on the device. Supabase Auth, Postgres, and Realtime are optional sync services; the apps use the publishable key and row-level security, never a service-role key. The Apple targets do not require CloudKit, iCloud, or App Groups.

## Features

- Daily, weekday, weekly, and custom-day schedules; streaks, reminders, snoozing, and quick add.
- Focus timer with configurable focus/break lengths and a 7-day progress and spending review.
- Expense logging, category charts, optional monthly category budgets, and budget threshold alerts.
- Local-first SwiftData with optional Supabase email OTP/password authentication, queued changes, last-writer-wins merging, tombstones, and Realtime updates.
- JSON/CSV data export and import, macOS Command-K search/quick add, widgets, and Shortcuts support.
- Companion web landing page and browser client with Supabase authentication and realtime updates.

## Screenshots

<!-- Replace these placeholders with current app and web screenshots. -->

| Today | Spending | Web |
| --- | --- | --- |
| _Screenshot placeholder_ | _Screenshot placeholder_ | _Screenshot placeholder_ |

## Apple apps

Requirements: macOS with Xcode, Swift, and [XcodeGen](https://github.com/yonaskolb/XcodeGen). A free Personal Team can run the app on your own devices; paid Apple Developer membership is not required for local development.

```sh
cd ResoDeck
xcodegen generate --spec project.yml
open ResoDeck.xcodeproj
```

In Xcode, select `ResoDeckiOS` and an iOS Simulator, or `ResoDeckMac` and **My Mac**, then run. For command-line builds:

```sh
xcodebuild -project ResoDeck/ResoDeck.xcodeproj \
  -scheme ResoDeckiOS \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build

xcodebuild -project ResoDeck/ResoDeck.xcodeproj \
  -scheme ResoDeckMac \
  -destination 'generic/platform=macOS' \
  CODE_SIGNING_ALLOWED=NO build
```

No CloudKit or App Group capability is needed. The widget uses its own local store when it cannot share an App Group container.

## Optional Supabase sync

1. Create a Supabase project and run [`ResoDeck/supabase/schema.sql`](ResoDeck/supabase/schema.sql) in the SQL Editor.
2. Enable email OTP and, if desired, email/password authentication in **Authentication → Providers**. Configure the email templates for the methods you enable.
3. Copy `ResoDeck/ResoDeckConfig/Supabase.local.xcconfig.example` to `ResoDeck/ResoDeckConfig/Supabase.local.xcconfig`. Set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` from the project's API settings. Keep the URL's `//` escaped as shown in the example.
4. Run both app targets and sign in with the same account to sync.

Only a Supabase publishable/anon key is intended for client apps. Never put a `service_role` or secret key in this repository or a client environment. Keep the ignored `Supabase.local.xcconfig` private.

## Web app

Requirements: Node.js and npm.

```sh
cd web
npm ci
cp .env.example .env.local
# Set NEXT_PUBLIC_SUPABASE_URL and NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY if enabling sync.
npm run dev
```

Open [http://localhost:3000](http://localhost:3000). The app remains usable locally without Supabase configuration. For production verification:

```sh
npm run lint
npm run build
```

The web client uses the same three public tables and user-scoped RLS policies as the native app. `.env.local` is ignored; do not use server-only credentials in `NEXT_PUBLIC_*` variables.

## Data and privacy

- SwiftData and browser local storage keep local data available without an account or network.
- Supabase sync is opt-in. The schema enables RLS and restricts rows to the authenticated owner.
- Export JSON or CSV from Settings before importing, and keep exported files in a location you control.
- The schema has `updated_at` and `deleted_at` columns for timestamp-based merges and soft-delete synchronization.

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) for local setup, tests, and pull request guidance. Use the issue templates for bug reports and feature requests. The project is distributed under the [MIT License](LICENSE).
