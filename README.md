# Como

A small tool for two people running social accounts:

- **Website** (this phase): one person uploads posts (caption, platform, time, photos or a reel) and everyone tracks them on a 3-column board: Undone, In progress, Done.
- **Android app** (next phases): lists the same posts, downloads the media, and rings like an alarm 5 minutes before each post, and again at the post time if it is still Undone.

There is no login. The board is opened with a **secret link** (`https://<site>/#key=<secret>`). The key is checked by the database itself, so without it nobody can read or change anything, even with the public Supabase keys.

## Layout

```
supabase/migrations/0001_init.sql   tables, security rules, media bucket
supabase/set_board_key.sql          creates the secret key (run once)
web/                                the website (plain HTML/CSS/JS, no build step)
```

## Setup

1. Create a free project on [supabase.com](https://supabase.com).
2. In the Supabase **SQL editor**, run `supabase/migrations/0001_init.sql`.
3. Still in the SQL editor, run `supabase/set_board_key.sql`. It shows the secret key once. Keep it.
4. Put the **Project URL** and **anon public key** (Project Settings → API) in `web/config.js`.
5. The `web/` folder is deployed to GitHub Pages by `.github/workflows/pages.yml` on every push to `main` (Settings → Pages → Source: GitHub Actions). Live at https://ziadbastawy.github.io/khazna-accounts/
6. Share the link `https://<your-site>/#key=<secret key>`. The site remembers the key on that device and removes it from the address bar.

To change the key later (for example if the link leaked), run `set_board_key.sql` again and share the new link.

## Data model

`posts`

| column         | type                                  |
| -------------- | ------------------------------------- |
| `id`           | uuid                                  |
| `platform`     | `instagram` \| `tiktok`               |
| `caption`      | text                                  |
| `scheduled_at` | timestamptz                           |
| `status`       | `undone` \| `in_progress` \| `done`   |
| `media`        | json array of `{ path, type, name, size }` (files live in the private `media` bucket under `<post id>/`) |
| `created_at`, `updated_at` | timestamptz (`updated_at` is set automatically, used by the phone to sync) |

## Limits

- Supabase free plan: 50 MB per file, 1 GB total storage. Old media cleanup comes in a later phase.
