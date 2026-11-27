-- VecinGo · esquema y datos para Supabase
-- Paso 1 de 2. Ejecuta este archivo entero en Supabase → SQL Editor → New query → Run.
-- Paso 2: ejecuta datos.sql (se entrega aparte, no está en el repositorio).
-- El primer miembro de la junta es joanplans5@googlemail.com (sección 7). Puedes añadir más ahí o desde la app.

-- 1. Tablas --------------------------------------------------------------
create table if not exists public.miembros (
  email  text primary key check (email = lower(email)),
  rol    text not null check (rol in ('vecino','junta')),
  piso   text,
  creado timestamptz not null default now()
);

create table if not exists public.docs (
  coleccion  text not null,
  id         text not null,
  data       jsonb not null,
  updated_at timestamptz not null default now(),
  updated_by text default lower(auth.jwt() ->> 'email'),
  primary key (coleccion, id)
);

-- Registro de todos los cambios: quién cambió qué y cuándo
create table if not exists public.docs_historial (
  n          bigint generated always as identity primary key,
  coleccion  text not null,
  id         text not null,
  accion     text not null,
  antes      jsonb,
  despues    jsonb,
  por        text default lower(auth.jwt() ->> 'email'),
  cuando     timestamptz not null default now()
);

-- 2. Funciones ------------------------------------------------------------
-- mi_rol() vive en un esquema privado para que no se pueda llamar desde la API.
create schema if not exists privado;
grant usage on schema privado to authenticated;

create or replace function privado.mi_rol() returns text
language sql stable security definer set search_path = '' as $$
  select rol from public.miembros where email = lower(coalesce(auth.jwt() ->> 'email', ''))
$$;
revoke execute on function privado.mi_rol() from public, anon;
grant execute on function privado.mi_rol() to authenticated;

create or replace function public.docs_tocar() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op in ('INSERT','UPDATE') then
    new.updated_at := now();
    new.updated_by := lower(auth.jwt() ->> 'email');
  end if;
  insert into public.docs_historial (coleccion, id, accion, antes, despues)
  values (coalesce(new.coleccion, old.coleccion), coalesce(new.id, old.id), tg_op,
          case when tg_op <> 'INSERT' then old.data end,
          case when tg_op <> 'DELETE' then new.data end);
  return coalesce(new, old);
end $$;
revoke execute on function public.docs_tocar() from public, anon, authenticated;

drop trigger if exists docs_tocar on public.docs;
create trigger docs_tocar before insert or update or delete on public.docs
  for each row execute function public.docs_tocar();

-- 3. Seguridad (RLS) -------------------------------------------------------
-- Solo los emails dados de alta en «miembros» pueden leer. Solo la junta puede escribir.
alter table public.miembros       enable row level security;
alter table public.docs           enable row level security;
alter table public.docs_historial enable row level security;

drop policy if exists "miembros: leer"     on public.miembros;
drop policy if exists "miembros: junta"    on public.miembros;
drop policy if exists "docs: leer"         on public.docs;
drop policy if exists "docs: junta"        on public.docs;
drop policy if exists "historial: leer"    on public.docs_historial;

create policy "miembros: leer"  on public.miembros for select to authenticated
  using (email = lower(auth.jwt() ->> 'email') or privado.mi_rol() = 'junta');
create policy "miembros: junta" on public.miembros for all to authenticated
  using (privado.mi_rol() = 'junta') with check (privado.mi_rol() = 'junta');

create policy "docs: leer"  on public.docs for select to authenticated
  using (privado.mi_rol() is not null);
create policy "docs: junta" on public.docs for all to authenticated
  using (privado.mi_rol() = 'junta') with check (privado.mi_rol() = 'junta');

create policy "historial: leer" on public.docs_historial for select to authenticated
  using (privado.mi_rol() is not null);

revoke all on public.miembros, public.docs, public.docs_historial from anon;
grant select, insert, update, delete on public.miembros, public.docs to authenticated;
grant select on public.docs_historial to authenticated;

-- 4. Tiempo real -------------------------------------------------------------
do $$ begin
  alter publication supabase_realtime add table public.docs;
exception when duplicate_object then null; end $$;

-- 5. Documentos (facturas y extractos) ------------------------------------------
insert into storage.buckets (id, name, public) values ('documentos', 'documentos', false)
  on conflict (id) do nothing;

drop policy if exists "documentos: leer"  on storage.objects;
drop policy if exists "documentos: junta" on storage.objects;
create policy "documentos: leer" on storage.objects for select to authenticated
  using (bucket_id = 'documentos' and privado.mi_rol() is not null);
create policy "documentos: junta" on storage.objects for all to authenticated
  using (bucket_id = 'documentos' and privado.mi_rol() = 'junta')
  with check (bucket_id = 'documentos' and privado.mi_rol() = 'junta');

-- 6. Primer miembro de la junta ---------------------------------------------
insert into public.miembros (email, rol) values ('joanplans5@googlemail.com', 'junta')
  on conflict (email) do update set rol = 'junta';
