-- MądraTools: persistent public image examples
-- Run once in Supabase Dashboard > SQL Editor > New query.
-- These policies intentionally let anonymous visitors upload and read example metadata.
-- Images and descriptions are public. Do not upload private or sensitive material.

create table if not exists public.training_examples (
  id uuid primary key default gen_random_uuid(),
  description text not null check (char_length(description) between 30 and 600),
  palette jsonb not null default '{}'::jsonb check (jsonb_typeof(palette) = 'object'),
  image_path text not null check (image_path ~ '^[0-9a-f-]+\.(jpg|png|webp|gif)$'),
  created_at timestamptz not null default now()
);

alter table public.training_examples enable row level security;
grant usage on schema public to anon, authenticated;
grant select, insert on public.training_examples to anon, authenticated;

drop policy if exists "Public can view MądraTools examples" on public.training_examples;
create policy "Public can view MądraTools examples"
  on public.training_examples for select
  to anon, authenticated
  using (true);

drop policy if exists "Public can add MądraTools examples" on public.training_examples;
create policy "Public can add MądraTools examples"
  on public.training_examples for insert
  to anon, authenticated
  with check (
    char_length(description) between 30 and 600
    and jsonb_typeof(palette) = 'object'
    and image_path ~ '^[0-9a-f-]+\.(jpg|png|webp|gif)$'
  );

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'training-examples',
  'training-examples',
  true,
  8388608,
  array['image/jpeg', 'image/png', 'image/webp', 'image/gif']::text[]
)
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Public can upload MądraTools example images" on storage.objects;
create policy "Public can upload MądraTools example images"
  on storage.objects for insert
  to anon, authenticated
  with check (
    bucket_id = 'training-examples'
    and name ~* '[.](jpg|png|webp|gif)$'
  );
-- Private server-side rate limit for Imagebank delete password attempts.
create table if not exists public.imagebank_delete_limits (
  ip_hash text primary key,
  attempts smallint not null default 0,
  window_started_at timestamptz not null default now(),
  blocked_until timestamptz
);
alter table public.imagebank_delete_limits enable row level security;
revoke all on table public.imagebank_delete_limits from anon, authenticated;
grant all on table public.imagebank_delete_limits to service_role;

-- Private per-IP rate limit for the public HTML prompt interpreter.
create table if not exists public.html_interpret_limits (
  ip_hash text primary key,
  requests smallint not null default 0,
  window_started_at timestamptz not null default now(),
  blocked_until timestamptz
);
alter table public.html_interpret_limits enable row level security;
revoke all on table public.html_interpret_limits from anon, authenticated;
grant all on table public.html_interpret_limits to service_role;

-- Anonymous image ratings: only star scores and public source identifiers are stored.
create table if not exists public.image_ratings (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz not null default now(),
  background_score smallint not null check (background_score between 1 and 5),
  main_score smallint not null check (main_score between 1 and 5),
  removal_score smallint not null check (removal_score between 1 and 5),
  background_source text check (background_source is null or length(background_source) <= 180),
  main_source text check (main_source is null or length(main_source) <= 180),
  removal_source text check (removal_source is null or length(removal_source) <= 180)
);
alter table public.image_ratings enable row level security;
revoke all on table public.image_ratings from anon, authenticated;
grant select, insert on table public.image_ratings to anon, authenticated;
drop policy if exists "Public can read image ratings" on public.image_ratings;
drop policy if exists "Public can submit image ratings" on public.image_ratings;
create policy "Public can read image ratings" on public.image_ratings for select to anon, authenticated using (true);
create policy "Public can submit image ratings" on public.image_ratings for insert to anon, authenticated with check (true);