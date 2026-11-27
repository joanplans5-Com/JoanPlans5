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

-- 6. Usuarios con contraseña --------------------------------------------------
-- El administrador (rol 'junta') crea usuarios con contraseña desde la app. Nadie más puede.
create extension if not exists pgcrypto with schema extensions;

create or replace function privado.guardar_usuario(p_email text, p_password text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid; v_email text := lower(trim(p_email));
begin
  select id into v_id from auth.users where lower(email) = v_email;
  if v_id is null then
    v_id := gen_random_uuid();
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
      raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
      confirmation_token, email_change, email_change_token_new, recovery_token)
    values ('00000000-0000-0000-0000-000000000000', v_id, 'authenticated', 'authenticated', v_email,
      extensions.crypt(p_password, extensions.gen_salt('bf')), now(),
      '{"provider":"email","providers":["email"]}'::jsonb, '{}'::jsonb, now(), now(), '', '', '', '');
    insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
    values (gen_random_uuid(), v_id, v_id::text,
      jsonb_build_object('sub', v_id::text, 'email', v_email, 'email_verified', true), 'email', now(), now(), now());
  else
    update auth.users set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')),
      email_confirmed_at = coalesce(email_confirmed_at, now()), updated_at = now()
    where id = v_id;
  end if;
  return v_id;
end $$;
revoke execute on function privado.guardar_usuario(text, text) from public, anon, authenticated;

