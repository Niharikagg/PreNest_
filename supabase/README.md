# PreNest Supabase Setup Guide

PreNest uses **Supabase** (Postgres + Auth + Storage + Realtime + Row-Level Security) as an **optional** cloud sync layer. If you do not pass `SUPABASE_URL` and `SUPABASE_ANON_KEY` via `--dart-define`, the app falls back cleanly to local `SharedPreferences` / on-device storage for offline demos.

## 1. Create a Free Supabase Project

1. Go to [supabase.com](https://supabase.com/) and create a new free project.
2. Once provisioned, open **Project Settings -> API** and copy:
   - **Project URL** (`SUPABASE_URL`)
   - **anon / public key** (`SUPABASE_ANON_KEY`)

> **Never commit or hardcode keys** in Dart code or SQL files. Always pass them via `--dart-define`.

## 2. Enable Authentication

- **Quick testing / demos:** Go to **Authentication -> Providers -> Anonymous Sign-Ins** and enable **Allow anonymous sign-ins**.
  - When configured, PreNest automatically calls `signInAnonymously()` on startup if `currentSession == null` so Row-Level Security (RLS) works seamlessly.
- **Production:** Enable Email or Phone Auth under **Authentication -> Providers** as needed.

## 3. Run the Schema & Create Storage Buckets

1. Open the **SQL Editor** in your Supabase dashboard.
2. Paste the full contents of [`supabase/schema.sql`](./schema.sql) and click **Run**.
   - This creates all 10 tables, enables RLS on every table, defines the `join_couple_by_code(code text)` RPC, enables Realtime on `couples` and `period_entries`, and creates the two private storage buckets with folder-scoped policies.
3. Verify under **Storage** that two **private** buckets exist:
   - `lab-reports`
   - `media-vault`
   - (If your project does not allow SQL inserts into `storage.buckets`, create both buckets manually as **Private** in the Storage UI and re-run only the `storage.objects` policies.)

## 4. Run PreNest with Live Cloud Sync

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_SUPABASE_ANON_KEY
```

To run offline without Supabase:

```bash
flutter run
```

When omitted, PreNest skips Supabase initialization silently and continues using local on-device sync storage.
