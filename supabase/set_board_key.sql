-- Creates (or replaces) the board's secret key and shows it ONCE.
-- Run in the Supabase SQL editor after 0001_init.sql, then copy the `key`
-- value from the result. Running it again makes a new key and the old
-- secret link stops working.

with new_key as (
  select encode(extensions.gen_random_bytes(18), 'hex') as key
),
saved as (
  insert into private.board_key (id, key_hash)
  select 1, encode(extensions.digest(key, 'sha256'), 'hex') from new_key
  on conflict (id) do update set key_hash = excluded.key_hash
  returning 1
)
select key from new_key, saved;
