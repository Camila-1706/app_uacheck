-- Correo institucional (MAIL_INST) de cada estudiante matriculado
alter table public.enrollments
  add column if not exists student_email text not null default '';

-- Devuelve null si se puede registrar, o el mensaje de error listo para mostrar
create or replace function public.check_registration(p_code text, p_email text, p_role text)
returns text language plpgsql stable security definer set search_path = public as $$
declare
  v_known_emails    int;
  v_matching_emails int;
begin
  if exists (select 1 from users where code = trim(p_code)) then
    return 'Ya existe una cuenta con ese código.';
  end if;

  if exists (select 1 from users where lower(email) = lower(trim(p_email))) then
    return 'Ya existe una cuenta con ese correo.';
  end if;

  -- Los docentes no vienen en el CSV, no hay con qué comparar
  if p_role <> 'student' then
    return null;
  end if;

  select count(*) into v_known_emails from enrollments
  where student_code = trim(p_code) and student_email <> '';

  -- Si ningún docente ha cargado su correo todavía, se deja pasar
  if v_known_emails = 0 then
    return null;
  end if;

  select count(*) into v_matching_emails from enrollments
  where student_code = trim(p_code)
    and lower(student_email) = lower(trim(p_email));

  if v_matching_emails = 0 then
    return 'Ese correo no corresponde al código ' || trim(p_code) ||
           '. Usa el correo institucional que tiene registrado la universidad.';
  end if;

  return null;
end;
$$;

grant execute on function public.check_registration(text, text, text) to anon, authenticated;

-- Por si alguien se salta la app: la misma revisión al guardar el perfil
create or replace function public.users_before_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_error text;
begin
  v_error := public.check_registration(new.code, new.email, new.role);
  if v_error is not null then
    raise exception '%', v_error;
  end if;
  return new;
end;
$$;

drop trigger if exists users_check_registration on public.users;
create trigger users_check_registration
  before insert on public.users
  for each row execute function public.users_before_insert();