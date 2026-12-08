-- ============================================================================
-- RIBERA FILMS · Backend Supabase para GitHub Pages
-- Ejecutar COMPLETO en Supabase > SQL Editor, una única vez.
-- NO requiere claves secretas en el frontend.
-- ============================================================================

create schema if not exists private;

-- Helpers de seguridad en schema no expuesto a la API de Supabase.
create table if not exists public.team_members (
  email text primary key check (email = lower(email)),
  role text not null check (role in ('admin','editor','viewer')),
  created_at timestamptz not null default now()
);

create or replace function private.is_member()
returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and exists (
    select 1 from public.team_members
    where email = lower(auth.jwt()->>'email')
  );
$$;

create or replace function private.can_edit()
returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and exists (
    select 1 from public.team_members
    where email = lower(auth.jwt()->>'email') and role in ('admin','editor')
  );
$$;

create or replace function private.is_admin()
returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and exists (
    select 1 from public.team_members
    where email = lower(auth.jwt()->>'email') and role = 'admin'
  );
$$;

-- Evitar ejecutar estas funciones sin sesión autenticada.
revoke all on function private.is_member() from public;
revoke all on function private.can_edit() from public;
revoke all on function private.is_admin() from public;
grant usage on schema private to authenticated;
grant execute on function private.is_member() to authenticated;
grant execute on function private.can_edit() to authenticated;
grant execute on function private.is_admin() to authenticated;

