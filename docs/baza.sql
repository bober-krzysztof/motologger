-- Książka serwisowa: tabele, prawa dostępu i magazyn zdjęć (uruchom raz)

create table public.motorcycles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  name text not null,
  make text, model text, year int, engine text, vin text, plate text,
  km int not null default 0 check (km >= 0),
  oc_until date, ac_until date, inspection_until date,
  notes text,
  created_at timestamptz not null default now(),
  unique (id, user_id)
);

create table public.entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  motorcycle_id uuid not null,
  title text not null,
  type text not null default 'Serwis',
  status text not null default 'Wykonane' check (status in ('Wykonane','Zaplanowane')),
  date date, km int, cost numeric(10,2), notes text,
  foreign key (motorcycle_id, user_id) references public.motorcycles (id, user_id) on delete cascade
);

create table public.parts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  motorcycle_id uuid not null,
  name text not null,
  mounted boolean not null default true,
  from_km int, off_km int, prior_km int default 0, limit_km int,
  notes text, photo_path text,
  foreign key (motorcycle_id, user_id) references public.motorcycles (id, user_id) on delete cascade
);

create table public.mileage (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  motorcycle_id uuid not null,
  date date not null default current_date,
  km int not null check (km >= 0),
  foreign key (motorcycle_id, user_id) references public.motorcycles (id, user_id) on delete cascade
);

create table public.photos (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid(),
  motorcycle_id uuid not null,
  path text not null,
  foreign key (motorcycle_id, user_id) references public.motorcycles (id, user_id) on delete cascade
);

-- Każdy widzi i zmienia tylko swoje dane
do $$
declare t text;
begin
  foreach t in array array['motorcycles','entries','parts','mileage','photos'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
    execute format('create policy own_rows on public.%I for all to authenticated
      using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id)', t);
  end loop;
end $$;

-- Prywatny magazyn zdjęć: ścieżka pliku to <id użytkownika>/<nazwa>
insert into storage.buckets (id, name, public) values ('photos', 'photos', false);

create policy own_photos on storage.objects for all to authenticated
  using (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'photos' and (storage.foldername(name))[1] = (select auth.uid())::text);
