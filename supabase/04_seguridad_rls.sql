-- =========================================================
-- 1. Docentes autorizados (se llena desde el panel, la app no la lee)
-- =========================================================
create table if not exists public.allowed_teachers (
  email text primary key
);
alter table public.allowed_teachers enable row level security;

-- Poner aquí los correos de docentes que pueden registrarse
-- insert into public.allowed_teachers (email) values ('nombre.docente@udla.edu.co');

create or replace function public.check_registration(p_code text, p_email text, p_role text)
returns text language plpgsql stable security definer set search_path = public as $$
declare
  v_code            text := trim(p_code);
  v_email           text := lower(trim(p_email));
  v_known_emails    int;
  v_matching_emails int;
begin
  if v_email not like '%@udla.edu.co' then
    return 'Usa tu correo @udla.edu.co.';
  end if;

  if p_role not in ('student', 'teacher') then
    return 'Rol no válido.';
  end if;

  if exists (select 1 from users where code = v_code) then
    return 'Ya existe una cuenta con ese código.';
  end if;

  if exists (select 1 from users where lower(email) = v_email) then
    return 'Ya existe una cuenta con ese correo.';
  end if;

  if p_role = 'teacher' then
    if not exists (select 1 from allowed_teachers where lower(email) = v_email) then
      return 'Este correo no está autorizado como docente. Pide acceso a la universidad.';
    end if;
    return null;
  end if;

  select count(*) into v_known_emails from enrollments
  where student_code = v_code and student_email <> '';

  if v_known_emails = 0 then
    return null;
  end if;

  select count(*) into v_matching_emails from enrollments
  where student_code = v_code and lower(student_email) = v_email;

  if v_matching_emails = 0 then
    return 'Ese correo no corresponde al código ' || v_code ||
           '. Usa el correo institucional que tiene registrado la universidad.';
  end if;

  return null;
end;
$$;

-- =========================================================
-- 2. USERS: se borran las políticas hechas en el panel y se crean de nuevo
-- =========================================================
do $$
declare
  v_policy record;
begin
  for v_policy in
    select policyname from pg_policies
    where schemaname = 'public' and tablename = 'users'
  loop
    execute format('drop policy %I on public.users', v_policy.policyname);
  end loop;
end $$;

alter table public.users enable row level security;

-- ¿Este código está matriculado en alguna materia mía?
create or replace function public.is_my_student(p_code text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from enrollments e join courses c on c.id = e.course_id
    where e.student_code = p_code and c.teacher_id = auth.uid()
  );
$$;

-- ¿Este docente me dicta alguna materia?
create or replace function public.teaches_me(p_teacher_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from courses c join enrollments e on e.course_id = c.id
    where c.teacher_id = p_teacher_id and e.student_code = public.my_code()
  );
$$;

create policy "cada uno ve su perfil" on public.users
  for select using (id = auth.uid());

create policy "docente ve a sus estudiantes" on public.users
  for select using (role = 'student' and public.is_my_student(code));

create policy "estudiante ve a sus docentes" on public.users
  for select using (role = 'teacher' and public.teaches_me(id));

create policy "cada uno crea su perfil" on public.users
  for insert with check (id = auth.uid());

-- Sin política de UPDATE ni DELETE: nadie cambia su rol, código o correo desde la app

-- =========================================================
-- 3. SESSIONS y ATTENDANCES: el docente solo lee; escribir es solo por funciones
-- =========================================================
drop policy if exists "docente gestiona sus sesiones" on public.sessions;
create policy "docente ve sus sesiones" on public.sessions
  for select using (public.owns_course(course_id));

drop policy if exists "docente gestiona asistencias" on public.attendances;
create policy "docente ve asistencias" on public.attendances
  for select using (public.owns_session(session_id));

-- =========================================================
-- Para revisar cómo quedó todo
-- =========================================================
select tablename, policyname, cmd from pg_policies
where schemaname = 'public'
order by tablename;