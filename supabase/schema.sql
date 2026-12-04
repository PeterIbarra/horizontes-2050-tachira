-- Horizontes Venezuela 2050 · Táchira — esquema de la base de datos (Supabase / PostgreSQL)
-- Se ejecuta UNA vez en el editor SQL de un proyecto de Supabase nuevo e independiente del de Mérida.
-- No contiene códigos ni claves. El código de relatores se fija aparte con private.fijar_codigo('...').

create extension if not exists pgcrypto with schema extensions;

-- ---------- Ajustes privados (no expuestos por la API) ----------
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
create table if not exists private.ajustes (k text primary key, v text not null);

-- Fija o cambia el código de relatores. Solo se puede ejecutar desde el editor SQL (rol postgres).
create or replace function private.fijar_codigo(nuevo text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if nuevo is null or char_length(trim(nuevo)) < 10 then
    raise exception 'El código debe tener al menos 10 caracteres';
  end if;
  insert into private.ajustes (k, v)
  values ('codigo_hash', extensions.crypt(upper(trim(nuevo)), extensions.gen_salt('bf', 8)))
  on conflict (k) do update set v = excluded.v;
end $$;
revoke all on function private.fijar_codigo(text) from public, anon, authenticated;

-- ¿La petición trae un código de relator válido en la cabecera x-relator?
create or replace function public.es_relator() returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from private.ajustes a
    where a.k = 'codigo_hash'
      and a.v = extensions.crypt(
        upper(coalesce(nullif(current_setting('request.headers', true), '')::json ->> 'x-relator', '')), a.v)
  );
$$;
revoke all on function public.es_relator() from public;
grant execute on function public.es_relator() to anon, authenticated;

-- Cambia el código desde la página o la API, solo si la petición trae el código actual en x-relator.
create or replace function public.cambiar_codigo(nuevo text) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  if not public.es_relator() then
    raise exception 'Código de relator no válido' using errcode = '42501';
  end if;
  perform private.fijar_codigo(nuevo);
  return true;
end $$;
revoke all on function public.cambiar_codigo(text) from public;
grant execute on function public.cambiar_codigo(text) to anon, authenticated;

-- ---------- Tablas del taller ----------
-- Sesiones: cada sesión del taller tiene sus propios grupos (y, a través de ellos, votos, notas y señales nuevas).
create table if not exists public.sesiones (
  id     text primary key check (id ~ '^s[a-z0-9-]{1,40}$'),
  nombre text not null check (char_length(trim(nombre)) between 1 and 80),
  creado bigint not null default (extract(epoch from now()) * 1000)::bigint,
  cerrada boolean not null default false,       -- cerrada: los participantes ya no pueden escribir
  titulo text check (char_length(titulo) <= 80),  -- p. ej. 'Táchira', 'Universidad Metropolitana'
  banco jsonb,                                   -- banco de señales propio {CL, SIG, meta}; null + titulo 'Táchira' = banco incrustado
  preguntas jsonb                                -- textos de las preguntas; null = predeterminadas
);
insert into public.sesiones (id, nombre, titulo) values ('s1', 'Sesión 1', 'Táchira') on conflict (id) do nothing;

