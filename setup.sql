-- راه‌اندازی دیتابیس مدیریت مارکت — در Supabase > SQL Editor اجرا کنید (idempotent)

create table if not exists public.market_admins (
  email text primary key,
  created_at timestamptz not null default now()
);

create table if not exists public.market_state (
  id int primary key,
  data jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.market_admins enable row level security;
alter table public.market_state enable row level security;

-- تابع کمکی بدون بازگشت (recursion) در policyها
create or replace function public.is_market_admin()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
  select exists (
    select 1 from public.market_admins
    where email = (auth.jwt() ->> 'email')
  );
$$;

grant select on public.market_state to anon, authenticated;
grant insert, update, delete on public.market_state to authenticated;
grant select, insert, update, delete on public.market_admins to authenticated;
grant execute on function public.is_market_admin() to anon, authenticated;

-- market_state: خواندن برای همه، نوشتن فقط مدیر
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

-- market_admins: خواندن فقط خود کاربر یا مدیر، مدیریت فقط مدیر
drop policy if exists "market_admins_select_self_or_admin" on public.market_admins;
create policy "market_admins_select_self_or_admin" on public.market_admins
  for select to authenticated
  using (email = (auth.jwt() ->> 'email') or public.is_market_admin());

drop policy if exists "market_admins_insert_admin" on public.market_admins;
create policy "market_admins_insert_admin" on public.market_admins
  for insert to authenticated with check (public.is_market_admin());

drop policy if exists "market_admins_update_admin" on public.market_admins;
create policy "market_admins_update_admin" on public.market_admins
  for update to authenticated
  using (public.is_market_admin()) with check (public.is_market_admin());

drop policy if exists "market_admins_delete_admin" on public.market_admins;
create policy "market_admins_delete_admin" on public.market_admins
  for delete to authenticated using (public.is_market_admin());

-- مدیر اولیه
insert into public.market_admins (email)
values ('haroonzub4ir@gmail.com')
on conflict (email) do nothing;

-- ردیف اولیه state خالی (بدون داده نمونه)
insert into public.market_state (id, data)
values (1, '{"settings":{"marketName":"مارکت","logo":"","electricityRate":3,"theme":"dark"},"shops":[],"rentBills":[],"electricityBills":[],"incomes":[],"expenses":[],"debts":[]}'::jsonb)
on conflict (id) do nothing;
