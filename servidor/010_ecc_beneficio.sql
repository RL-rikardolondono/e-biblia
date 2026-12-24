-- e-Biblia 010 (24 dic 2026, Revisión ECC): canje de beneficio de egresados
-- - Los intentos fallidos ahora sí cuentan para el límite diario (antes el error deshacía el conteo).
-- - Sin el esquema public en la ruta de búsqueda (hmac va con su esquema).
-- - Una cuenta no puede sumar varios códigos de egresado.
CREATE OR REPLACE FUNCTION public.canjear_beneficio(p_codigo text) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'pg_catalog', 'pg_temp' AS $function$
declare u eb.usuarios := priv.yo(); v text := upper(regexp_replace(coalesce(p_codigo, ''), '\s', '', 'g')); m text[]; k eb.beneficio_llave; c eb.beneficio_canje; h date; nint int;
  malo constant text := 'El código no es válido. Cópielo tal como aparece en su portal de egresado.';
begin
  perform priv.chequear();
  if u.user_id is null then raise exception 'Complete su registro.'; end if;
  insert into eb.intentos_codigo(user_id, fecha, n) values (u.user_id, priv.hoy(), 1)
    on conflict (user_id, fecha) do update set n = eb.intentos_codigo.n + 1 returning n into nint;
  if nint > 20 then return jsonb_build_object('error', 'Demasiados intentos hoy. Intente mañana.'); end if;
  m := regexp_match(v, '^([A-Z]+[0-9]+)-([A-Z0-9]{6,16})-([0-9A-F]{12})$');
  if m is null then return jsonb_build_object('error', malo); end if;
  select * into k from eb.beneficio_llave where prefijo = m[1];
  if k.prefijo is null or upper(left(encode(public.hmac(m[1] || '-' || m[2], k.llave, 'sha256'), 'hex'), 12)) <> m[3] then return jsonb_build_object('error', malo); end if;
  select * into c from eb.beneficio_canje where codigo = v;
  if c.codigo is not null then
    if c.user_id = u.user_id then return jsonb_build_object('ok', true, 'ya', true, 'hasta', u.pagado_hasta); end if;
    return jsonb_build_object('error', 'Este código ya fue usado en otra cuenta.');
  end if;
  if u.egresado is not null and u.egresado <> v then return jsonb_build_object('error', 'Su cuenta ya tiene activado un beneficio de egresado.'); end if;
  insert into eb.beneficio_canje(codigo, user_id, meses) values (v, u.user_id, k.meses);
  update eb.usuarios set pagado_hasta = (greatest(coalesce(pagado_hasta, priv.hoy()), coalesce(prueba_hasta, priv.hoy()), priv.hoy()) + make_interval(months => k.meses))::date, egresado = v
    where user_id = u.user_id returning pagado_hasta into h;
  perform priv.aviso(u.user_id, 'Beneficio de egresado POLIANDES activado: Plan Estudio gratis hasta el ' || to_char(h, 'DD/MM/YYYY') || '. Después renueva con 60 % de descuento.');
  perform priv.log('beneficio', u.email || ' ' || v);
  return jsonb_build_object('ok', true, 'ya', false, 'hasta', h, 'meses', k.meses);
end $function$;
select 'ok 010' as resultado;
