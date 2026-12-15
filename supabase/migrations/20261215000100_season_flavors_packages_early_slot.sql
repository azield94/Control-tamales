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

insert into public.public_order_schedules
  (owner_user_id,start_time,end_time,max_orders,active,sort_order)
values
  ('58d3d339-0acb-4329-9435-29730b3ad84a','06:00','08:00',150,true,0)
on conflict (owner_user_id,start_time,end_time)
do update set max_orders=150,active=true,sort_order=0,updated_at=now();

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
