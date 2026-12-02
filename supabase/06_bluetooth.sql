-- Código que emite el celular del docente (null = sesión sin Bluetooth)
alter table public.session_secrets add column if not exists bluetooth_code text;

-- DOCENTE: activar o desactivar el Bluetooth de la sesión.
-- Al activar devuelve el código nuevo que el celular debe emitir
create or replace function public.set_session_bluetooth(
  p_session_id uuid,
  p_enabled boolean
) returns text
language plpgsql security definer set search_path = public as $$
declare
  v_code text;
begin
  if not public.owns_session(p_session_id) then
    raise exception 'Sesión no válida.';
  end if;

  if p_enabled then
    v_code := left(replace(gen_random_uuid()::text, '-', ''), 8);
  end if;

  update session_secrets set bluetooth_code = v_code
  where session_id = p_session_id;

  return v_code;
end;
$$;

drop function if exists public.mark_attendance_by_qr(uuid, text, double precision, double precision);

create or replace function public.mark_attendance_by_qr(
  p_session_id uuid,
  p_token text,
  p_latitude double precision,
  p_longitude double precision,
  p_bluetooth_code text default null
) returns text
language plpgsql security definer set search_path = public as $$
declare
  v_student_id uuid := auth.uid();
  v_session    sessions%rowtype;
  v_secret     session_secrets%rowtype;
  v_token_ok   boolean;
  v_distance   double precision;
  v_status     text;
begin
  if v_student_id is null then
    raise exception 'Debes iniciar sesión.';
  end if;

  select * into v_session from sessions where id = p_session_id;
  if not found or v_session.ended_at is not null
     or v_session.started_at < now() - interval '4 hours' then
    raise exception 'Esta sesión ya finalizó.';
  end if;

  if not public.is_enrolled(v_session.course_id) then
    raise exception 'No estás matriculado en esta materia.';
  end if;

  select * into v_secret from session_secrets where session_id = p_session_id;
  if not found then
    raise exception 'Esta sesión ya finalizó.';
  end if;

  v_token_ok := coalesce(
    (p_token = v_secret.current_token and now() - v_secret.rotated_at < interval '45 seconds')
    or
    (p_token = v_secret.previous_token and now() - v_secret.rotated_at < interval '20 seconds'),
    false
  );
  if not v_token_ok then
    raise exception 'El código QR venció. Escanea el que muestra el docente ahora.';
  end if;

  -- NUEVO: si el docente está emitiendo Bluetooth, el estudiante debe haber captado su señal
  if v_secret.bluetooth_code is not null
     and coalesce(p_bluetooth_code, '') <> v_secret.bluetooth_code then
    raise exception 'No detectamos el Bluetooth del docente. Acércate, revisa que tu Bluetooth esté encendido y vuelve a escanear.';
  end if;

  if p_latitude is null or p_longitude is null then
    raise exception 'Necesitamos tu ubicación para registrar la asistencia.';
  end if;

  v_distance := 6371000 * 2 * asin(least(1.0, sqrt(
    power(sin(radians(p_latitude - v_secret.latitude) / 2), 2) +
    cos(radians(v_secret.latitude)) * cos(radians(p_latitude)) *
    power(sin(radians(p_longitude - v_secret.longitude) / 2), 2)
  )));

  if v_distance > v_session.radius_m then
    raise exception 'Estás a % m del salón (máximo % m). Acércate e intenta de nuevo.',
      round(v_distance), v_session.radius_m;
  end if;

  if exists (select 1 from attendances
             where session_id = p_session_id and student_id = v_student_id) then
    raise exception 'Ya registraste tu asistencia en esta sesión.';
  end if;

  if v_session.late_after_minutes > 0
     and now() - v_session.started_at > make_interval(mins => v_session.late_after_minutes) then
    v_status := 'late';
  else
    v_status := 'present';
  end if;

  insert into attendances (session_id, student_id, status, distance_m)
  values (p_session_id, v_student_id, v_status, v_distance);

  return v_status;
end;
$$;

revoke all on function public.set_session_bluetooth(uuid, boolean) from public, anon;
revoke all on function public.mark_attendance_by_qr(uuid, text, double precision, double precision, text) from public, anon;
grant execute on function public.set_session_bluetooth(uuid, boolean) to authenticated;
grant execute on function public.mark_attendance_by_qr(uuid, text, double precision, double precision, text) to authenticated;