create table if not exists public.grupos (
  id       text primary key check (id ~ '^g[a-z0-9]{4,40}$'),
  sesion   text not null default 's1' references public.sesiones(id),
  nombre   text not null default '' check (char_length(nombre) <= 60),
  relator  text not null default '' check (char_length(relator) <= 80),
  cluster  text check (cluster ~ '^C[0-9]{1,3}$'),
  ruedas   jsonb not null default '[]'::jsonb,
  activa   int  not null default 1 check (activa between 1 and 20),
  fusion   jsonb not null default '{}'::jsonb,
  porque   text not null default '' check (char_length(porque) <= 4000),
  movidas  jsonb not null default '[]'::jsonb,
  nuevas   jsonb not null default '[]'::jsonb,
  timer    jsonb,
  creado   bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create table if not exists public.notas (
  id      text primary key check (id ~ '^n[a-z0-9]{4,40}$'),
  grupo   text not null references public.grupos(id) on delete cascade,
  rueda   int  not null default 1 check (rueda between 1 and 20),
  anillo  text not null check (anillo in ('a', 'b', 'c', 'd')),  -- a/b/c: anillos de la rueda · d: notas de discusión
  tipo    text not null default 'nota' check (tipo in ('nota', 'oportunidad', 'riesgo', 'accion')),
  texto   text not null check (char_length(trim(texto)) between 1 and 600),
  quien   text not null default '' check (char_length(quien) <= 80),
  cuando  text not null default '' check (char_length(cuando) <= 40),
  t       bigint not null default (extract(epoch from now()) * 1000)::bigint,
  editado bigint
);

create table if not exists public.votos (
  id      text primary key check (id ~ '^v[a-z0-9]{4,40}$'),
  grupo   text not null references public.grupos(id) on delete cascade,
  cluster text not null check (cluster ~ '^C[0-9]{1,3}$'),
  persona text not null default 'relator' check (char_length(persona) <= 40),
  t       bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create table if not exists public.senales (
  id          text primary key check (id ~ '^s[a-z0-9]{4,40}$'),
  grupo       text not null references public.grupos(id) on delete cascade,
  cluster     text check (cluster ~ '^C[0-9]{1,3}$'),
  nombre      text not null check (char_length(trim(nombre)) between 1 and 140),
  descripcion text not null default '' check (char_length(descripcion) <= 600),
  escala      text not null default '' check (char_length(escala) <= 80),
  t           bigint not null default (extract(epoch from now()) * 1000)::bigint
);

create index if not exists notas_grupo_idx   on public.notas (grupo);
create index if not exists votos_grupo_idx   on public.votos (grupo);
create index if not exists senales_grupo_idx on public.senales (grupo);

-- ---------- Permisos (RLS): se validan en la base de datos ----------
alter table public.sesiones enable row level security;
alter table public.grupos  enable row level security;
alter table public.notas   enable row level security;
alter table public.votos   enable row level security;
alter table public.senales enable row level security;

-- Todos pueden leer el tablero
create policy "leer sesiones" on public.sesiones for select to anon, authenticated using (true);
create policy "relatores crean sesiones" on public.sesiones for insert to anon, authenticated with check ((select public.es_relator()));
create policy "relatores editan sesiones" on public.sesiones for update to anon, authenticated using ((select public.es_relator())) with check ((select public.es_relator()));
create policy "leer grupos"  on public.grupos  for select to anon, authenticated using (true);
create policy "leer notas"   on public.notas   for select to anon, authenticated using (true);
create policy "leer votos"   on public.votos   for select to anon, authenticated using (true);
create policy "leer senales" on public.senales for select to anon, authenticated using (true);

-- Grupos (crear, editar, elegir/fusionar clústeres, ruedas, justificación, temporizador, borrar): solo relatores
create policy "relatores crean grupos"  on public.grupos for insert to anon, authenticated with check ((select public.es_relator()));
create policy "relatores editan grupos" on public.grupos for update to anon, authenticated using ((select public.es_relator())) with check ((select public.es_relator()));
create policy "relatores borran grupos" on public.grupos for delete to anon, authenticated using ((select public.es_relator()));

-- Notas de la rueda: cualquiera agrega ideas; solo relatores editan o borran
create policy "todos agregan ideas en sesiones abiertas" on public.notas for insert to anon, authenticated with check (
  (select public.es_relator())
  or exists (select 1 from public.grupos g join public.sesiones s on s.id = g.sesion where g.id = grupo and not s.cerrada)
);
create policy "relatores editan notas"  on public.notas for update to anon, authenticated using ((select public.es_relator())) with check ((select public.es_relator()));
create policy "relatores borran notas"  on public.notas for delete to anon, authenticated using ((select public.es_relator()));

-- Votos: solo relatores
create policy "relatores votan"         on public.votos for insert to anon, authenticated with check ((select public.es_relator()));
create policy "relatores quitan votos"  on public.votos for delete to anon, authenticated using ((select public.es_relator()));

-- Señales nuevas: solo relatores
create policy "relatores agregan senales" on public.senales for insert to anon, authenticated with check ((select public.es_relator()));
create policy "relatores editan senales"  on public.senales for update to anon, authenticated using ((select public.es_relator())) with check ((select public.es_relator()));
create policy "relatores borran senales"  on public.senales for delete to anon, authenticated using ((select public.es_relator()));

-- Privilegios de tabla explícitos (las políticas RLS de arriba deciden qué filas y operaciones se permiten)
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on public.grupos, public.notas, public.votos, public.senales to anon, authenticated;
grant select, insert, update on public.sesiones to anon, authenticated;

-- ---------- Tiempo real ----------
alter publication supabase_realtime add table public.sesiones, public.grupos, public.notas, public.votos, public.senales;
