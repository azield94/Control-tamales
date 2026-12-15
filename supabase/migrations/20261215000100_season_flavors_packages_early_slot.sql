-- Prepared migration for Control Tamales season 2026.
-- Apply only after reviewing together; this file does not change the live database.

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

-- One additional shared customer slot: 6:00 AM–8:00 AM, capacity 150.
insert into public.public_order_schedules
  (owner_user_id, start_time, end_time, max_orders, active, sort_order)
values
  ('58d3d339-0acb-4329-9435-29730b3ad84a', '06:00', '08:00', 150, true, 0)
on conflict (owner_user_id, start_time, end_time)
do update set max_orders = 150, active = true, sort_order = 0, updated_at = now();

-- Keep the future ABI'S Tamales public schedule options in sync, without
-- replacing or disabling any of the existing seven options.
insert into public.public_order_schedule_options
  (owner_user_id, start_time, end_time, active, sort_order)
select '58d3d339-0acb-4329-9435-29730b3ad84a', '06:00', '08:00', true, 0
where not exists (
  select 1 from public.public_order_schedule_options
  where owner_user_id = '58d3d339-0acb-4329-9435-29730b3ad84a'
    and start_time = '06:00' and end_time = '08:00'
);

-- Capacity remains 150 orders per slot. Existing enforcement already reads
-- public_order_schedules dynamically and therefore includes this new slot.
