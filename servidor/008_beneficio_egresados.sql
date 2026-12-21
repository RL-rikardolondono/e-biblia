-- e-Biblia 008 (20 dic 2026): beneficio de egresados POLIANDES.
-- AcademIA (portal del egresado) entrega un código EBI12-<id>-<firma>; la firma es HMAC-SHA256 con una llave que
-- solo conocen AcademIA y esta base (tabla eb.beneficio_llave, sin permisos para nadie). La llave NO va en este archivo.
-- Da 1 año del Plan Estudio gratis al instante y la renovación con 60 % de descuento (plan e-biblia:est-eg = $3.960).
create extension if not exists pgcrypto;
alter table eb.usuarios add column if not exists egresado text;
create table if not exists eb.beneficio_llave(prefijo text primary key, llave text not null, meses int not null);
create table if not exists eb.beneficio_canje(codigo text primary key, user_id text not null, meses int, creado timestamptz not null default now());

create or replace function public.canjear_beneficio(p_codigo text) returns jsonb language plpgsql volatile security definer set search_path = pg_catalog, public, pg_temp as $$
declare u eb.usuarios := priv.yo(); v text := upper(regexp_replace(coalesce(p_codigo, ''), '\s', '', 'g')); m text[]; k eb.beneficio_llave; c eb.beneficio_canje; h date; nint int;
begin
  perform priv.chequear();
  if u.user_id is null then raise exception 'Complete su registro.'; end if;
  insert into eb.intentos_codigo(user_id, fecha, n) values (u.user_id, priv.hoy(), 1) on conflict (user_id, fecha) do update set n = eb.intentos_codigo.n + 1 returning n into nint;
  if nint > 20 then raise exception 'Demasiados intentos hoy. Intente mañana.'; end if;
  m := regexp_match(v, '^([A-Z]+[0-9]+)-([A-Z0-9]{6,16})-([0-9A-F]{12})$');
  if m is null then raise exception 'El código no es válido. Cópielo tal como aparece en su portal de egresado.'; end if;
  select * into k from eb.beneficio_llave where prefijo = m[1];
  if k.prefijo is null or upper(left(encode(hmac(m[1] || '-' || m[2], k.llave, 'sha256'), 'hex'), 12)) <> m[3] then
    raise exception 'El código no es válido. Cópielo tal como aparece en su portal de egresado.'; end if;
  select * into c from eb.beneficio_canje where codigo = v;
  if c.codigo is not null then
    if c.user_id = u.user_id then return jsonb_build_object('ok', true, 'ya', true, 'hasta', u.pagado_hasta); end if;
    raise exception 'Este código ya fue usado en otra cuenta.';
  end if;
  insert into eb.beneficio_canje(codigo, user_id, meses) values (v, u.user_id, k.meses);
  update eb.usuarios set pagado_hasta = (greatest(coalesce(pagado_hasta, priv.hoy()), coalesce(prueba_hasta, priv.hoy()), priv.hoy()) + make_interval(months => k.meses))::date, egresado = v
   where user_id = u.user_id returning pagado_hasta into h;
  perform priv.aviso(u.user_id, 'Beneficio de egresado POLIANDES activado: Plan Estudio gratis hasta el ' || to_char(h, 'DD/MM/YYYY') || '. Después renueva con 60 % de descuento.');
  perform priv.log('beneficio', u.email || ' ' || v);
  return jsonb_build_object('ok', true, 'ya', false, 'hasta', h, 'meses', k.meses);
end $$;

create or replace function public.mi_beneficio() returns jsonb language sql stable security definer set search_path = pg_catalog, pg_temp as $$
  select jsonb_build_object('egresado', coalesce((select u.egresado is not null from eb.usuarios u where u.user_id = priv.uid()), false)) $$;

-- Renovación con 60 % de descuento: se cambia SOLO la línea del Plan Estudio personal de la función en vivo (no se pisa lo demás)
do $do$
declare d text := pg_get_functiondef('public.pedido_crear(text,int)'::regprocedure);
        a text := $a$tot := (pr->>'est')::int; pl := 'e-biblia:est'; con := 'Plan Estudio · 3 meses';$a$;
        b text := $b$tot := (pr->>'est')::int; pl := 'e-biblia:est'; con := 'Plan Estudio · 3 meses'; if u.egresado is not null then tot := round(tot * 0.4)::int; pl := 'e-biblia:est-eg'; con := 'Plan Estudio · 3 meses (egresado POLIANDES, 60 % de descuento)'; end if;$b$;
begin
  if position('e-biblia:est-eg' in d) > 0 then raise notice 'pedido_crear ya tenía el descuento'; return; end if;
  if position(a in d) = 0 then raise exception 'No encontré la línea del Plan Estudio en pedido_crear: no se cambió nada.'; end if;
  execute replace(d, a, b);
end $do$;

revoke all on eb.beneficio_llave, eb.beneficio_canje from public, anonymous, authenticated;
revoke execute on function public.canjear_beneficio(text), public.mi_beneficio() from public, anonymous;
grant execute on function public.canjear_beneficio(text), public.mi_beneficio(), public.pedido_crear(text,int) to authenticated;
-- Llave (se pone a mano en la consola de Neon, nunca aquí):
-- insert into eb.beneficio_llave(prefijo, llave, meses) values ('EBI12', '<llave>', 12);
select 'e-Biblia 008 listo' as resultado;
