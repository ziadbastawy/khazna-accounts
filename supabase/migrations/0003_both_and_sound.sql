-- A post can go to both platforms, and can carry the sound to use
-- (a link or a name, free text).
alter type public.post_platform add value if not exists 'both';

alter table public.posts
  add column if not exists sound text not null default '';
