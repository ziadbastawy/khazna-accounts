-- Como: posts board + media storage
-- Run once in the Supabase SQL editor (or with `supabase db push`).
--
-- Access model: there is no login. Every client sends the board's secret key
-- in an `x-board-key` HTTP header. Row Level Security only lets a request
-- through when that key matches the hash stored in private.board_key.
-- The key itself is never stored in plain text.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------------------
-- Secret key (private schema is not exposed by the API)
-- ---------------------------------------------------------------------------
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists private.board_key (
  id        int  primary key default 1 check (id = 1),
  key_hash  text not null
);

create or replace function public.has_board_key()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from private.board_key
    where key_hash = encode(
      extensions.digest(
        coalesce(current_setting('request.headers', true)::json ->> 'x-board-key', ''),
        'sha256'),
      'hex')
  );
$$;

revoke all on function public.has_board_key() from public;
grant execute on function public.has_board_key() to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Posts
-- ---------------------------------------------------------------------------
do $$ begin
  create type public.post_platform as enum ('instagram', 'tiktok');
exception when duplicate_object then null; end $$;

do $$ begin
  create type public.post_status as enum ('undone', 'in_progress', 'done');
exception when duplicate_object then null; end $$;

create table if not exists public.posts (
  id            uuid primary key default gen_random_uuid(),
  platform      public.post_platform not null,
  caption       text not null default '',
  scheduled_at  timestamptz not null,
  status        public.post_status not null default 'undone',
  -- Ordered list of uploaded files:
  -- [{ "path": "<post id>/0-photo.jpg", "type": "image" | "video", "name": "photo.jpg", "size": 12345 }]
  media         jsonb not null default '[]'::jsonb
                check (jsonb_typeof(media) = 'array'),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create index if not exists posts_scheduled_at_idx on public.posts (scheduled_at);
-- Lets the phone ask "what changed since my last sync?"
create index if not exists posts_updated_at_idx on public.posts (updated_at);

create or replace function public.touch_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

drop trigger if exists posts_touch_updated_at on public.posts;
create trigger posts_touch_updated_at
  before update on public.posts
  for each row execute function public.touch_updated_at();

alter table public.posts enable row level security;

drop policy if exists "board key can read posts"   on public.posts;
drop policy if exists "board key can add posts"    on public.posts;
drop policy if exists "board key can edit posts"   on public.posts;
drop policy if exists "board key can delete posts" on public.posts;

create policy "board key can read posts"   on public.posts for select to anon, authenticated using (public.has_board_key());
create policy "board key can add posts"    on public.posts for insert to anon, authenticated with check (public.has_board_key());
create policy "board key can edit posts"   on public.posts for update to anon, authenticated using (public.has_board_key()) with check (public.has_board_key());
create policy "board key can delete posts" on public.posts for delete to anon, authenticated using (public.has_board_key());

grant select, insert, update, delete on public.posts to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Media bucket (private: files are only reachable with the key or a signed URL)
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('media', 'media', false)
on conflict (id) do nothing;

drop policy if exists "board key can read media"   on storage.objects;
drop policy if exists "board key can add media"    on storage.objects;
drop policy if exists "board key can delete media" on storage.objects;

create policy "board key can read media" on storage.objects
  for select to anon, authenticated
  using (bucket_id = 'media' and public.has_board_key());

create policy "board key can add media" on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'media' and public.has_board_key());

create policy "board key can delete media" on storage.objects
  for delete to anon, authenticated
  using (bucket_id = 'media' and public.has_board_key());
