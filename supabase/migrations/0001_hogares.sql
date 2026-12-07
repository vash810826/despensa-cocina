-- Despensa & Cocina: esquema inicial
-- Un "hogar" guarda todo el estado de la app (ingredientes, platillos, menú, lista) en un jsonb.
-- Varias cuentas pueden pertenecer al mismo hogar (pareja, familia) mediante invitaciones.

create extension if not exists pgcrypto;

create table public.hogares (
  id          uuid primary key default gen_random_uuid(),
  nombre      text not null default 'Mi hogar',
  creado_por  uuid not null default auth.uid() references auth.users(id) on delete cascade,
  estado      jsonb not null default '{}'::jsonb,
  ts          bigint not null default 0,          -- ms de la última edición (lo pone la app)
  updated_at  timestamptz not null default now()
);

create table public.miembros (
  hogar_id  uuid not null references public.hogares(id) on delete cascade,
  user_id   uuid not null references auth.users(id) on delete cascade,
  rol       text not null default 'miembro' check (rol in ('dueño','miembro')),
  unido_en  timestamptz not null default now(),
  primary key (hogar_id, user_id)
);
create index miembros_user_idx on public.miembros(user_id);

create table public.invitaciones (
  codigo      text primary key,
  hogar_id    uuid not null references public.hogares(id) on delete cascade,
  creado_por  uuid not null default auth.uid() references auth.users(id) on delete cascade,
  expira      timestamptz not null default now() + interval '7 days',
  usada_por   uuid references auth.users(id)
);

-- ¿El usuario actual pertenece a este hogar? (security definer evita recursión de RLS)
create or replace function public.es_miembro(p_hogar uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.miembros where hogar_id = p_hogar and user_id = auth.uid());
$$;

-- Quien crea un hogar queda como dueño
create or replace function public.alta_dueno()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.miembros(hogar_id, user_id, rol) values (new.id, new.creado_por, 'dueño');
  return new;
end $$;
create trigger hogares_alta_dueno after insert on public.hogares
  for each row execute function public.alta_dueno();

create or replace function public.toca_updated_at()
returns trigger language plpgsql as $$ begin new.updated_at = now(); return new; end $$;
create trigger hogares_updated_at before update on public.hogares
  for each row execute function public.toca_updated_at();

-- Unirse con un código de invitación (un solo uso, 7 días)
create or replace function public.unirse_hogar(p_codigo text)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_hogar uuid;
begin
  if auth.uid() is null then raise exception 'sin sesión'; end if;
  update public.invitaciones set usada_por = auth.uid()
   where codigo = p_codigo and usada_por is null and expira > now()
   returning hogar_id into v_hogar;
  if v_hogar is null then raise exception 'invitación inválida o vencida'; end if;
  insert into public.miembros(hogar_id, user_id) values (v_hogar, auth.uid())
    on conflict do nothing;
  return v_hogar;
end $$;
revoke all on function public.unirse_hogar(text) from public, anon;
grant execute on function public.unirse_hogar(text) to authenticated;

-- Seguridad por filas
alter table public.hogares      enable row level security;
alter table public.miembros     enable row level security;
alter table public.invitaciones enable row level security;

create policy hogares_leer     on public.hogares for select to authenticated using (public.es_miembro(id) or creado_por = auth.uid());
create policy hogares_crear    on public.hogares for insert to authenticated with check (creado_por = auth.uid());
create policy hogares_editar   on public.hogares for update to authenticated using (public.es_miembro(id)) with check (public.es_miembro(id));
create policy hogares_borrar   on public.hogares for delete to authenticated using (creado_por = auth.uid());

create policy miembros_leer    on public.miembros for select to authenticated using (public.es_miembro(hogar_id));
create policy miembros_salir   on public.miembros for delete to authenticated using (user_id = auth.uid());

create policy invit_crear      on public.invitaciones for insert to authenticated with check (public.es_miembro(hogar_id) and creado_por = auth.uid());
create policy invit_leer       on public.invitaciones for select to authenticated using (public.es_miembro(hogar_id));

-- Tiempo real: avisar a los demás dispositivos cuando cambia el hogar
alter publication supabase_realtime add table public.hogares;
