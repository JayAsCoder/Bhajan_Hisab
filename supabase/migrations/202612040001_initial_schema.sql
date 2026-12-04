-- Bhajan Hisab: shared family ledger.
-- All amounts are stored as integer paise. Never store money in float columns.
create extension if not exists pgcrypto;

create table if not exists public.households (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 120),
  invite_code text not null unique,
  created_at timestamptz not null default now()
);

create table if not exists public.household_members (
  household_id uuid not null references public.households(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (household_id, user_id)
);

create table if not exists public.members (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 120),
  phone text,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.bhajans (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  title text not null check (length(trim(title)) between 1 and 180),
  held_on date not null,
  collection_paise bigint not null check (collection_paise >= 0),
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.attendance (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  bhajan_id uuid not null references public.bhajans(id) on delete cascade,
  member_id uuid not null references public.members(id),
  share_paise bigint not null check (share_paise >= 0),
  unique (bhajan_id, member_id)
);

create table if not exists public.expenses (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  title text not null check (length(trim(title)) between 1 and 180),
  amount_paise bigint not null check (amount_paise > 0),
  expense_type text not null check (expense_type in ('individual', 'shared')),
  spent_on date not null default current_date,
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.expense_shares (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  expense_id uuid not null references public.expenses(id) on delete cascade,
  member_id uuid not null references public.members(id),
  amount_paise bigint not null check (amount_paise >= 0),
  unique (expense_id, member_id)
);

create table if not exists public.ledger_transactions (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households(id) on delete cascade,
  member_id uuid not null references public.members(id),
  amount_paise bigint not null check (amount_paise <> 0),
  transaction_type text not null check (transaction_type in ('bhajan_share', 'individual_expense', 'shared_expense', 'adjustment')),
  description text not null,
  bhajan_id uuid references public.bhajans(id),
  expense_id uuid references public.expenses(id),
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now()
);

create index if not exists idx_members_household on public.members(household_id, name);
create index if not exists idx_bhajans_household_date on public.bhajans(household_id, held_on desc);
create index if not exists idx_ledger_member on public.ledger_transactions(household_id, member_id, created_at desc);

-- RLS membership check. The household_members policy below only exposes each
-- signed-in user's own membership rows, preventing recursive broad access.
create or replace function public.is_household_member(p_household_id uuid)
returns boolean
language sql stable security invoker
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.household_members hm
    where hm.household_id = p_household_id and hm.user_id = (select auth.uid())
  );
$$;

alter table public.households enable row level security;
alter table public.household_members enable row level security;
alter table public.members enable row level security;
alter table public.bhajans enable row level security;
alter table public.attendance enable row level security;
alter table public.expenses enable row level security;
alter table public.expense_shares enable row level security;
alter table public.ledger_transactions enable row level security;

create policy "Users see their own household membership" on public.household_members
for select to authenticated using (user_id = (select auth.uid()));

create policy "Household members can read household" on public.households
for select to authenticated using (public.is_household_member(id));

create policy "Household members can read people" on public.members
for select to authenticated using (public.is_household_member(household_id));
create policy "Household members can add people" on public.members
for insert to authenticated with check (public.is_household_member(household_id));
create policy "Household members can update people" on public.members
for update to authenticated using (public.is_household_member(household_id)) with check (public.is_household_member(household_id));

create policy "Household members can read bhajans" on public.bhajans
for select to authenticated using (public.is_household_member(household_id));
create policy "Household members can read attendance" on public.attendance
for select to authenticated using (public.is_household_member(household_id));
create policy "Household members can read expenses" on public.expenses
for select to authenticated using (public.is_household_member(household_id));
create policy "Household members can read expense shares" on public.expense_shares
for select to authenticated using (public.is_household_member(household_id));
create policy "Household members can read ledger" on public.ledger_transactions
for select to authenticated using (public.is_household_member(household_id));

-- The first account creates a household. This narrowly-scoped definer function
-- inserts only the caller's own membership and returns the new household ID.
create or replace function public.create_household(p_name text)
returns uuid
language plpgsql security definer
set search_path = public, pg_temp
as $$
declare v_household_id uuid;
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  if p_name is null or length(trim(p_name)) = 0 then raise exception 'Household name required'; end if;
  insert into public.households(name, invite_code)
  values (trim(p_name), upper(substr(encode(gen_random_bytes(8), 'hex'), 1, 10)))
  returning id into v_household_id;
  insert into public.household_members(household_id, user_id) values (v_household_id, auth.uid());
  return v_household_id;
end;
$$;

create or replace function public.join_household(p_invite_code text)
returns uuid
language plpgsql security definer
set search_path = public, pg_temp
as $$
declare v_household_id uuid;
begin
  if auth.uid() is null then raise exception 'Login required'; end if;
  select id into v_household_id from public.households where invite_code = upper(trim(p_invite_code));
  if v_household_id is null then raise exception 'Invalid invite code'; end if;
  insert into public.household_members(household_id, user_id)
  values (v_household_id, auth.uid()) on conflict do nothing;
  return v_household_id;
end;
$$;


create or replace function public.get_household_invite_code(p_household_id uuid)
returns text
language plpgsql security definer
set search_path = public, pg_temp
as $$
declare v_code text;
begin
  if auth.uid() is null or not exists (select 1 from public.household_members hm where hm.household_id = p_household_id and hm.user_id = auth.uid()) then
    raise exception 'Not a household member';
  end if;
  select invite_code into v_code from public.households where id = p_household_id;
  return v_code;
end;
$$;

-- All money movements are written atomically through these RPC functions.
-- Remainder paise are allocated one-by-one in stable member UUID order, so
-- attendance shares always add up exactly to the collection amount.
create or replace function public.record_bhajan(
  p_household_id uuid,
  p_title text,
  p_held_on date,
  p_collection_paise bigint,
  p_attendee_ids uuid[]
) returns uuid
language plpgsql security definer
set search_path = public, pg_temp
as $$
declare
  v_bhajan_id uuid;
  v_count integer;
  v_base bigint;
  v_remainder bigint;
  v_member record;
  v_position integer := 0;
  v_share bigint;
begin
  if auth.uid() is null or not public.is_household_member(p_household_id) then raise exception 'Not a household member'; end if;
  if p_title is null or length(trim(p_title)) = 0 then raise exception 'Bhajan title required'; end if;
  if p_collection_paise < 0 then raise exception 'Invalid collection'; end if;
  if p_attendee_ids is null or cardinality(p_attendee_ids) = 0 then raise exception 'At least one attendee required'; end if;
  if (select count(distinct x) from unnest(p_attendee_ids) x) <> cardinality(p_attendee_ids) then raise exception 'Duplicate attendee'; end if;
  select count(*) into v_count from public.members m
    where m.household_id = p_household_id and m.active and m.id = any(p_attendee_ids);
  if v_count <> cardinality(p_attendee_ids) then raise exception 'Attendee list contains an invalid member'; end if;

  insert into public.bhajans(household_id, title, held_on, collection_paise, created_by)
  values (p_household_id, trim(p_title), p_held_on, p_collection_paise, auth.uid())
  returning id into v_bhajan_id;

  v_base := p_collection_paise / v_count;
  v_remainder := mod(p_collection_paise, v_count);
  for v_member in
    select m.id from public.members m where m.id = any(p_attendee_ids) order by m.id
  loop
    v_position := v_position + 1;
    v_share := v_base + case when v_position <= v_remainder then 1 else 0 end;
    insert into public.attendance(household_id, bhajan_id, member_id, share_paise)
    values (p_household_id, v_bhajan_id, v_member.id, v_share);
    if v_share > 0 then
      insert into public.ledger_transactions(household_id, member_id, amount_paise, transaction_type, description, bhajan_id, created_by)
      values (p_household_id, v_member.id, v_share, 'bhajan_share', trim(p_title), v_bhajan_id, auth.uid());
    end if;
  end loop;
  return v_bhajan_id;
end;
$$;

create or replace function public.record_expense(
  p_household_id uuid,
  p_title text,
  p_amount_paise bigint,
  p_expense_type text,
  p_member_ids uuid[],
  p_spent_on date default current_date
) returns uuid
language plpgsql security definer
set search_path = public, pg_temp
as $$
declare
  v_expense_id uuid;
  v_count integer;
  v_base bigint;
  v_remainder bigint;
  v_member record;
  v_position integer := 0;
  v_share bigint;
  v_tx_type text;
begin
  if auth.uid() is null or not public.is_household_member(p_household_id) then raise exception 'Not a household member'; end if;
  if p_title is null or length(trim(p_title)) = 0 or p_amount_paise <= 0 then raise exception 'Invalid expense'; end if;
  if p_expense_type not in ('individual', 'shared') then raise exception 'Invalid expense type'; end if;
  if p_member_ids is null or cardinality(p_member_ids) = 0 then raise exception 'Select at least one member'; end if;
  if (select count(distinct x) from unnest(p_member_ids) x) <> cardinality(p_member_ids) then raise exception 'Duplicate member'; end if;
  if p_expense_type = 'individual' and cardinality(p_member_ids) <> 1 then raise exception 'Select exactly one person for an individual expense'; end if;
  select count(*) into v_count from public.members m
    where m.household_id = p_household_id and m.active and m.id = any(p_member_ids);
  if v_count <> cardinality(p_member_ids) then raise exception 'Expense contains an invalid member'; end if;

  insert into public.expenses(household_id, title, amount_paise, expense_type, spent_on, created_by)
  values (p_household_id, trim(p_title), p_amount_paise, p_expense_type, p_spent_on, auth.uid())
  returning id into v_expense_id;

  v_base := p_amount_paise / v_count;
  v_remainder := mod(p_amount_paise, v_count);
  v_tx_type := case when p_expense_type = 'individual' then 'individual_expense' else 'shared_expense' end;
  for v_member in
    select m.id from public.members m where m.id = any(p_member_ids) order by m.id
  loop
    v_position := v_position + 1;
    v_share := v_base + case when v_position <= v_remainder then 1 else 0 end;
    insert into public.expense_shares(household_id, expense_id, member_id, amount_paise)
    values (p_household_id, v_expense_id, v_member.id, v_share);
    if v_share > 0 then
      insert into public.ledger_transactions(household_id, member_id, amount_paise, transaction_type, description, expense_id, created_by)
      values (p_household_id, v_member.id, -v_share, v_tx_type, trim(p_title), v_expense_id, auth.uid());
    end if;
  end loop;
  return v_expense_id;
end;
$$;

-- Views aggregate the immutable transaction ledger. security_invoker ensures
-- the caller's RLS permissions remain in force.
create or replace view public.member_balances with (security_invoker = true) as
select m.household_id, m.id as member_id, m.name as member_name,
  coalesce(sum(t.amount_paise) filter (where t.amount_paise > 0), 0)::bigint as earned_paise,
  coalesce(-sum(t.amount_paise) filter (where t.amount_paise < 0), 0)::bigint as expense_paise,
  coalesce(sum(t.amount_paise), 0)::bigint as balance_paise
from public.members m left join public.ledger_transactions t on t.member_id = m.id and t.household_id = m.household_id
where m.active
group by m.household_id, m.id, m.name;

create or replace view public.household_summary with (security_invoker = true) as
select h.id as household_id,
  coalesce((select sum(b.collection_paise) from public.bhajans b where b.household_id = h.id), 0)::bigint as total_income_paise,
  coalesce((select sum(e.amount_paise) from public.expenses e where e.household_id = h.id), 0)::bigint as total_expense_paise,
  (select count(*) from public.members m where m.household_id = h.id and m.active)::integer as member_count,
  (select count(*) from public.bhajans b where b.household_id = h.id)::integer as bhajan_count
from public.households h;

-- Explicit least-privilege grants. No client can directly alter the financial
-- ledger, attendance, bhajan or expense rows; the RPCs do that atomically.
grant select on public.households, public.household_members, public.members, public.bhajans,
  public.attendance, public.expenses, public.expense_shares, public.ledger_transactions to authenticated;
grant insert, update on public.members to authenticated;
grant select on public.member_balances, public.household_summary to authenticated;
revoke all on function public.create_household(text) from public, anon;
revoke all on function public.join_household(text) from public, anon;
revoke all on function public.get_household_invite_code(uuid) from public, anon;
revoke all on function public.record_bhajan(uuid, text, date, bigint, uuid[]) from public, anon;
revoke all on function public.record_expense(uuid, text, bigint, text, uuid[], date) from public, anon;
grant execute on function public.create_household(text) to authenticated;
grant execute on function public.join_household(text) to authenticated;
grant execute on function public.get_household_invite_code(uuid) to authenticated;
grant execute on function public.record_bhajan(uuid, text, date, bigint, uuid[]) to authenticated;
grant execute on function public.record_expense(uuid, text, bigint, text, uuid[], date) to authenticated;
