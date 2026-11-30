
create or replace function public.career_uploads_complete(p_files jsonb)
returns boolean language sql security definer set search_path = public, storage as $$
  select case when coalesce(jsonb_typeof(p_files), 'null') <> 'array' then false
  else (
    select count(distinct item->>'kind') = 7
    from jsonb_array_elements(p_files) as e(item)
    join storage.objects o on o.bucket_id = 'applications' and o.name = item->>'path'
    where item->>'kind' = any(array['cvf','crf','idf','anin','aphoto','gnin','gphoto'])
      and nullif(btrim(item->>'path'), '') is not null
      and nullif(btrim(item->>'name'), '') is not null
  ) end;
$$;
revoke all on function public.career_uploads_complete(jsonb) from public;
grant execute on function public.career_uploads_complete(jsonb) to anon, authenticated;

create or replace function public.career_message_complete(p_message text)
returns boolean language plpgsql immutable set search_path = public as $$
declare
  position_name text;
  required_ids text[] := array['fullname','phone','wa','email','addr','city','state','elig','nok','nokp','pos','why','wtype','resume','edu','trn','trnd','lic','licd','wrk','yrs','emp','duty','left','compl','std','loc','shift','home','pay','more','idy','idt','qev','g1','g2','ref','chk','doccons','decl','afn','adt']::text[];
  field_id text;
  field_value text;
begin
  position_name := btrim(split_part(split_part(coalesce(p_message, ''), '[pos]', 2), chr(10), 2));
  case position_name
    when 'Caregiver' then required_ids := required_ids || array['cg1','cg2','cg3','cg4']::text[];
    when 'Registered Nurse' then required_ids := required_ids || array['rn1','rn2','rn3','rn4','rn5']::text[];
    when 'Nanny / Childcare Provider' then required_ids := required_ids || array['nn1','nn2','nn3','nn4','nn5']::text[];
    when 'Supervisor' then required_ids := required_ids || array['sv1','sv2','sv3','sv4','sv5','sv6']::text[];
    else return false;
  end case;
  foreach field_id in array required_ids loop
    if position('[' || field_id || ']' in coalesce(p_message, '')) = 0 then return false; end if;
    field_value := btrim(split_part(split_part(coalesce(p_message, ''), '[' || field_id || ']', 2), chr(10), 2));
    if field_value = '' then return false; end if;
  end loop;
  return true;
end;
$$;


drop policy if exists "visitors add submissions" on submissions;
create policy "visitors add submissions" on submissions for insert to anon, authenticated
with check (
 type in ('career','assessment','escort','enquiry')
 and length(coalesce(message, '')) < 30000
 and (type <> 'career' or (
   nullif(btrim(coalesce(name, '')), '') is not null
   and nullif(btrim(coalesce(phone, '')), '') is not null
   and nullif(btrim(coalesce(email, '')), '') is not null
   and public.career_message_complete(message)
   and public.career_uploads_complete(files)
 ))
);
