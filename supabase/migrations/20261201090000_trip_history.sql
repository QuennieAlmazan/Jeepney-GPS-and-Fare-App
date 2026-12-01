-- Account-scoped trip history. Guest searches remain on-device until a user
-- signs in; the Flutter repository then transfers that user's guest rows.
create table if not exists public.trip_history (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text not null,
  origin_name text not null,
  destination_name text not null,
  searched_at timestamptz not null default now(),
  estimated_distance_km numeric(9,3) check (estimated_distance_km is null or estimated_distance_km > 0),
  estimated_minutes integer check (estimated_minutes is null or estimated_minutes > 0),
  estimated_fare_php numeric(9,2) check (estimated_fare_php is null or estimated_fare_php >= 0),
  vehicle_type text,
  fare_type text,
  fare_breakdown jsonb,
  route_geometry jsonb,
  origin_latitude double precision check (origin_latitude is null or origin_latitude between -90 and 90),
  origin_longitude double precision check (origin_longitude is null or origin_longitude between -180 and 180),
  destination_latitude double precision check (destination_latitude is null or destination_latitude between -90 and 90),
  destination_longitude double precision check (destination_longitude is null or destination_longitude between -180 and 180),
  is_saved boolean not null default false,
  created_at timestamptz not null default now(),
  unique (user_id, client_id)
);

create index if not exists trip_history_user_searched_idx
  on public.trip_history (user_id, searched_at desc);

alter table public.trip_history enable row level security;
revoke all on public.trip_history from anon;
grant select, insert, update on public.trip_history to authenticated;

drop policy if exists "Users can read own trip history" on public.trip_history;
create policy "Users can read own trip history" on public.trip_history
  for select to authenticated using (auth.uid() = user_id);

drop policy if exists "Users can insert own trip history" on public.trip_history;
create policy "Users can insert own trip history" on public.trip_history
  for insert to authenticated with check (auth.uid() = user_id);

drop policy if exists "Users can update own trip history" on public.trip_history;
create policy "Users can update own trip history" on public.trip_history
  for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
