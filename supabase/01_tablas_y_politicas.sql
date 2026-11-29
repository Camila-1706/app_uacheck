-- =========================================================
-- FUNCIONES AUXILIARES
-- "security definer" = se ejecutan saltándose el RLS. Las necesitamos para
-- que las políticas de una tabla puedan consultar otra sin entrar en un
-- ciclo infinito ("infinite recursion detected in policy").
-- =========================================================
create or replace function public.is_teacher()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from users where id = auth.uid() and role = 'teacher');
$$;

create or replace function public.my_code()
returns text language sql stable security definer set search_path = public as $$
  select code from users where id = auth.uid();
$$;

-- =========================================================
-- TABLAS
-- =========================================================

-- Materias del docente
create table if not exists public.courses (
  id          uuid primary key default gen_random_uuid(),
  teacher_id  uuid not null references public.users(id) on delete cascade,
  name        text not null,
  code        text not null default '',
  group_name  text not null,
  classroom   text not null default '',
  days        smallint[] not null default '{}',   -- 1 = lunes ... 7 = domingo
  start_time  time not null,
  end_time    time not null,
  created_at  timestamptz not null default now()
);

-- Qué estudiantes (por código) pertenecen a cada materia.
-- Guardamos el CÓDIGO y no el id, así el docente puede cargar el CSV
-- aunque el estudiante todavía no se haya registrado en la app.
create table if not exists public.enrollments (
  id            uuid primary key default gen_random_uuid(),
  course_id     uuid not null references public.courses(id) on delete cascade,
  student_code  text not null,
  created_at    timestamptz not null default now(),
  unique (course_id, student_code)
);

-- Cada vez que el docente "inicia toma de asistencia" se crea una sesión
create table if not exists public.sessions (
  id             uuid primary key default gen_random_uuid(),
  course_id      uuid not null references public.courses(id) on delete cascade,
  started_at     timestamptz not null default now(),
  ended_at       timestamptz,                  -- null = sesión todavía abierta
  latitude       double precision,             -- dónde está el docente al iniciar:
  longitude      double precision,             -- sirve para validar el GPS del estudiante
  qr_token       text,                         -- el código que va dentro del QR
  qr_expires_at  timestamptz                   -- hasta cuándo es válido ese QR
);

-- Un registro por estudiante por sesión
create table if not exists public.attendances (
  id          uuid primary key default gen_random_uuid(),
  session_id  uuid not null references public.sessions(id) on delete cascade,
  student_id  uuid not null references public.users(id) on delete cascade,
  status      text not null check (status in ('present', 'late', 'absent')),
  marked_at   timestamptz not null default now(),
  distance_m  real,                            -- a cuántos metros estaba del docente
  unique (session_id, student_id)              -- no puede marcar dos veces
);

-- =========================================================
-- MÁS FUNCIONES
-- =========================================================
create or replace function public.owns_course(p_course uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from courses where id = p_course and teacher_id = auth.uid());
$$;

create or replace function public.is_enrolled(p_course uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from enrollments
    where course_id = p_course and student_code = public.my_code()
  );
$$;

create or replace function public.owns_session(p_session uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from sessions s join courses c on c.id = s.course_id
    where s.id = p_session and c.teacher_id = auth.uid()
  );
$$;

-- =========================================================
-- POLÍTICAS (RLS): quién puede ver/modificar qué
-- =========================================================
alter table public.courses     enable row level security;
alter table public.enrollments enable row level security;
alter table public.sessions    enable row level security;
alter table public.attendances enable row level security;

-- COURSES
drop policy if exists "docente gestiona sus materias" on public.courses;
create policy "docente gestiona sus materias" on public.courses
  for all
  using (teacher_id = auth.uid())
  with check (teacher_id = auth.uid() and public.is_teacher());

drop policy if exists "estudiante ve sus materias" on public.courses;
create policy "estudiante ve sus materias" on public.courses
  for select using (public.is_enrolled(id));

-- ENROLLMENTS
drop policy if exists "docente gestiona matriculas" on public.enrollments;
create policy "docente gestiona matriculas" on public.enrollments
  for all
  using (public.owns_course(course_id))
  with check (public.owns_course(course_id));

drop policy if exists "estudiante ve sus matriculas" on public.enrollments;
create policy "estudiante ve sus matriculas" on public.enrollments
  for select using (student_code = public.my_code());

-- SESSIONS
drop policy if exists "docente gestiona sus sesiones" on public.sessions;
create policy "docente gestiona sus sesiones" on public.sessions
  for all
  using (public.owns_course(course_id))
  with check (public.owns_course(course_id));

drop policy if exists "estudiante ve sesiones de sus materias" on public.sessions;
create policy "estudiante ve sesiones de sus materias" on public.sessions
  for select using (public.is_enrolled(course_id));

-- ATTENDANCES
-- El estudiante NO inserta directo: eso lo hará una función segura en el paso 5
drop policy if exists "docente gestiona asistencias" on public.attendances;
create policy "docente gestiona asistencias" on public.attendances
  for all
  using (public.owns_session(session_id))
  with check (public.owns_session(session_id));

drop policy if exists "estudiante ve su asistencia" on public.attendances;
create policy "estudiante ve su asistencia" on public.attendances
  for select using (student_id = auth.uid());

-- USERS: el docente necesita leer los datos de sus estudiantes (nombre, programa)
drop policy if exists "docente lee estudiantes" on public.users;
create policy "docente lee estudiantes" on public.users
  for select using (public.is_teacher() and role = 'student');