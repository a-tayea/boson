# Catalog seed

`seed.sql` holds the demo categories, products, and variants. Image paths in that file are object keys relative to `buckets/product-images/`.

On CLI 3.5.0, local `supabase db reset` loads `seed.sql` and, when Storage is running, also uploads every file under `buckets/product-images/`. Each object is uploaded with overwrite. Migration `0003` inserts the `product-images` bucket before that step, so the CLI asks whether to overwrite the bucket's properties. `--yes` answers yes. The file upload still runs either way; answering no skips the property update only. `db reset` requires a running stack, so a fresh stack and an already-initialized stack take the same path: recreate the database, then upload. `supabase start` uploads the same files and does not ask about bucket properties.

`--no-seed` skips `seed.sql` only.

Do not run `supabase seed buckets` after a reset or start that already printed `Uploading:` lines. That command uploads the same files again. Run it when reset warns that storage seeding was skipped, or when the image files changed and you are not resetting:

```sh
supabase seed buckets
```

The hosted upload is `supabase seed buckets --remote`. That step belongs to milestone 11. The CLI is v3, so the flag is `--remote`, not `--linked`.
