-- 1. Borrar los datos de prueba anteriores
delete from public.courses
where teacher_id in (select id from auth.users where email like '%.prueba@udla.edu.co');
delete from public.users where email like '%.prueba@udla.edu.co';
delete from auth.users where email like '%.prueba@udla.edu.co';
delete from public.allowed_teachers where email like '%.prueba@udla.edu.co';

-- 2. Función temporal para crear una cuenta ya confirmada (sin correo de código)
create or replace function public.crear_usuario_prueba(
  p_email text, p_full_name text, p_code text, p_role text, p_program text
) returns uuid
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_user_id uuid := gen_random_uuid();
begin
  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change
  ) values (
    '00000000-0000-0000-0000-000000000000', v_user_id, 'authenticated', 'authenticated',
    p_email, crypt('Prueba2026', gen_salt('bf')), now(),
    '{"provider":"email","providers":["email"]}',
    jsonb_build_object('full_name', p_full_name, 'code', p_code, 'role', p_role),
    now(), now(), '', '', '', ''
  );

  insert into auth.identities (
    id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
  ) values (
    gen_random_uuid(), v_user_id, v_user_id::text,
    jsonb_build_object('sub', v_user_id::text, 'email', p_email, 'email_verified', true),
    'email', now(), now(), now()
  );

  insert into public.users (id, full_name, code, email, role, program, campus)
  values (v_user_id, p_full_name, p_code, p_email, p_role, p_program, 'Florencia');

  return v_user_id;
end;
$$;

-- 3. Docentes, estudiantes, materias, matrículas y dos clases pasadas
do $$
declare
  v_teacher1 uuid;
  v_teacher2 uuid;
  v_student1 uuid;
  v_student2 uuid;
  v_student3 uuid;
  v_student4 uuid;
  v_software uuid;
  v_databases uuid;
  v_calculus uuid;
  v_session1 uuid;
  v_session2 uuid;
begin
  -- Los docentes deben estar autorizados antes de crearlos
  insert into public.allowed_teachers (email) values
    ('docente1.prueba@udla.edu.co'),
    ('docente2.prueba@udla.edu.co');

  v_teacher1 := public.crear_usuario_prueba('docente1.prueba@udla.edu.co', 'Carlos Pérez', '900001', 'teacher', 'Facultad de Ingeniería');
  v_teacher2 := public.crear_usuario_prueba('docente2.prueba@udla.edu.co', 'Marta Gómez', '900002', 'teacher', 'Facultad de Ciencias Básicas');

  v_student1 := public.crear_usuario_prueba('ana.prueba@udla.edu.co',   'Ana Rojas',     '1117000001', 'student', 'Ingeniería de Sistemas');
  v_student2 := public.crear_usuario_prueba('luis.prueba@udla.edu.co',  'Luis Cárdenas', '1117000002', 'student', 'Ingeniería de Sistemas');
  v_student3 := public.crear_usuario_prueba('sofia.prueba@udla.edu.co', 'Sofía Muñoz',   '1117000003', 'student', 'Ingeniería de Sistemas');
  v_student4 := public.crear_usuario_prueba('juan.prueba@udla.edu.co',  'Juan Vargas',   '1117000004', 'student', 'Ingeniería de Sistemas');

  -- Miércoles 14:00-16:00 y viernes 09:00-12:00 (horarios distintos por día)
  insert into public.courses (teacher_id, name, code, group_name, classroom, days, start_times, end_times)
  values (v_teacher1, 'Ingeniería de Software II', 'ISW-601', 'GR1', 'B-204',
          '{3,5}', '{14:00,09:00}', '{16:00,12:00}')
  returning id into v_software;

  insert into public.courses (teacher_id, name, code, group_name, classroom, days, start_times, end_times)
  values (v_teacher1, 'Bases de Datos', 'BD-401', 'GR2', 'A-101',
          '{1,3}', '{08:00,08:00}', '{10:00,10:00}')
  returning id into v_databases;

  insert into public.courses (teacher_id, name, code, group_name, classroom, days, start_times, end_times)
  values (v_teacher2, 'Cálculo Diferencial', 'MAT-101', 'GR1', 'C-302',
          '{2,4}', '{10:00,10:00}', '{12:00,12:00}')
  returning id into v_calculus;

  -- Matrículas (como si el docente hubiera subido el CSV)
  insert into public.enrollments (course_id, student_code, student_name, student_email) values
    (v_software,  '1117000001', 'Ana Rojas',     'ana.prueba@udla.edu.co'),
    (v_software,  '1117000002', 'Luis Cárdenas', 'luis.prueba@udla.edu.co'),
    (v_software,  '1117000003', 'Sofía Muñoz',   'sofia.prueba@udla.edu.co'),
    (v_software,  '1117000004', 'Juan Vargas',   'juan.prueba@udla.edu.co'),
    (v_databases, '1117000001', 'Ana Rojas',     'ana.prueba@udla.edu.co'),
    (v_databases, '1117000003', 'Sofía Muñoz',   'sofia.prueba@udla.edu.co'),
    (v_calculus,  '1117000002', 'Luis Cárdenas', 'luis.prueba@udla.edu.co'),
    (v_calculus,  '1117000004', 'Juan Vargas',   'juan.prueba@udla.edu.co'),
    -- Matriculado pero sin cuenta en la app (como pasa en la realidad)
    (v_software,  '1117000005', 'Pedro Silva',   'pedro.prueba@udla.edu.co');

  -- Dos clases ya finalizadas de Software, para ver historial y estadísticas
  insert into public.sessions (course_id, started_at, ended_at, late_after_minutes)
  values (v_software, now() - interval '7 days', now() - interval '7 days' + interval '2 hours', 10)
  returning id into v_session1;

  insert into public.sessions (course_id, started_at, ended_at, late_after_minutes)
  values (v_software, now() - interval '5 days', now() - interval '5 days' + interval '3 hours', 10)
  returning id into v_session2;

  -- Quien no tiene fila quedó ausente
  insert into public.attendances (session_id, student_id, status, marked_at) values
    (v_session1, v_student1, 'present', now() - interval '7 days' + interval '3 minutes'),
    (v_session1, v_student2, 'late',    now() - interval '7 days' + interval '20 minutes'),
    (v_session1, v_student3, 'present', now() - interval '7 days' + interval '5 minutes'),
    (v_session2, v_student1, 'present', now() - interval '5 days' + interval '2 minutes'),
    (v_session2, v_student4, 'present', now() - interval '5 days' + interval '4 minutes');
end $$;

-- 4. La función temporal ya no se necesita
drop function public.crear_usuario_prueba(text, text, text, text, text);

-- Para revisar
select full_name, email, role, code from public.users
where email like '%.prueba@udla.edu.co' order by role, full_name;