create or replace function public.admin_crear_usuario(p_email text, p_password text, p_rol text default 'vecino', p_piso text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if privado.mi_rol() is distinct from 'junta' then raise exception 'Solo el administrador puede crear usuarios'; end if;
  if coalesce(length(p_password), 0) < 8 then raise exception 'La contraseña debe tener al menos 8 caracteres'; end if;
  if p_rol not in ('vecino','junta') then raise exception 'Rol no válido'; end if;
  perform privado.guardar_usuario(p_email, p_password);
  insert into public.miembros (email, rol, piso) values (lower(trim(p_email)), p_rol, nullif(p_piso, ''))
    on conflict (email) do update set rol = excluded.rol, piso = excluded.piso;
end $$;

create or replace function public.admin_cambiar_contrasena(p_email text, p_password text)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if privado.mi_rol() is distinct from 'junta' then raise exception 'Solo el administrador puede cambiar contraseñas'; end if;
  if coalesce(length(p_password), 0) < 8 then raise exception 'La contraseña debe tener al menos 8 caracteres'; end if;
  if not exists (select 1 from public.miembros where email = lower(trim(p_email))) then raise exception 'Ese usuario no existe'; end if;
  perform privado.guardar_usuario(p_email, p_password);
end $$;

create or replace function public.admin_quitar_usuario(p_email text)
returns void language plpgsql security definer set search_path = '' as $$
declare v_email text := lower(trim(p_email));
begin
  if privado.mi_rol() is distinct from 'junta' then raise exception 'Solo el administrador puede quitar usuarios'; end if;
  if v_email = lower(auth.jwt() ->> 'email') then raise exception 'No puedes quitarte a ti mismo'; end if;
  delete from public.miembros where email = v_email;
  delete from auth.users where lower(email) = v_email;
end $$;

revoke execute on function public.admin_crear_usuario(text, text, text, text) from public, anon;
revoke execute on function public.admin_cambiar_contrasena(text, text) from public, anon;
revoke execute on function public.admin_quitar_usuario(text) from public, anon;
grant execute on function public.admin_crear_usuario(text, text, text, text) to authenticated;
grant execute on function public.admin_cambiar_contrasena(text, text) to authenticated;
grant execute on function public.admin_quitar_usuario(text) to authenticated;

-- 7. Nombre de cada usuario y listado para el administrador ------------------
alter table public.miembros add column if not exists nombre text;

drop function if exists public.admin_crear_usuario(text, text, text, text);
create or replace function public.admin_crear_usuario(p_email text, p_password text, p_rol text default 'vecino', p_piso text default null, p_nombre text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if privado.mi_rol() is distinct from 'junta' then raise exception 'Solo el administrador puede crear usuarios'; end if;
  if coalesce(length(p_password), 0) < 8 then raise exception 'La contraseña debe tener al menos 8 caracteres'; end if;
  if p_rol not in ('vecino','junta') then raise exception 'Rol no válido'; end if;
  perform privado.guardar_usuario(p_email, p_password);
  insert into public.miembros (email, rol, piso, nombre) values (lower(trim(p_email)), p_rol, nullif(p_piso, ''), nullif(trim(p_nombre), ''))
    on conflict (email) do update set rol = excluded.rol, piso = excluded.piso, nombre = coalesce(excluded.nombre, public.miembros.nombre);
end $$;
revoke execute on function public.admin_crear_usuario(text, text, text, text, text) from public, anon;
grant execute on function public.admin_crear_usuario(text, text, text, text, text) to authenticated;

create or replace function public.admin_listar_usuarios()
returns table (email text, nombre text, piso text, rol text, alta timestamptz, ultimo_acceso timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
  if privado.mi_rol() is distinct from 'junta' then raise exception 'Solo el administrador puede ver los usuarios'; end if;
  return query
    select m.email, m.nombre, m.piso, m.rol, m.creado, u.last_sign_in_at
    from public.miembros m left join auth.users u on lower(u.email) = m.email
    order by (m.rol = 'junta') desc, m.piso nulls last, m.email;
end $$;
revoke execute on function public.admin_listar_usuarios() from public, anon;
grant execute on function public.admin_listar_usuarios() to authenticated;

-- 8. Administrador (la contraseña se crea aparte, nunca en este archivo) ---------------------------------------------
insert into public.miembros (email, rol, nombre) values ('joanplans5@googlemail.com', 'junta', 'Joan Plans')
  on conflict (email) do update set rol = 'junta';

-- Solicitudes de acceso desde la pantalla de login (cualquiera envía, solo la junta ve y borra)
create table if not exists public.solicitudes (
  id bigint generated always as identity primary key,
  nombre text not null check (char_length(nombre) between 2 and 100),
  piso text check (char_length(piso) <= 20),
  email text not null check (char_length(email) <= 120 and email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  mensaje text check (char_length(mensaje) <= 500),
  creado timestamptz not null default now()
);
alter table public.solicitudes enable row level security;
revoke all on public.solicitudes from anon, authenticated;
grant insert (nombre, piso, email, mensaje) on public.solicitudes to anon, authenticated;
grant select, delete on public.solicitudes to authenticated;
create policy "cualquiera solicita" on public.solicitudes for insert to anon, authenticated with check (true);
create policy "junta ve" on public.solicitudes for select to authenticated using (privado.mi_rol() = 'junta');
create policy "junta borra" on public.solicitudes for delete to authenticated using (privado.mi_rol() = 'junta');

-- Nombres de los titulares: solo los ve la junta y cada titular el suyo (minimización de datos)
create or replace function privado.mi_piso() returns text language sql stable security definer set search_path to '' as $$
  select piso from public.miembros where email = lower(coalesce(auth.jwt() ->> 'email', ''))
$$;
revoke all on function privado.mi_piso() from public;
grant execute on function privado.mi_piso() to authenticated;
create table if not exists public.titulares (id text primary key, piso text not null, nombre text not null default '' check (char_length(nombre) <= 200));
alter table public.titulares enable row level security;
revoke all on public.titulares from anon, authenticated;
grant select, insert, update, delete on public.titulares to authenticated;
create policy "junta todo" on public.titulares for all to authenticated using (privado.mi_rol() = 'junta') with check (privado.mi_rol() = 'junta');
create policy "cada uno el suyo" on public.titulares for select to authenticated using (piso = privado.mi_piso());

-- El historial de cambios solo lo ve la junta
drop policy if exists "historial: leer" on public.docs_historial;
create policy "historial: junta" on public.docs_historial for select to authenticated using (privado.mi_rol() = 'junta');
