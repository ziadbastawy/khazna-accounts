-- Optional cover image for a post (mainly for reels).
-- { "path": "<post id>/cover-x.jpg", "type": "image", "name": "x.jpg", "size": 123 }
alter table public.posts
  add column if not exists cover jsonb
  check (cover is null or jsonb_typeof(cover) = 'object');
