-- El estudiante corrige su nombre o su código (por si se equivocó al registrarse).
-- users no tiene política de UPDATE, así que se hace con esta función que valida todo.
create or replace function public.update_my_profile(p_full_name text, p_code text)
returns void language plpgsql security definer set search_path = public as $$
declare
  v_full_name text := trim(p_full_name);
  v_code      text := trim(p_code);
  v_my_email  text;
  v_known_emails    int;
  v_matching_emails int;
begin
  if auth.uid() is null then
    raise exception 'Debes iniciar sesión.';
  end if;

  if v_full_name = '' then
    raise exception 'Escribe tu nombre completo.';
  end if;

  if v_code !~ '^[0-9]{6,15}$' then
    raise exception 'El código debe tener solo números (entre 6 y 15 dígitos).';
  end if;

  if exists (select 1 from users where code = v_code and id <> auth.uid()) then
    raise exception 'Ya existe una cuenta con ese código.';
  end if;

  select email into v_my_email from users where id = auth.uid();

  -- Si la universidad ya tiene el correo de ese código, debe ser el suyo
  select count(*) into v_known_emails from enrollments
  where student_code = v_code and student_email <> '';

  if v_known_emails > 0 then
    select count(*) into v_matching_emails from enrollments
    where student_code = v_code and lower(student_email) = lower(v_my_email);

    if v_matching_emails = 0 then
      raise exception 'Ese código no corresponde a tu correo institucional.';
    end if;
  end if;

  update users set full_name = v_full_name, code = v_code where id = auth.uid();
end;
$$;

revoke all on function public.update_my_profile(text, text) from public, anon;
grant execute on function public.update_my_profile(text, text) to authenticated;