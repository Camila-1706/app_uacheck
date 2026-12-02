-- Enlace de la foto de cada usuario ('' = sin foto)
alter table public.users add column if not exists avatar_url text not null default '';

-- Carpeta de fotos. Es pública: se ve con el enlace, que lleva el id (imposible de adivinar)
insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do nothing;

-- Cada uno solo puede tocar SU archivo: <su id>.jpg
drop policy if exists "cada uno sube su foto" on storage.objects;
create policy "cada uno sube su foto" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'avatars' and name = auth.uid()::text || '.jpg');

drop policy if exists "cada uno cambia su foto" on storage.objects;
create policy "cada uno cambia su foto" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and name = auth.uid()::text || '.jpg');

drop policy if exists "cada uno ve su foto" on storage.objects;
create policy "cada uno ve su foto" on storage.objects
  for select to authenticated
  using (bucket_id = 'avatars' and name = auth.uid()::text || '.jpg');

-- users no tiene política de UPDATE, así que la foto se guarda con esta función
create or replace function public.set_my_photo(p_url text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'Debes iniciar sesión.';
  end if;

  -- Solo se acepta el enlace de SU foto en el bucket avatars
  if p_url not like '%/storage/v1/object/public/avatars/' || auth.uid()::text || '.jpg%' then
    raise exception 'Enlace de foto no válido.';
  end if;

  update users set avatar_url = p_url where id = auth.uid();
end;
$$;

revoke all on function public.set_my_photo(text) from public, anon;
grant execute on function public.set_my_photo(text) to authenticated;