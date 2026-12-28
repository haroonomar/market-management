-- راه‌اندازی دیتابیس مدیریت مارکت — در Supabase > SQL Editor اجرا کنید (idempotent)
-- نقش‌ها: main = مدیر اصلی (افزودن/حذف مدیر)، manager = مدیر (فقط ویرایش اطلاعات)

create table if not exists public.market_admins (
  email text primary key,
  role text not null default 'manager' check (role in ('main','manager')),
  created_at timestamptz not null default now()
);
alter table public.market_admins add column if not exists role text not null default 'manager';

create table if not exists public.market_state (
  id int primary key,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.market_admins enable row level security;
alter table public.market_state enable row level security;

create or replace function public.is_market_admin()
returns boolean language sql security definer stable set search_path = public
as $$ select exists (select 1 from public.market_admins
  where lower(email) = lower(coalesce(auth.jwt() ->> 'email',''))); $$;

create or replace function public.is_market_main_admin()
returns boolean language sql security definer stable set search_path = public
as $$ select exists (select 1 from public.market_admins
  where lower(email) = lower(coalesce(auth.jwt() ->> 'email','')) and role = 'main'); $$;

grant select on public.market_state to anon, authenticated;
grant insert, update, delete on public.market_state to authenticated;
grant select, insert, update, delete on public.market_admins to authenticated;
grant execute on function public.is_market_admin() to anon, authenticated;
grant execute on function public.is_market_main_admin() to anon, authenticated;

-- market_state: خواندن برای همه، نوشتن فقط مدیر (اصلی یا عادی)
drop policy if exists "market_state_select_all" on public.market_state;
create policy "market_state_select_all" on public.market_state
  for select to anon, authenticated using (true);
drop policy if exists "market_state_insert_admin" on public.market_state;
create policy "market_state_insert_admin" on public.market_state
  for insert to authenticated with check (public.is_market_admin());
drop policy if exists "market_state_update_admin" on public.market_state;
create policy "market_state_update_admin" on public.market_state
  for update to authenticated
  using (public.is_market_admin()) with check (public.is_market_admin());
drop policy if exists "market_state_delete_admin" on public.market_state;
create policy "market_state_delete_admin" on public.market_state
  for delete to authenticated using (public.is_market_admin());

-- market_admins: خواندن خود کاربر یا هر مدیر؛ افزودن/ویرایش/حذف فقط مدیر اصلی
-- مدیر عادی نمی‌تواند مدیر تازه بسازد و مدیر اصلی حذف یا تنزل نمی‌شود.
drop policy if exists "market_admins_select_self_or_admin" on public.market_admins;
create policy "market_admins_select_self_or_admin" on public.market_admins
  for select to authenticated
  using (lower(email) = lower(coalesce(auth.jwt() ->> 'email','')) or public.is_market_admin());
drop policy if exists "market_admins_insert_admin" on public.market_admins;
drop policy if exists "market_admins_insert_main" on public.market_admins;
create policy "market_admins_insert_main" on public.market_admins
  for insert to authenticated
  with check (public.is_market_main_admin() and role = 'manager');
drop policy if exists "market_admins_update_admin" on public.market_admins;
drop policy if exists "market_admins_update_main" on public.market_admins;
create policy "market_admins_update_main" on public.market_admins
  for update to authenticated
  using (public.is_market_main_admin() and role <> 'main')
  with check (public.is_market_main_admin() and role = 'manager');
drop policy if exists "market_admins_delete_admin" on public.market_admins;
drop policy if exists "market_admins_delete_main" on public.market_admins;
create policy "market_admins_delete_main" on public.market_admins
  for delete to authenticated
  using (public.is_market_main_admin() and role <> 'main');

-- مدیر اصلی
insert into public.market_admins (email, role)
values ('haroon1234qwer5t@gmail.com', 'main')
on conflict (email) do update set role = 'main';
update public.market_admins set role = 'manager'
where lower(email) <> 'haroon1234qwer5t@gmail.com';

-- ردیف اولیه state خالی (بدون داده نمونه)
insert into public.market_state (id, data)
values (1, '{"settings":{"marketName":"مارکت","logo":"","electricityRate":3,"theme":"blue"},"shops":[],"rentBills":[],"electricityBills":[],"incomes":[],"expenses":[],"debts":[]}'::jsonb)
on conflict (id) do nothing;
