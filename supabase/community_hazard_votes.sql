-- WUFFLY Community-Rückmeldungen für Gefahrenmeldungen
-- Bestehende Meldungen bleiben erhalten. public.dogs wird nicht verändert.

-- Community darf neue Meldungen sofort sehen; der Status bleibt als Hinweis sichtbar.
drop policy if exists "Anyone can read approved hazard reports" on public.hazard_reports;
drop policy if exists "Community can read visible hazard reports" on public.hazard_reports;
create policy "Community can read visible hazard reports"
on public.hazard_reports
for select
to anon, authenticated
using (status in ('pending', 'approved'));

create table if not exists public.hazard_votes (
  id uuid primary key default gen_random_uuid(),
  report_id uuid not null references public.hazard_reports(id) on delete cascade,
  voter_key uuid not null,
  vote text not null check (vote in ('confirm', 'clear')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint hazard_votes_one_per_device unique (report_id, voter_key)
);

alter table public.hazard_votes enable row level security;

-- Stimmen werden ausschließlich über die untenstehenden Funktionen verarbeitet.
revoke all on public.hazard_votes from anon, authenticated;
grant select, insert, update, delete on public.hazard_votes to anon, authenticated;

drop policy if exists "No direct access to hazard votes" on public.hazard_votes;
create policy "No direct access to hazard votes"
on public.hazard_votes
for all
to anon, authenticated
using (false)
with check (false);

create or replace function public.cast_hazard_vote(
  p_report_id uuid,
  p_voter_key uuid,
  p_vote text
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if p_vote not in ('confirm', 'clear') then
    raise exception 'Ungültige Rückmeldung';
  end if;

  if not exists (
    select 1 from public.hazard_reports
    where id = p_report_id and status in ('pending', 'approved')
  ) then
    raise exception 'Meldung nicht gefunden oder nicht verfügbar';
  end if;

  insert into public.hazard_votes (report_id, voter_key, vote)
  values (p_report_id, p_voter_key, p_vote)
  on conflict (report_id, voter_key)
  do update set vote = excluded.vote, updated_at = now();
end;
$$;

create or replace function public.get_hazard_vote_counts()
returns table (
  report_id uuid,
  confirmations bigint,
  clearances bigint
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select
    r.id,
    count(v.id) filter (where v.vote = 'confirm') as confirmations,
    count(v.id) filter (where v.vote = 'clear') as clearances
  from public.hazard_reports r
  left join public.hazard_votes v on v.report_id = r.id
  where r.status in ('pending', 'approved')
  group by r.id;
$$;

revoke all on function public.cast_hazard_vote(uuid, uuid, text) from public;
revoke all on function public.get_hazard_vote_counts() from public;
grant execute on function public.cast_hazard_vote(uuid, uuid, text) to anon, authenticated;
grant execute on function public.get_hazard_vote_counts() to anon, authenticated;
