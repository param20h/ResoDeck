# Supabase sync setup

1. Create a Supabase project and run [`supabase/schema.sql`](./supabase/schema.sql) in its SQL Editor.
2. Enable Email auth. For a numeric email code, change the Magic Link email template to use `{{ .Token }}` instead of `{{ .ConfirmationURL }}`.
3. Copy `ResoDeckConfig/Supabase.local.xcconfig.example` to `ResoDeckConfig/Supabase.local.xcconfig`. Set `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` from the project's API settings. Never use a `service_role` or secret key in the app.
4. Regenerate/open `ResoDeck.xcodeproj`, then sign in with the same email on the iPhone and Mac. SwiftData remains local-first; changes queue locally while offline and sync after authentication/network access returns.

Sync uses `updated_at` for last-writer-wins merges and `deleted_at` tombstones for deletions. The schema includes `updated_at` for expenses and `deleted_at` for challenge briefs so all three tables can resolve offline edits and deletions. It grants table operations to the `authenticated` role, while RLS policies restrict rows to `auth.uid()`. If you already ran an earlier version, run the updated schema again.

CloudKit and App Group entitlements are not required for Supabase. Without an App Group, a widget has its own local SwiftData store and does not share app data. App Group widget sharing can be enabled separately if the signing team supports it.
