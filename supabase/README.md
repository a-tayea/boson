# Catalog seed

`seed.sql` holds the demo categories, products, and variants. Image paths in that file are object keys relative to `buckets/product-images/`.

On CLI 3.5.0, a local `supabase db reset` loads `seed.sql` and, when Storage is running, uploads every file under `buckets/product-images/`. Each object is uploaded with overwrite. Migration `0003` creates the `product-images` bucket before that step, so the CLI asks whether to overwrite the bucket properties. `--yes` answers yes. The file upload still runs either way; answering no skips the property update. `db reset` needs a running stack, so a fresh stack and an already-initialized stack follow the same path: recreate the database, then upload. `supabase start` uploads the same files and does not ask about bucket properties.

`--no-seed` skips `seed.sql`.

`supabase seed buckets` uploads the image files again. Use it when a reset warns that storage seeding was skipped, or when the image files changed and you are not resetting the database:

```sh
supabase seed buckets
```

Local `supabase test db` and `supabase db reset` run against the local stack.

## Hosted project

The CLI is v3, so hosted commands use `--remote`. The hosted project is `boson-dev` (`qzvzmkligezbibqtotsd`).

Preview the migrations first:

```sh
supabase db push --dry-run --remote=qzvzmkligezbibqtotsd --skip-vault
```

Apply the reviewed push after that preview:

```sh
supabase db push --remote=qzvzmkligezbibqtotsd --skip-vault
```

`--skip-vault` keeps vault contents out of the push. Catalog SQL is applied separately, when the hosted catalog is empty:

```sh
supabase db query --remote=qzvzmkligezbibqtotsd --file supabase/seed.sql
```

`seed.sql` uses plain inserts. Upload product images after the catalog rows exist:

```sh
supabase seed buckets --remote=qzvzmkligezbibqtotsd
```

That command reads `[storage.buckets.product-images]` and uploads the committed files under `buckets/product-images/`.

Hosted Auth uses email confirmation, a minimum password length of 8, custom SMTP, and the app deep link. Local [`config.toml`](config.toml) keeps confirmation off.
