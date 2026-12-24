-- e-Biblia 009 (24 dic 2026, Revisión ECC)
-- No reescribe funciones de pago: agrega protecciones alrededor.
-- 1) Un aviso con texto vacío ya no tumba un pago aprobado.
create or replace function priv.aviso(p_para text, p_txt text) returns void language sql security definer set search_path = pg_catalog, pg_temp as $$
  insert into eb.avisos(para, txt) values (coalesce(p_para, 'superadmin'), coalesce(nullif(p_txt, ''), 'Aviso del sistema (texto incompleto): revisar pedido.')) $$;

-- 2) Al borrar una cuenta o una iglesia, sus pedidos pendientes quedan anulados.
--    Si Bold aprueba después uno de esos pedidos, el pago queda registrado "para revisar" y avisa al superadmin.
create or replace function priv.anular_pedidos_usuario() returns trigger language plpgsql security definer set search_path = pg_catalog, pg_temp as $$
begin
  update eb.pedidos set estado = 'anulado', nota = 'cuenta borrada' where user_id = old.user_id and estado = 'pendiente';
  return old;
end $$;
create or replace function priv.anular_pedidos_iglesia() returns trigger language plpgsql security definer set search_path = pg_catalog, pg_temp as $$
begin
  update eb.pedidos set estado = 'anulado', nota = 'iglesia borrada' where iglesia_id = old.id and estado = 'pendiente';
  return old;
end $$;
drop trigger if exists usuarios_anular_pedidos on eb.usuarios;
create trigger usuarios_anular_pedidos before delete on eb.usuarios for each row execute function priv.anular_pedidos_usuario();
drop trigger if exists iglesias_anular_pedidos on eb.iglesias;
create trigger iglesias_anular_pedidos before delete on eb.iglesias for each row execute function priv.anular_pedidos_iglesia();

-- 3) Cupos de iglesia: dos personas entrando al mismo tiempo ya no pueden pasar del número pagado.
create or replace function priv.revisar_cupo() returns trigger language plpgsql security definer set search_path = pg_catalog, pg_temp as $$
declare g eb.iglesias; n int;
begin
  select * into g from eb.iglesias where id = new.iglesia_id for update;
  if g.id is null then return new; end if;
  select count(*) into n from eb.usuarios where iglesia_id = g.id and user_id <> new.user_id;
  if n >= g.cupos then raise exception '% ya usó todos sus cupos. Avise a quien los administra.', g.nombre; end if;
  return new;
end $$;
drop trigger if exists usuarios_revisar_cupo on eb.usuarios;
create trigger usuarios_revisar_cupo before update of iglesia_id on eb.usuarios for each row
  when (new.iglesia_id is not null and new.iglesia_id is distinct from old.iglesia_id) execute function priv.revisar_cupo();

-- 4) Una persona no puede quedar administrando dos iglesias (doble clic al crear).
do $$ begin
  create unique index if not exists iglesias_admin_uq on eb.iglesias(admin_id);
exception when unique_violation then raise notice 'Hay administradores repetidos: revisar a mano antes de crear el índice.';
end $$;

-- 5) Rendimiento: estado del usuario al abrir la app.
create index if not exists pagos_user on eb.pagos(user_id, id desc);

-- 6) Funciones nuevas no quedan ejecutables por cualquiera.
alter default privileges in schema public revoke execute on functions from public;
alter default privileges in schema priv revoke execute on functions from public;
revoke execute on function priv.anular_pedidos_usuario(), priv.anular_pedidos_iglesia(), priv.revisar_cupo() from public;

select 'ok 009' as resultado;
