# ResoDeck architecture

ResoDeck is local-first. The native apps and web app remain usable without a Supabase account. When a user opts into sync, both clients use the same authenticated Supabase project and owner-scoped tables.

```mermaid
flowchart LR
  subgraph Apple["iPhone / iPad / Mac"]
    NativeUI["SwiftUI screens"]
    SwiftData["Local SwiftData store"]
    NativeSync["Auth + offline sync engine"]
    NativeUI <--> SwiftData
    SwiftData <--> NativeSync
  end

  subgraph Browser["Browser"]
    WebUI["Next.js routes<br/>/ and /app"]
    LocalStorage["Browser local storage<br/>deck, budgets, theme, queue"]
    WebSupabase["Supabase JS client"]
    WebUI <--> LocalStorage
    LocalStorage <--> WebSupabase
  end

  subgraph Backend["Optional shared Supabase project"]
    Auth["Supabase Auth"]
    DB["Postgres + RLS<br/>trackable_items<br/>expenses<br/>challenge_briefs"]
    Realtime["Realtime changes"]
    Auth --> DB
    DB <--> Realtime
  end

  NativeSync <--> Auth
  NativeSync <--> DB
  NativeSync <--> Realtime
  WebSupabase <--> Auth
  WebSupabase <--> DB
  WebSupabase <--> Realtime
```

## Data flow and boundaries

- **Native local data:** SwiftData stores trackable items, expenses, and the personal brief. The app does not require CloudKit, iCloud, or an App Group. A widget uses its own local store when a shared container is unavailable.
- **Web local data:** Browser storage keeps the current deck, category budgets, theme, and pending sync writes for that browser profile. This is not a shared database or a substitute for a user-managed backup.
- **Optional remote data:** Supabase Auth identifies the user. Postgres row-level security policies scope records to `auth.uid()`. The clients use only the public publishable key.
- **Shared tables:** `trackable_items`, `expenses`, and `challenge_briefs` are defined in [`ResoDeck/supabase/schema.sql`](ResoDeck/supabase/schema.sql). Web types live in [`web/lib/types.ts`](web/lib/types.ts), and native remote record mappings live in [`ResoDeck/ResoDeckSupabase/SupabaseSyncEngine.swift`](ResoDeck/ResoDeckSupabase/SupabaseSyncEngine.swift).

## Sync behavior

1. Each client writes locally first, so core actions do not wait for a network request.
2. When signed in and connected, local changes are sent to Supabase; offline web writes remain in a browser queue and retry when connectivity returns or the page becomes visible. Native changes are persisted locally and synchronized by the native sync engine.
3. `updated_at` determines which version wins during timestamp-based merges. `deleted_at` is a soft-delete tombstone so a deletion can be synchronized to other clients.
4. Supabase Realtime notifies signed-in clients about table changes; clients refresh/merge their local views.
5. Row-level security remains the authorization boundary. Do not disable RLS or ship a `service_role` key in a client.

This is not a promise of conflict-free editing: if multiple devices edit the same record while offline, the timestamp-based last-writer-wins policy chooses one version. Export important data regularly.

## Web routes

- `/` is the public product and setup overview.
- `/app` is the authenticated/local dashboard. Its Today, Spending, Focus & Insights, and Settings sections are dashboard tabs rather than distinct URL routes.

For page-by-page usage and setup, see the [README](README.md#web-app-pages-and-how-to-use-them).
