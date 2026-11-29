-- =========================================================
-- SESIONES: quitar lo sensible y agregar la configuración
-- =========================================================
alter table public.sessions drop column if exists qr_token;
alter table public.sessions drop column if exists qr_expires_at;
alter table public.sessions drop column if exists latitude;
alter table public.sessions drop column if exists longitude;

alter table public.sessions add column if not exists late_after_minutes int not null default 10; -- 0 = sin estado "tarde"
alter table public.sessions add column if not exists radius_m int not null default 30;

-- =========================================================
-- TABLAS PRIVADAS (RLS activo y sin políticas: solo las funciones las tocan)
-- =========================================================
create table if not exists public.session_secrets (
  session_id     uuid primary key references public.sessions(id) on delete cascade,
  latitude       double precision not null,
  longitude      double precision not null,
  current_token  text not null,
  previous_token text,
  rotated_at     timestamptz not null default now()
);

create table if not exists public.student_qr_tokens (
  token       text primary key,
  student_id  uuid not null references public.users(id) on delete cascade,
  created_at  timestamptz not null default now()
);

alter table public.session_secrets enable row level security;
alter table public.student_qr_tokens enable row level security;

-- =========================================================
-- DOCENTE: iniciar sesión
-- Si ya hay una abierta de esa materia (últimas 4 horas), devuelve esa
-- =========================================================
create or replace function public.start_session(
  p_course_id uuid,
  p_latitude double precision,
  p_longitude double precision,
  p_late_after_minutes int default 10
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_session_id uuid;
begin
  if not public.owns_course(p_course_id) then
    raise exception 'No eres el docente de esta materia.';
  end if;

  if p_late_after_minutes < 0 or p_late_after_minutes > 120 then
    raise exception 'La tolerancia de tarde debe estar entre 0 y 120 minutos.';
  end if;

  select id into v_session_id
  from sessions
  where course_id = p_course_id
    and ended_at is null
    and started_at > now() - interval '4 hours'
  order by started_at desc
  limit 1;

  if v_session_id is not null then
    return v_session_id;
  end if;

  -- cierra sesiones viejas que quedaron abiertas
  update sessions
  set ended_at = started_at + interval '4 hours'
  where course_id = p_course_id and ended_at is null;

  insert into sessions (course_id, late_after_minutes)
  values (p_course_id, p_late_after_minutes)
  returning id into v_session_id;

  insert into session_secrets (session_id, latitude, longitude, current_token)
  values (v_session_id, p_latitude, p_longitude, gen_random_uuid()::text);

  return v_session_id;
end;
$$;

-- =========================================================
-- DOCENTE: cambiar el código del QR (la app lo llama cada 20 s)
-- =========================================================
create or replace function public.rotate_session_token(p_session_id uuid)
returns text
language plpgsql security definer set search_path = public as $$
declare
  v_token text;
begin
  if not public.owns_session(p_session_id) then
    raise exception 'Sesión no válida.';
  end if;

  if exists (select 1 from sessions where id = p_session_id and ended_at is not null) then
    raise exception 'La sesión ya finalizó.';
  end if;

  update session_secrets
  set previous_token = current_token,
      current_token  = gen_random_uuid()::text,
      rotated_at     = now()
  where session_id = p_session_id
  returning current_token into v_token;

  return v_token;
end;
$$;

-- =========================================================
-- DOCENTE: finalizar sesión
-- =========================================================
create or replace function public.end_session(p_session_id uuid)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.owns_session(p_session_id) then
    raise exception 'Sesión no válida.';
  end if;

  update sessions set ended_at = now()
  where id = p_session_id and ended_at is null;

  delete from session_secrets where session_id = p_session_id;
end;
$$;

-- =========================================================
-- ESTUDIANTE: marcar asistencia escaneando el QR del docente
-- =========================================================
create or replace function public.mark_attendance_by_qr(
  p_session_id uuid,
  p_token text,
  p_latitude double precision,
  p_longitude double precision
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

  -- El código actual vale 45 s; el anterior, 20 s más (por lo que tarda el escaneo).
  -- coalesce: si previous_token es null la comparación da null, y un null
  -- NO bloquearía el "if not"; así se convierte en false.
  v_token_ok := coalesce(
    (p_token = v_secret.current_token and now() - v_secret.rotated_at < interval '45 seconds')
    or
    (p_token = v_secret.previous_token and now() - v_secret.rotated_at < interval '20 seconds'),
    false
  );
  if not v_token_ok then
    raise exception 'El código QR venció. Escanea el que muestra el docente ahora.';
  end if;

  -- Sin ubicación no se puede validar la distancia
  if p_latitude is null or p_longitude is null then
    raise exception 'Necesitamos tu ubicación para registrar la asistencia.';
  end if;

  -- Distancia en metros entre el estudiante y el docente (fórmula de haversine)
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

  -- Tarde = pasó la tolerancia desde que el docente inició la sesión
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

-- =========================================================
-- ESTUDIANTE: crear el código de SU QR
-- =========================================================
create or replace function public.create_student_qr_token()
returns text
language plpgsql security definer set search_path = public as $$
declare
  v_token text := gen_random_uuid()::text;
begin
  if auth.uid() is null then
    raise exception 'Debes iniciar sesión.';
  end if;

  delete from student_qr_tokens where student_id = auth.uid();
  insert into student_qr_tokens (token, student_id) values (v_token, auth.uid());

  return v_token;
end;
$$;

-- =========================================================
-- DOCENTE: marcar asistencia escaneando el QR de un estudiante
-- =========================================================
create or replace function public.mark_attendance_by_teacher_scan(
  p_session_id uuid,
  p_token text
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_session    sessions%rowtype;
  v_student_id uuid;
  v_student    users%rowtype;
  v_status     text;
begin
  if not public.owns_session(p_session_id) then
    raise exception 'Sesión no válida.';
  end if;

  select * into v_session from sessions where id = p_session_id;
  if v_session.ended_at is not null
     or v_session.started_at < now() - interval '4 hours' then
    raise exception 'Esta sesión ya finalizó.';
  end if;

  select student_id into v_student_id
  from student_qr_tokens
  where token = p_token and created_at > now() - interval '45 seconds';

  if v_student_id is null then
    raise exception 'El código del estudiante venció. Pídele que lo actualice.';
  end if;

  select * into v_student from users where id = v_student_id;

  if not exists (select 1 from enrollments
                 where course_id = v_session.course_id and student_code = v_student.code) then
    raise exception '% no está matriculado en esta materia.', v_student.full_name;
  end if;

  if exists (select 1 from attendances
             where session_id = p_session_id and student_id = v_student_id) then
    raise exception '% ya registró su asistencia.', v_student.full_name;
  end if;

  if v_session.late_after_minutes > 0
     and now() - v_session.started_at > make_interval(mins => v_session.late_after_minutes) then
    v_status := 'late';
  else
    v_status := 'present';
  end if;

  insert into attendances (session_id, student_id, status)
  values (p_session_id, v_student_id, v_status);

  delete from student_qr_tokens where token = p_token; -- de un solo uso

  return jsonb_build_object('full_name', v_student.full_name, 'status', v_status);
end;
$$;

-- =========================================================
-- DOCENTE: marcar o corregir a mano
-- =========================================================
create or replace function public.set_attendance_manually(
  p_session_id uuid,
  p_student_code text,
  p_status text
) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_session    sessions%rowtype;
  v_student_id uuid;
begin
  if not public.owns_session(p_session_id) then
    raise exception 'Sesión no válida.';
  end if;

  if p_status not in ('present', 'late', 'absent') then
    raise exception 'Estado no válido.';
  end if;

  select * into v_session from sessions where id = p_session_id;

  select id into v_student_id from users where code = p_student_code and role = 'student';
  if v_student_id is null then
    raise exception 'Ese estudiante aún no tiene cuenta en la app.';
  end if;

  if not exists (select 1 from enrollments
                 where course_id = v_session.course_id and student_code = p_student_code) then
    raise exception 'Ese estudiante no está matriculado en esta materia.';
  end if;

  insert into attendances (session_id, student_id, status, marked_at)
  values (p_session_id, v_student_id, p_status, now())
  on conflict (session_id, student_id)
  do update set status = excluded.status, marked_at = now(), distance_m = null;
end;
$$;

-- =========================================================
-- PERMISOS: solo usuarios con sesión iniciada pueden llamarlas
-- =========================================================
revoke all on function public.start_session(uuid, double precision, double precision, int) from public, anon;
revoke all on function public.rotate_session_token(uuid) from public, anon;
revoke all on function public.end_session(uuid) from public, anon;
revoke all on function public.mark_attendance_by_qr(uuid, text, double precision, double precision) from public, anon;
revoke all on function public.create_student_qr_token() from public, anon;
revoke all on function public.mark_attendance_by_teacher_scan(uuid, text) from public, anon;
revoke all on function public.set_attendance_manually(uuid, text, text) from public, anon;

grant execute on function public.start_session(uuid, double precision, double precision, int) to authenticated;
grant execute on function public.rotate_session_token(uuid) to authenticated;
grant execute on function public.end_session(uuid) to authenticated;
grant execute on function public.mark_attendance_by_qr(uuid, text, double precision, double precision) to authenticated;
grant execute on function public.create_student_qr_token() to authenticated;
grant execute on function public.mark_attendance_by_teacher_scan(uuid, text) to authenticated;
grant execute on function public.set_attendance_manually(uuid, text, text) to authenticated;


-------------------------------
--Para mostrar o verificar si se crearon las 7 funciones
---------------------------
select proname from pg_proc
where proname in ('start_session','rotate_session_token','end_session','mark_attendance_by_qr',
                  'create_student_qr_token','mark_attendance_by_teacher_scan','set_attendance_manually');