-- Control Tamales season 2026: additive schema and shared 6–8 AM slot.
-- Prepared on the isolated work branch. This migration has NOT been applied
-- to the live Supabase project.

alter table public.public_order_requests
  add column if not exists res integer not null default 0,
  add column if not exists queso_con_salsa integer not null default 0,
  add column if not exists flavor_notes jsonb not null default '{}'::jsonb,
  add column if not exists flavor_packages jsonb not null default '{}'::jsonb;

alter table public.public_order_modification_requests
  add column if not exists old_res integer not null default 0,
  add column if not exists new_res integer not null default 0,
  add column if not exists old_queso_con_salsa integer not null default 0,
  add column if not exists new_queso_con_salsa integer not null default 0,
  add column if not exists old_flavor_notes jsonb not null default '{}'::jsonb,
  add column if not exists new_flavor_notes jsonb not null default '{}'::jsonb,
  add column if not exists old_flavor_packages jsonb not null default '{}'::jsonb,
  add column if not exists new_flavor_packages jsonb not null default '{}'::jsonb;

-- Replace the Control Tamales RPC signature (rather than overload it).
-- The new optional parameters keep existing named-argument callers compatible.
drop function if exists public.control_create_order(
  text,text,date,time without time zone,time without time zone,
  integer,integer,integer,integer,integer,integer,text
);

create function public.control_create_order(
  p_name text,
  p_phone text,
  p_order_date date,
  p_start_time time without time zone,
  p_end_time time without time zone,
  p_pollo integer,
  p_puerco integer,
  p_rajas integer,
  p_res integer default 0,
  p_queso_con_salsa integer default 0,
  p_espinacas integer default 0,
  p_pina integer default 0,
  p_fresa integer default 0,
  p_flavor_notes jsonb default '{}'::jsonb,
  p_flavor_packages jsonb default '{}'::jsonb,
  p_message text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $function$
declare
  v_owner uuid := auth.uid();
  v_id bigint;
begin
  if v_owner is null then raise exception 'AUTH_REQUIRED'; end if;
  if trim(coalesce(p_name,'')) = ''
     or length(regexp_replace(coalesce(p_phone,''),'[^0-9]','','g')) < 7
  then raise exception 'INVALID_CUSTOMER'; end if;
  if p_order_date < current_date then raise exception 'INVALID_DATE'; end if;
  if p_end_time <= p_start_time then raise exception 'INVALID_TIME'; end if;
  if coalesce(p_pollo,0)+coalesce(p_puerco,0)+coalesce(p_rajas,0)
     +coalesce(p_res,0)+coalesce(p_queso_con_salsa,0)
     +coalesce(p_espinacas,0)+coalesce(p_pina,0)+coalesce(p_fresa,0) <= 0
  then raise exception 'EMPTY_ORDER'; end if;

  perform pg_advisory_xact_lock(hashtext(
    v_owner::text||'|'||p_order_date::text||'|'||
    p_start_time::text||'|'||p_end_time::text
  ));

  insert into public.public_order_requests(
    owner_user_id,name,phone,order_date,start_time,end_time,
    pollo,puerco,rajas,res,queso_con_salsa,espinacas,pina,fresa,
    flavor_notes,flavor_packages,customer_message,status
  ) values (
    v_owner,trim(p_name),trim(p_phone),p_order_date,p_start_time,p_end_time,
    greatest(coalesce(p_pollo,0),0),greatest(coalesce(p_puerco,0),0),
    greatest(coalesce(p_rajas,0),0),greatest(coalesce(p_res,0),0),
    greatest(coalesce(p_queso_con_salsa,0),0),greatest(coalesce(p_espinacas,0),0),
    greatest(coalesce(p_pina,0),0),greatest(coalesce(p_fresa,0),0),
    coalesce(p_flavor_notes,'{}'::jsonb),coalesce(p_flavor_packages,'{}'::jsonb),
    nullif(trim(coalesce(p_message,'')),''),'confirmed'
  ) returning id into v_id;

  return jsonb_build_object('id',v_id,'status','confirmed');
end;
$function$;

grant execute on function public.control_create_order(
  text,text,date,time without time zone,time without time zone,
  integer,integer,integer,integer,integer,integer,integer,integer,
  jsonb,jsonb,text
) to authenticated;

-- One new shared customer slot: 6:00 AM–8:00 AM, capacity 150.
insert into public.public_order_schedules
  (owner_user_id,start_time,end_time,max_orders,active,sort_order)
values
  ('58d3d339-0acb-4329-9435-29730b3ad84a','06:00','08:00',150,true,0)
on conflict (owner_user_id,start_time,end_time)
do update set max_orders=150,active=true,sort_order=0,updated_at=now();

-- Keep the future ABI'S Tamales public schedule options in sync without
-- replacing or disabling the existing seven options.
insert into public.public_order_schedule_options
  (owner_user_id,start_time,end_time,active,sort_order)
select '58d3d339-0acb-4329-9435-29730b3ad84a','06:00','08:00',true,0
where not exists (
  select 1 from public.public_order_schedule_options
  where owner_user_id='58d3d339-0acb-4329-9435-29730b3ad84a'
    and start_time='06:00' and end_time='08:00'
);

-- enforce_public_order_slot_capacity() reads active schedule rows dynamically.
-- The new slot therefore uses the same shared limit of 150 orders.

notify pgrst, 'reload schema';
