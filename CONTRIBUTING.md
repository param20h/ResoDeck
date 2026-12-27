# Contributing to ResoDeck

Thanks for helping make ResoDeck more useful and more welcoming. Contributions can improve the SwiftUI apps, the web dashboard, documentation, tests, or accessibility.

Please read the [Code of Conduct](CODE_OF_CONDUCT.md). Keep pull requests focused, preserve offline use, and never commit credentials or personal data.

## Before you start

- Check open issues and pull requests to avoid duplicating work.
- For a larger feature or behavior change, open an issue first to agree on scope.
- Use the bug or feature issue templates when reporting work.
- Avoid adding dependencies unless they solve a clear need.
- Do not add a required cloud account, paid service, CloudKit, or App Group dependency to local-first workflows.

## Development setup

### Web

```sh
cd web
npm ci
cp -n .env.example .env.local
npm run dev
```

Open `http://localhost:3000` for the landing page and `http://localhost:3000/app` for the app. Supabase is optional for local work. For authenticated sync, configure only the public URL and publishable key in `.env.local`; see the [README setup](README.md#optional-supabase-setup).

### iOS and macOS

Install Xcode and XcodeGen, then:

```sh
cd ResoDeck
xcodegen generate --spec project.yml
open ResoDeck.xcodeproj
```

Use the `ResoDeckiOS` or `ResoDeckMac` scheme. The local Supabase config is optional and must remain untracked. See [Apple setup](README.md#run-the-ios-and-macos-apps).

## Git workflow

Use a fork if you do not have write access. Replace `YOUR_GITHUB_USERNAME` with your fork's owner.

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/ResoDeck.git
cd ResoDeck
git remote add upstream https://github.com/param20h/ResoDeck.git
git switch -c feat/short-description
```

For fixes, use `fix/short-description`; for documentation, use `docs/short-description`. Keep the branch focused and based on the latest upstream default branch:

```sh
git fetch upstream
git switch main
git merge --ff-only upstream/main
git switch -c fix/short-description
```

Make and test your changes, then review what will be committed:

```sh
git status --short
git diff --check
git diff
git add path/to/changed/files
git commit -m "fix: describe the change"
git push -u origin feat/short-description
```

Replace the example branch name in the push command if you created a `fix/` or `docs/` branch. Open a pull request from your branch to the upstream default branch. If you have direct write access, you can instead branch from the repository's up-to-date `main` and push that branch. Use clear commit subjects such as `feat: add weekly recurrence`, `fix: preserve offline edits`, or `docs: explain web setup`; do not force-push shared branches.

## Checks before opening a pull request

Run the checks relevant to the files you changed.

### Web

```sh
cd web
npm ci
npm run lint
npm run build
```

### Native

Regenerate the project after changing `project.yml`. Select an installed simulator name using `xcrun simctl list devices available`.

```sh
cd ResoDeck
xcodegen generate --spec project.yml
xcodebuild -project ResoDeck.xcodeproj \
  -scheme ResoDeckTests \
  -destination 'platform=iOS Simulator,name=iPhone 17' \
  CODE_SIGNING_ALLOWED=NO test
```

Build both application platforms when shared Swift code or project configuration changes:

```sh
xcodebuild -project ResoDeck.xcodeproj -scheme ResoDeckiOS \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project ResoDeck.xcodeproj -scheme ResoDeckMac \
  -destination 'generic/platform=macOS' CODE_SIGNING_ALLOWED=NO build
```

The web CI workflow runs lint and build for web changes. If a check cannot be run, explain why and what you verified instead.

## Pull request checklist

- [ ] Describe the problem and the user-visible change.
- [ ] Keep local-only usage working when Supabase is absent or offline.
- [ ] Add or update focused tests for behavior changes.
- [ ] Run applicable lint, build, and test commands and report their results.
- [ ] Update documentation when setup, behavior, or configuration changes.
- [ ] Check `git diff --check` and remove accidental generated files.
- [ ] Ensure no keys, tokens, private URLs, user data, or local config files are included.
- [ ] Include screenshots for meaningful UI changes, with personal information removed.

## Security reports

Do not post secrets, active tokens, or exploitable details in public issues. Follow [SECURITY.md](SECURITY.md) to report a vulnerability privately. See the [security notes](README.md#optional-supabase-setup) for client key handling.
