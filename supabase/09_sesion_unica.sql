-- =========================================================
-- 09. El docente solo inicia asistencia en el horario de la clase
--     y una sola vez por día en cada materia.
-- Reemplaza start_session del 02 (misma firma, la app no cambia).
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
  v_now        timestamp := now() at time zone 'America/Bogota'; -- hora de Colombia
  v_today      int := extract(isodow from v_now)::int;           -- lunes = 1 ... domingo = 7
  v_now_min    int := extract(hour from v_now)::int * 60 + extract(minute from v_now)::int;
  v_course     courses%rowtype;
  v_position   int;
  v_start      text;
  v_end        text;
  v_start_min  int;
  v_end_min    int;
begin
  if not public.owns_course(p_course_id) then
    raise exception 'No eres el docente de esta materia.';
  end if;

  if p_late_after_minutes < 0 or p_late_after_minutes > 120 then
    raise exception 'La tolerancia de tarde debe estar entre 0 y 120 minutos.';
  end if;

  -- Si ya hay una sesión abierta, se vuelve a ella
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

  -- ¿Hoy hay clase de esta materia?
  select * into v_course from courses where id = p_course_id;
  v_position := array_position(v_course.days, v_today);
  if v_position is null then
    raise exception 'Hoy no hay clase de esta materia.';
  end if;

  -- Se puede iniciar desde 15 minutos antes hasta la hora de fin
  v_start := v_course.start_times[v_position];
  v_end   := v_course.end_times[v_position];
  v_start_min := split_part(v_start, ':', 1)::int * 60 + split_part(v_start, ':', 2)::int;
  v_end_min   := split_part(v_end, ':', 1)::int * 60 + split_part(v_end, ':', 2)::int;

  if v_now_min < v_start_min - 15 or v_now_min > v_end_min then
    raise exception 'Solo puedes iniciar la asistencia en el horario de la clase (% a %).',
      left(v_start, 5), left(v_end, 5);
  end if;

  -- Una sola toma de asistencia por día en cada materia
  if exists (
    select 1 from sessions
    where course_id = p_course_id
      and (started_at at time zone 'America/Bogota')::date = v_now::date
  ) then
    raise exception 'Ya tomaste la asistencia de esta materia hoy.';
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