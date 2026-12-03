-- =========================================================
-- DATOS DE PRUEBA (todo inventado; correos terminados en .prueba@udla.edu.co)
-- Contraseña de todas las cuentas: Prueba2026
-- Las cuentas se marcan con datos_prueba = true para poder borrarlas.
-- Se puede correr varias veces. Requiere haber corrido antes el 07.
-- PARA BORRAR TODO LO DE PRUEBA: corre solo la parte 1.
-- =========================================================

-- 1. Borrar los datos de prueba anteriores (también los de la versión vieja)
delete from public.courses
where teacher_id in (
  select id from auth.users
  where raw_user_meta_data->>'datos_prueba' = 'true' or email like '%.prueba@udla.edu.co'
);
delete from public.users
where id in (
  select id from auth.users
  where raw_user_meta_data->>'datos_prueba' = 'true' or email like '%.prueba@udla.edu.co'
);
delete from auth.users
where raw_user_meta_data->>'datos_prueba' = 'true' or email like '%.prueba@udla.edu.co';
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
    jsonb_build_object('full_name', p_full_name, 'code', p_code, 'role', p_role, 'datos_prueba', true),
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

-- 3. Estudiantes inventados (los correos no existen, no reciben nada)
-- Pedro Silva queda matriculado pero SIN cuenta, como pasa en la vida real
create temporary table estudiantes_prueba (
  codigo text,
  nombre text,
  correo text,
  tiene_cuenta boolean
);

insert into estudiantes_prueba values
  ('9990000001', 'Ana María Rojas', 'ana.rojas.prueba@udla.edu.co', true),
  ('9990000002', 'Luis Felipe Cárdenas', 'luis.cardenas.prueba@udla.edu.co', true),
  ('9990000003', 'Sofía Muñoz Pardo', 'sofia.munoz.prueba@udla.edu.co', true),
  ('9990000004', 'Juan Esteban Vargas', 'juan.vargas.prueba@udla.edu.co', true),
  ('9990000005', 'Valentina Ortiz Leal', 'valentina.ortiz.prueba@udla.edu.co', true),
  ('9990000006', 'Mateo Castro Díaz', 'mateo.castro.prueba@udla.edu.co', true),
  ('9990000007', 'Camila Herrera Ruiz', 'camila.herrera.prueba@udla.edu.co', true),
  ('9990000008', 'Santiago Gil Ramos', 'santiago.gil.prueba@udla.edu.co', true),
  ('9990000009', 'Isabella Mora Peña', 'isabella.mora.prueba@udla.edu.co', true),
  ('9990000010', 'Daniel Rincón Soto', 'daniel.rincon.prueba@udla.edu.co', true),
  ('9990000011', 'Mariana Quintero Gómez', 'mariana.quintero.prueba@udla.edu.co', true),
  ('9990000012', 'Pedro Silva Arias', 'pedro.silva.prueba@udla.edu.co', false);

-- 4. Docentes, cuentas, materias, matrículas y clases pasadas
do $$
declare
  v_teacher1 uuid;
  v_teacher2 uuid;
  v_student record;
  v_software uuid;
  v_databases uuid;
  v_calculus uuid;
begin
  -- Los docentes deben estar autorizados antes de crearlos
  insert into public.allowed_teachers (email) values
    ('docente1.prueba@udla.edu.co'),
    ('docente2.prueba@udla.edu.co');

  v_teacher1 := public.crear_usuario_prueba('docente1.prueba@udla.edu.co', 'Carlos Pérez', '900001', 'teacher', 'Facultad de Ingeniería');
  v_teacher2 := public.crear_usuario_prueba('docente2.prueba@udla.edu.co', 'Marta Gómez', '900002', 'teacher', 'Facultad de Ciencias Básicas');

  -- Una cuenta por estudiante, menos Pedro
  for v_student in select * from estudiantes_prueba where tiene_cuenta loop
    perform public.crear_usuario_prueba(
      v_student.correo, v_student.nombre, v_student.codigo, 'student', 'Ingeniería de Sistemas'
    );
  end loop;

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
  -- Software: los 12. Bases de Datos: los 8 primeros. Cálculo: del 5 al 12.
  insert into public.enrollments (course_id, student_code, student_name, student_email)
  select v_software, codigo, nombre, correo from estudiantes_prueba;

  insert into public.enrollments (course_id, student_code, student_name, student_email)
  select v_databases, codigo, nombre, correo from estudiantes_prueba
  where codigo <= '9990000008';

  insert into public.enrollments (course_id, student_code, student_name, student_email)
  select v_calculus, codigo, nombre, correo from estudiantes_prueba
  where codigo >= '9990000005';

  -- Clases ya finalizadas: 3 de Software, 2 de Bases de Datos, 1 de Cálculo
  insert into public.sessions (course_id, started_at, ended_at, late_after_minutes) values
    (v_software,  now() - interval '9 days', now() - interval '9 days' + interval '2 hours', 10),
    (v_software,  now() - interval '7 days', now() - interval '7 days' + interval '3 hours', 10),
    (v_software,  now() - interval '2 days', now() - interval '2 days' + interval '2 hours', 10),
    (v_databases, now() - interval '8 days', now() - interval '8 days' + interval '2 hours', 10),
    (v_databases, now() - interval '1 day',  now() - interval '1 day'  + interval '2 hours', 10),
    (v_calculus,  now() - interval '6 days', now() - interval '6 days' + interval '2 hours', 10);

  -- Asistencias variadas: según el número del estudiante y de la clase,
  -- unos quedan presentes, otros tarde y otros sin fila (ausentes)
  insert into public.attendances (session_id, student_id, status, marked_at)
  select s.id,
         u.id,
         case when (lista.numero + clase.numero) % 6 = 1 then 'late' else 'present' end,
         s.started_at + case when (lista.numero + clase.numero) % 6 = 1
                             then interval '20 minutes' else interval '4 minutes' end
  from public.sessions s
  join (select id, row_number() over (order by started_at) as numero
        from public.sessions) clase on clase.id = s.id
  join public.enrollments e on e.course_id = s.course_id
  join public.users u on u.code = e.student_code
  join (select codigo, row_number() over (order by codigo) as numero
        from estudiantes_prueba) lista on lista.codigo = e.student_code
  where s.course_id in (v_software, v_databases, v_calculus)
    and (lista.numero + clase.numero) % 6 <> 0;
end $$;

-- 5. Lo temporal ya no se necesita
drop function public.crear_usuario_prueba(text, text, text, text, text);
drop table estudiantes_prueba;

-- Para revisar: cuentas creadas y matrículas por materia
select role, count(*) as cuentas from public.users
where id in (select id from auth.users where raw_user_meta_data->>'datos_prueba' = 'true')
group by role;

select c.name, count(*) as matriculados
from public.courses c join public.enrollments e on e.course_id = c.id
where c.teacher_id in (select id from auth.users where raw_user_meta_data->>'datos_prueba' = 'true')
group by c.name;