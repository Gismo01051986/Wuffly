-- WUFFLY: gemeinsame Gefahrenmeldungen
-- Dieses Skript erstellt eine neue Tabelle und verändert NICHT die Tabelle public.dogs.
-- Neue Meldungen bleiben pending und sind öffentlich nicht sichtbar, bis sie freigegeben werden.

create table if not exists public.hazard_reports (
  id uuid primary key default gen_random_uuid(),
  category text not null check (category in (
    'Giftköder',
    'Scharfe Gegenstände',
    'Baustelle / Sperrung',
    'Sonstige Gefahr'
  )),
  place text not null check (char_length(trim(place)) between 2 and 100),
  description text not null check (char_length(trim(description)) between 5 and 500),
  -- Nur grobe Kartenpositionen speichern (2 Dezimalstellen ≈ etwa 1 km).
  latitude numeric(5,2),
  longitude numeric(5,2),
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  created_at timestamptz not null default now(),
  constraint hazard_coordinates_pair check (
    (latitude is null and longitude is null) or
    (latitude between -90 and 90 and longitude between -180 and 180)
  )
);

alter table public.hazard_reports enable row level security;

-- Öffentliche Besucher dürfen ausschließlich freigegebene Meldungen lesen.
drop policy if exists "Anyone can read approved hazard reports" on public.hazard_reports;
create policy "Anyone can read approved hazard reports"
on public.hazard_reports
for select
to anon, authenticated
using (status = 'approved');

-- Besucher dürfen neue Meldungen einreichen, aber nur mit Status pending.
drop policy if exists "Anyone can submit pending hazard reports" on public.hazard_reports;
create policy "Anyone can submit pending hazard reports"
on public.hazard_reports
for insert
to anon, authenticated
with check (status = 'pending');

-- Es gibt absichtlich keine öffentlichen UPDATE- oder DELETE-Rechte.
-- Freigabe/Ablehnung erfolgt vorerst manuell im Supabase Table Editor
-- durch eine vertrauenswürdige Projekt-Administration.

grant select, insert on public.hazard_reports to anon, authenticated;

-- Index für die Status-Filterung.
create index if not exists hazard_reports_status_created_at_idx
on public.hazard_reports (status, created_at desc);
