-- days = {3,5}, start_times = {'14:00','09:00'}, end_times = {'16:00','12:00'}
-- quiere decir: miércoles de 14:00 a 16:00 y viernes de 09:00 a 12:00
-- Se puede correr varias veces sin error.
alter table public.courses add column if not exists start_times text[] not null default '{}';
alter table public.courses add column if not exists end_times   text[] not null default '{}';

-- Solo si todavía existen las columnas viejas: pasar su horario a todos los días y borrarlas
do $$
begin
  if exists (select 1 from information_schema.columns
             where table_schema = 'public' and table_name = 'courses' and column_name = 'start_time') then
    execute $sql$
      update public.courses
      set start_times = array_fill(to_char(start_time, 'HH24:MI'), array[cardinality(days)]),
          end_times   = array_fill(to_char(end_time, 'HH24:MI'), array[cardinality(days)])
      where cardinality(start_times) = 0
    $sql$;

    alter table public.courses drop column start_time;
    alter table public.courses drop column end_time;
  end if;
end $$;

-- Las tres listas deben tener el mismo tamaño
alter table public.courses drop constraint if exists courses_schedule_same_size;
alter table public.courses add constraint courses_schedule_same_size check (
  cardinality(start_times) = cardinality(days)
  and cardinality(end_times) = cardinality(days)
);