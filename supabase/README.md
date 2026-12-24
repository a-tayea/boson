# Catalog seed

`seed.sql` holds the demo categories, products, and variants. Image paths in that file are object keys relative to `buckets/product-images/`.

On CLI 3.5.0, local `supabase db reset` loads `seed.sql` and, when Storage is running, also uploads every file under `buckets/product-images/`. Each object is uploaded with overwrite. Migration `0003` inserts the `product-images` bucket before that step, so the CLI asks whether to overwrite the bucket's properties. `--yes` answers yes. The file upload still runs either way; answering no skips the property update only. `db reset` requires a running stack, so a fresh stack and an already-initialized stack take the same path: recreate the database, then upload. `supabase start` uploads the same files and does not ask about bucket properties.

`--no-seed` skips `seed.sql` only.

Do not run `supabase seed buckets` after a reset or start that already printed `Uploading:` lines. That command uploads the same files again. Run it when reset warns that storage seeding was skipped, or when the image files changed and you are not resetting:

```sh
supabase seed buckets
```

Local `supabase test db` and `supabase db reset` stay on the local stack. Do not point those commands at a hosted project.

## Hosted boson-dev

The CLI is v3, so hosted flags use `--remote`, not `--linked`. Hosted work targets `boson-dev` (`qzvzmkligezbibqtotsd`). Confirm the CLI `Target:` line identifies `boson-dev` before reviewing a preview or applying a push. If `Target:` is missing or names any other project, stop.

Preview the missing frozen migrations first:

```sh
supabase db push --dry-run --remote=qzvzmkligezbibqtotsd --skip-vault
```

Apply the reviewed push only after that preview:

```sh
supabase db push --remote=qzvzmkligezbibqtotsd --skip-vault
```

Never pass `--include-seed`. Never put the database password on the command line. `--skip-vault` keeps vault contents out of the push.

Catalog SQL is applied separately, and only when the hosted catalog is empty:

```sh
supabase db query --remote=qzvzmkligezbibqtotsd --file supabase/seed.sql
```

`seed.sql` uses plain inserts and is not idempotent. If frozen catalog rows already exist, stop. Do not delete or overwrite unexpected rows.

Upload product images after the catalog rows exist:

```sh
supabase seed buckets --remote=qzvzmkligezbibqtotsd
```

That command reads `[storage.buckets.product-images]` and uploads the committed files under `buckets/product-images/`.

Hosted Auth uses confirmation on, a minimum password length of 8, custom SMTP, and the app deep link. Local [`config.toml`](config.toml) keeps confirmation off. Do not push local Auth config onto the hosted project.
