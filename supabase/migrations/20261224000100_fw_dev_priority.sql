alter table public.development_firmware add column dev_order integer unique
  check (dev_order is null or (dev_order >= 0 and status = '개발진행'));

create or replace function public.clear_ineligible_dev_priority()
returns trigger language plpgsql security invoker set search_path = '' as $$
begin
  new.dev_order := null;
  return new;
end;
$$;
revoke all on function public.clear_ineligible_dev_priority() from public, anon;
create trigger firmware_clear_dev_priority before update of status on public.development_firmware
for each row when (new.status <> '개발진행' and new.dev_order is not null)
execute function public.clear_ineligible_dev_priority();

create or replace function public.save_dev_fw_priorities(expected_ids uuid[], ordered_ids uuid[])
returns void language plpgsql security invoker set search_path = '' as $$
declare current_ids uuid[];
begin
  perform pg_advisory_xact_lock(61124, 1);
  select coalesce(array_agg(id order by dev_order), '{}'::uuid[]) into current_ids
    from public.development_firmware where dev_order is not null;
  if current_ids is distinct from expected_ids then
    raise exception '우선순위가 변경되었습니다. 새로고침 후 다시 시도해주세요.';
  end if;
  if ordered_ids is null or cardinality(ordered_ids) <> (
    select count(*) from public.development_firmware fw join public.developments d on d.id = fw.development_id
    where fw.id = any(ordered_ids) and fw.status = '개발진행' and d.deleted_at is null
  ) then raise exception '개발진행 FW만 한 번씩 등록할 수 있습니다.'; end if;
  update public.development_firmware set dev_order = null where dev_order is not null;
  update public.development_firmware fw set dev_order = list.n - 1
    from unnest(ordered_ids) with ordinality as list(id,n) where fw.id = list.id;
end;
$$;
revoke all on function public.save_dev_fw_priorities(uuid[],uuid[]) from public, anon;
grant execute on function public.save_dev_fw_priorities(uuid[],uuid[]) to authenticated;

create or replace function public.clear_deleted_fw_priorities()
returns trigger language plpgsql security invoker set search_path = '' as $$
begin
  perform pg_advisory_xact_lock(61124, 1);
  update public.development_firmware set qa_order = null, dev_order = null
    where development_id = new.id and (qa_order is not null or dev_order is not null);
  return new;
end;
$$;
