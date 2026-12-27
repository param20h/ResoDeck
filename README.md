# ResoDeck

**A calm, local-first home for habits, goals, focus, and spending.** ResoDeck is open source and runs on iPhone, Mac, and the web. Use it entirely on-device, or connect your own Supabase project when you want authenticated cross-device sync.

[Open the web app locally](#run-the-web-app) · [See the architecture](ARCHITECTURE.md) · [Contribute](CONTRIBUTING.md) · [MIT License](LICENSE)

> Like ResoDeck? [Star the repository on GitHub](https://github.com/param20h/ResoDeck) and try the web app locally. Make the routines, schedules, focus lengths, category budgets, theme, and personal brief fit the way you work.

## What you can do

- Track habits, goals, and everyday items; check in, snooze, search, and filter by Today, Active, Done, or Snoozed.
- Set daily, weekday, weekly, or custom-day schedules, add notes, and capture items with quick add.
- Run a focus timer for a habit or goal and review the last seven days of progress.
- Record expenses, filter by category or time period, and set monthly limits for supported categories.
- Keep data on-device and use the app offline. Optionally connect Supabase for email sign-in, queued writes, and Realtime sync.
- Export a JSON backup or CSV spending file, choose a light/dark/system appearance, and write a personal focus brief.
- Use the native SwiftUI apps on iPhone, iPad, and Mac, including widgets and supported Shortcuts integrations.

## Screenshots

Replace these placeholders with current screenshots as the app evolves. Remove account details, personal tasks, and private configuration from images before publishing them.

| Today | Spending | Web |
| --- | --- | --- |
| _Add an iOS or Mac screenshot_ | _Add a spending screenshot_ | _Add a landing page or dashboard screenshot_ |

## Web app: pages and how to use them

The web project has two routes. `/app` is one dashboard with four selectable sections, not four separate URLs.

### `/` — Landing page

Explore the feature overview, privacy approach, and open-source links. Use **Open Web App** to enter `/app`, or visit the GitHub repository to inspect the code and star it.

### `/app` — Dashboard

1. **Today** — Check off habits and goals; search and filter the list; add an item from a form or quick-add text; edit, snooze, or remove entries. Review today's progress, your personal brief, and a spending-at-a-glance card.
2. **Spending** — Add, edit, or remove expenses; filter by category and date range; see monthly totals and category-limit progress; export spending as CSV.
3. **Focus & Insights** — Select a habit or goal, choose a focus duration, and start or pause the timer. Completed sessions add focus minutes and today's progress. Review the seven-day completion view, streak summary, category spending, and edit your personal brief.
4. **Settings** — Choose the appearance, adjust supported monthly category budgets, download JSON or CSV data, and manage sign-in.

The web app saves its deck, budgets, theme, and pending sync writes in browser storage. With no Supabase configuration it starts in local mode with sample data. To sync, add your own project URL and publishable key as described below, then sign in. Browser storage is device- and browser-specific; export a backup before clearing site data or moving browsers.

### Personalize your deck

Create routines that match your life: choose a recurrence schedule, category, note, and focus duration; edit your personal brief; tune budget limits for the built-in spending categories; and pick a theme. The web app currently offers the built-in categories Food, Transport, Fitness, Tech, and Other; it does not support creating new expense categories.

## Run the web app

Requirements: Node.js 20 or newer and npm.

```sh
cd web
npm ci
cp -n .env.example .env.local
npm run dev
```

Open [http://localhost:3000](http://localhost:3000) for the landing page and [http://localhost:3000/app](http://localhost:3000/app) for the dashboard. The app works locally without Supabase. To enable sync, set these values in `web/.env.local`:

```dotenv
NEXT_PUBLIC_SUPABASE_URL=https://YOUR_PROJECT.supabase.co
NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

Restart the dev server after changing environment variables. Production checks:

```sh
npm run lint
npm run build
npm run start
```

### Deploy the web app to GitHub Pages

The repository includes a static-export config and a Pages workflow. In GitHub, open **Settings → Pages**, choose **GitHub Actions** as the source, then push a change under `web/` to `main` or run **Actions → Deploy Web to GitHub Pages → Run workflow**. The workflow builds `web/out` and deploys it. After it succeeds, the site is available at `https://param20h.github.io/ResoDeck/` and the dashboard at `/ResoDeck/app/`.

The Pages build intentionally receives no Supabase URL or key, so the public deployment uses local browser storage only. This keeps those values out of GitHub and the deployed bundle. If you later enable Supabase sync, remember that browser apps expose their URL and publishable key to visitors even when supplied as Actions secrets; never use a `service_role` key. For authenticated deployment, also add the deployed `/ResoDeck/app/` URL to Supabase's allowed redirect URLs.

## Run the iOS and macOS apps

Requirements: macOS, Xcode, and [XcodeGen](https://github.com/yonaskolb/XcodeGen). A free Personal Team is sufficient for local device development; the project does not require paid Apple Developer membership, CloudKit, iCloud, or App Groups.

```sh
cd ResoDeck
xcodegen generate --spec project.yml
open ResoDeck.xcodeproj
```

In Xcode, choose `ResoDeckiOS` with an iOS Simulator or `ResoDeckMac` with **My Mac**, then run. Build without signing from the repository root:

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

The widget uses its own local store when it cannot access a shared App Group container.

## Optional Supabase setup

Supabase is optional. Local use does not require an account or network.

1. Create a Supabase project.
2. Run [`ResoDeck/supabase/schema.sql`](ResoDeck/supabase/schema.sql) in the Supabase SQL Editor. It creates the three user-scoped tables, enables row-level security, and includes timestamps and tombstones for sync.
3. Enable the email authentication methods you want to use. The web app supports email link and password sign-in; native setup details and email template guidance are in [`ResoDeck/SUPABASE_SETUP.md`](ResoDeck/SUPABASE_SETUP.md).
4. For the web app, set `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY` in `web/.env.local`.
5. For native apps, copy [`ResoDeck/ResoDeckConfig/Supabase.local.xcconfig.example`](ResoDeck/ResoDeckConfig/Supabase.local.xcconfig.example) to `ResoDeck/ResoDeckConfig/Supabase.local.xcconfig` and fill in the same project URL and publishable key. Keep the URL escaping shown in the example.
6. Sign in with the same account on each client you want to sync.

Use only a Supabase **publishable** (formerly anon) key in client configuration. Never put a `service_role` or secret key in this repository, in `NEXT_PUBLIC_*`, or in a distributed app. The local native config and `.env.local` are ignored by Git. Supabase RLS policies restrict rows to the authenticated user; review the schema and policies before using a self-hosted project with real data.

## Architecture

The native clients use SwiftData as their local store. The web client uses browser storage. Each can work without Supabase; when configured, clients authenticate and synchronize to the same Supabase tables. See [ARCHITECTURE.md](ARCHITECTURE.md) for a Mermaid diagram, sync overview, and data boundaries.

## Tests and checks

Run web checks from `web/`:

```sh
npm ci
npm run lint
npm run build
```

Run native unit tests from the repository root. First list available simulators with `xcrun simctl list devices available`, then substitute an installed simulator name for `iPhone 17` if needed:

```sh
xcodebuild -project ResoDeck/ResoDeck.xcodeproj \
  -scheme ResoDeckTests \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  CODE_SIGNING_ALLOWED=NO test
```

## Repository map

```text
ResoDeck/
  ResoDeckShared/       Shared SwiftUI screens, models, persistence, and operations
  ResoDeckSupabase/     Native authentication and synchronization
  ResoDeckTests/        Native unit tests
  ResoDeckConfig/       Public example config; private local config is ignored
  supabase/             SQL schema and row-level security policies
web/
  app/page.tsx          Public landing page (/)
  app/app/page.tsx      Web dashboard (/app)
  lib/                  Supabase client and shared web types
.github/
  ISSUE_TEMPLATE/       Bug and feature request forms
  workflows/            Web CI
```

## Contributing

Bug reports, thoughtful feature requests, and pull requests are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) and our [Code of Conduct](CODE_OF_CONDUCT.md) first. Please don't include credentials, private URLs, real user data, or sensitive screenshots in issues or pull requests.

For private vulnerability reports, see [SECURITY.md](SECURITY.md).

## License

ResoDeck is available under the [MIT License](LICENSE).
