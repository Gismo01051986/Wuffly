-- WUFFLY: optionale Fotos an Gefahrenmeldungen
-- Kostenloser, öffentlicher Bucket mit kleinem Dateilimit.
-- Fotos sind öffentlich abrufbar, da sie in der Community sichtbar sein sollen.

alter table public.hazard_reports
  add column if not exists photo_path text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'wuffly-hazard-photos',
  'wuffly-hazard-photos',
  true,
  307200,
  array['image/jpeg']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "WUFFLY pending report photo upload" on storage.objects;
create policy "WUFFLY pending report photo upload"
on storage.objects
for insert
to anon, authenticated
with check (
  bucket_id = 'wuffly-hazard-photos'
  and exists (
    select 1
    from public.hazard_reports h
    where h.id::text || '.jpg' = storage.objects.name
      and h.status = 'pending'
      and h.photo_path is null
  )
);

create or replace function public.update_hazard_photo(
  p_report_id uuid,
  p_owner_key uuid,
  p_photo_path text
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  changed_count integer;
begin
  if p_photo_path is distinct from p_report_id::text || '.jpg' then
    return false;
  end if;

  update public.hazard_reports
  set photo_path = p_photo_path
  where id = p_report_id
    and owner_key = p_owner_key
    and status = 'pending'
    and photo_path is null;

  get diagnostics changed_count = row_count;
  return changed_count = 1;
end;
$$;

revoke all on function public.update_hazard_photo(uuid, uuid, text) from public;
grant execute on function public.update_hazard_photo(uuid, uuid, text) to anon, authenticated;
