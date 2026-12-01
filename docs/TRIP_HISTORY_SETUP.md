# Trip History persistence

The Flutter app records a trip only after Geoapify returns a route successfully. Guest searches are stored on the device with `SharedPreferences`. When an authenticated Supabase session is available, the repository stores trips in `public.trip_history`; pending guest rows are transferred to that user's account on the next History load. The History table uses row-level security so a user can read or edit only rows whose `user_id` matches their Supabase auth ID.

## Database migration

The linked production database has no trip-history table. Apply the new migration after reviewing `supabase/migrations/20261201090000_trip_history.sql`:

```powershell
npx supabase db push --linked
```

The migration adds one history table and account-only policies; it does not modify existing routes, fares, profiles, or saved places.

## App configuration

The current Flutter app has no sign-in/sign-out flow and `.env.local` has no Supabase URL or public key. Until authentication is implemented and a public Supabase project key is configured, trips use the guest device store. To enable the repository's authenticated database path, set `SUPABASE_URL` and `SUPABASE_ANON_KEY` in `.env.local` or the shell, then start the app with `scripts/run_jeepfare.ps1`. The key must be a public anon/publishable key; never use a service-role key in the client.

The app currently has no account login screen, so user-account sync cannot be exercised from its UI yet. Guest records remain private to the local app install until a sign-in session exists.
