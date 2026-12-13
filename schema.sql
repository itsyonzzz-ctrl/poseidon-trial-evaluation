-- Jalankan seluruh SQL ini di Supabase Dashboard > SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  role text not null check (role in ('admin','evaluator','player')) default 'evaluator',
  created_at timestamptz not null default now()
);

create table if not exists public.players (
  id uuid primary key default gen_random_uuid(),
  nickname text not null,
  uid text,
  role_name text,
  status text not null default 'Trial',
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);

create table if not exists public.evaluations (
  id uuid primary key default gen_random_uuid(),
  player_id uuid not null references public.players(id) on delete cascade,
  stage text not null check (stage in ('solo','duo','sniper','squad')),
  evaluator_id uuid not null references auth.users(id) on delete cascade,
  scores jsonb not null default '{}'::jsonb,
  stage_score numeric(5,2) not null check (stage_score >= 0 and stage_score <= 100),
  attitude_score numeric(5,2) check (attitude_score >= 0 and attitude_score <= 100),
  notes text,
  updated_at timestamptz not null default now(),
  unique(player_id,stage,evaluator_id)
);

create or replace function public.current_role()
returns text language sql stable security definer set search_path=public
as $$ select role from public.profiles where id=auth.uid() $$;

alter table public.profiles enable row level security;
alter table public.players enable row level security;
alter table public.evaluations enable row level security;

drop policy if exists "profiles read own or admin" on public.profiles;
create policy "profiles read own or admin" on public.profiles for select to authenticated
using (id=auth.uid() or public.current_role()='admin');
drop policy if exists "admin manage profiles" on public.profiles;
create policy "admin manage profiles" on public.profiles for all to authenticated
using (public.current_role()='admin') with check (public.current_role()='admin');

drop policy if exists "authenticated read players" on public.players;
create policy "authenticated read players" on public.players for select to authenticated using (true);
drop policy if exists "admin manage players" on public.players;
create policy "admin manage players" on public.players for all to authenticated
using (public.current_role()='admin') with check (public.current_role()='admin');

drop policy if exists "authenticated read evaluations" on public.evaluations;
create policy "authenticated read evaluations" on public.evaluations for select to authenticated using (true);
drop policy if exists "evaluators insert own evaluations" on public.evaluations;
create policy "evaluators insert own evaluations" on public.evaluations for insert to authenticated
with check (evaluator_id=auth.uid() and public.current_role() in ('admin','evaluator'));
drop policy if exists "evaluators update own evaluations" on public.evaluations;
create policy "evaluators update own evaluations" on public.evaluations for update to authenticated
using (evaluator_id=auth.uid() or public.current_role()='admin')
with check (evaluator_id=auth.uid() or public.current_role()='admin');
drop policy if exists "admin delete evaluations" on public.evaluations;
create policy "admin delete evaluations" on public.evaluations for delete to authenticated
using (public.current_role()='admin');

-- PENTING: buat user melalui Authentication > Users > Add user.
-- Setelah user dibuat, jalankan perintah di bawah dengan UUID user tersebut.
-- Jadikan akun pertama sebagai admin:
-- insert into public.profiles (id, display_name, role)
-- values ('UUID-USER-DARI-AUTH', 'Admin Poseidon', 'admin');
-- Untuk evaluator:
-- insert into public.profiles (id, display_name, role)
-- values ('UUID-USER-DARI-AUTH', 'Nama Evaluator', 'evaluator');