create table if not exists public.projects (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(btrim(name)) between 1 and 120),
  type text not null default 'Cortometraje',
  client text not null default '',
  status text not null default 'Desarrollo'
    check (status in ('Desarrollo','Preproducción','Rodaje','Postproducción','Finalizado')),
  currency text not null default 'ARS' check (currency in ('ARS','USD')),
  budget numeric(16,2) not null default 0 check (budget >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.transactions (
  id uuid primary key default gen_random_uuid(),
  date date not null default current_date,
  description text not null check (length(btrim(description)) between 1 and 160),
  type text not null check (type in ('ingreso','egreso')),
  amount numeric(16,2) not null check (amount > 0),
  currency text not null default 'ARS' check (currency in ('ARS','USD')),
  category text not null check (length(btrim(category)) between 1 and 80),
  project_id uuid references public.projects(id) on delete set null,
  counterparty text not null default '',
  payment_method text not null default 'Transferencia',
  status text not null default 'pendiente' check (status in ('confirmado','pendiente')),
  receipt_url text not null default '',
  notes text not null default '',
  created_by uuid default auth.uid(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.transactions add column if not exists client text not null default '';
create index if not exists ix_transactions_date on public.transactions(date desc);
create index if not exists ix_transactions_project on public.transactions(project_id);
create index if not exists ix_transactions_currency_status on public.transactions(currency,status);

create or replace function private.touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end; $$;

-- Un movimiento nunca se puede vincular con un proyecto de otra moneda.
create or replace function private.validate_transaction_currency()
returns trigger language plpgsql set search_path = '' as $$
declare project_currency text;
begin
  if new.project_id is not null then
    select currency into project_currency from public.projects where id = new.project_id;
    if project_currency is not null and project_currency <> new.currency then
      raise exception 'La moneda del movimiento no coincide con la produccion.';
    end if;
  end if;
  return new;
end; $$;

-- Después de agregar gastos o ingresos, no se puede cambiar la moneda del proyecto.
create or replace function private.prevent_project_currency_change()
returns trigger language plpgsql set search_path = '' as $$
begin
  if new.currency is distinct from old.currency
    and exists(select 1 from public.transactions where project_id = old.id) then
      raise exception 'No se puede cambiar la moneda de una produccion con movimientos.';
  end if;
  return new;
end; $$;

drop trigger if exists trg_project_updated on public.projects;
create trigger trg_project_updated before update on public.projects
for each row execute function private.touch_updated_at();
drop trigger if exists trg_transaction_updated on public.transactions;
create trigger trg_transaction_updated before update on public.transactions
for each row execute function private.touch_updated_at();
drop trigger if exists trg_transaction_currency on public.transactions;
create trigger trg_transaction_currency before insert or update on public.transactions
for each row execute function private.validate_transaction_currency();
drop trigger if exists trg_project_currency on public.projects;
create trigger trg_project_currency before update of currency on public.projects
for each row execute function private.prevent_project_currency_change();

-- Permisos en la API.
revoke all on public.team_members from anon;
revoke all on public.projects from anon;
revoke all on public.transactions from anon;
grant select,insert,update,delete on public.team_members to authenticated;
grant select,insert,update,delete on public.projects to authenticated;
grant select,insert,update,delete on public.transactions to authenticated;

alter table public.team_members enable row level security;
alter table public.projects enable row level security;
alter table public.transactions enable row level security;

-- Quitar políticas anteriores con los mismos nombres para poder volver a ejecutar.
drop policy if exists "team_read" on public.team_members;
drop policy if exists "team_add" on public.team_members;
drop policy if exists "team_remove" on public.team_members;
drop policy if exists "projects_read" on public.projects;
drop policy if exists "projects_insert" on public.projects;
drop policy if exists "projects_update" on public.projects;
drop policy if exists "projects_delete" on public.projects;
drop policy if exists "transactions_read" on public.transactions;
drop policy if exists "transactions_insert" on public.transactions;
drop policy if exists "transactions_update" on public.transactions;
drop policy if exists "transactions_delete" on public.transactions;

create policy "team_read" on public.team_members for select to authenticated
using ((select private.is_member()));

-- Un administrador puede autorizar editores o lectores, pero NO crear otro admin
-- mediante la app. Los administradores se designan desde SQL Editor.
create policy "team_add" on public.team_members for insert to authenticated
with check ((select private.is_admin()) and role in ('editor','viewer'));

-- Un admin original no puede eliminarse desde la app.
create policy "team_remove" on public.team_members for delete to authenticated
using ((select private.is_admin()) and role <> 'admin');

create policy "projects_read" on public.projects for select to authenticated
using ((select private.is_member()));
create policy "projects_insert" on public.projects for insert to authenticated
with check ((select private.can_edit()));
create policy "projects_update" on public.projects for update to authenticated
using ((select private.can_edit())) with check ((select private.can_edit()));
create policy "projects_delete" on public.projects for delete to authenticated
using ((select private.can_edit()));

create policy "transactions_read" on public.transactions for select to authenticated
using ((select private.is_member()));
create policy "transactions_insert" on public.transactions for insert to authenticated
with check ((select private.can_edit()));
create policy "transactions_update" on public.transactions for update to authenticated
using ((select private.can_edit())) with check ((select private.can_edit()));
create policy "transactions_delete" on public.transactions for delete to authenticated
using ((select private.can_edit()));

-- Tiempo real: recarga las pantallas de los usuarios conectados.
-- Requiere publication 'supabase_realtime' (habitual en los proyectos Supabase).
do $$
begin
  if exists(select 1 from pg_publication where pubname = 'supabase_realtime') then
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'projects') then
      alter publication supabase_realtime add table public.projects;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'transactions') then
      alter publication supabase_realtime add table public.transactions;
    end if;
    if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'team_members') then
      alter publication supabase_realtime add table public.team_members;
    end if;
  end if;
end $$;

-- ============================================================================
-- ÚLTIMO PASO: CREAR EL PRIMER ADMINISTRADOR
-- 1. Registrarse en la web con correo y contraseña.
-- 2. Confirmar el correo (si la verificación de email está activada).
-- 3. Reemplazar la dirección siguiente por su email y EJECUTAR ESTA LÍNEA
--    por separado en Supabase SQL Editor (no desde el navegador).
--
-- insert into public.team_members (email,role)
-- values ('tu-correo@ejemplo.com','admin')
-- on conflict (email) do update set role='admin';
--
-- No agregar datos reales ni credenciales en archivos públicos de GitHub.
-- ============================================================================
