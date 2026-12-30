-- WUFFLY: Meldungsort nachträglich durch das meldende Gerät ergänzen
-- In Supabase SQL Editor ausführen.

alter table public.hazard_reports add column if not exists owner_key uuid;

create or replace function public.update_hazard_location(
  p_report_id uuid, p_owner_key uuid,
  p_latitude double precision, p_longitude double precision
) returns boolean language plpgsql security definer set search_path = public as $$
declare changed integer;
begin
  if p_latitude is null or p_longitude is null or p_latitude < -90 or p_latitude > 90 or p_longitude < -180 or p_longitude > 180 then
    raise exception 'Ungültige Koordinaten';
  end if;
  update public.hazard_reports
     set latitude = round(p_latitude::numeric, 5)::double precision,
         longitude = round(p_longitude::numeric, 5)::double precision
   where id = p_report_id and owner_key = p_owner_key and status = 'pending';
  get diagnostics changed = row_count;
  return changed = 1;
end;
$$;

revoke all on function public.update_hazard_location(uuid, uuid, double precision, double precision) from public;
grant execute on function public.update_hazard_location(uuid, uuid, double precision, double precision) to anon, authenticated;