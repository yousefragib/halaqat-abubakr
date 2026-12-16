# Disposable validation fixture

All files in this folder are intended only for the isolated GitHub Actions job on the `ci/free-validation` branch.

- `schema-baseline.sql` is schema/catalog DDL only; it contains no production table rows or user identifiers.
- `phase2-role-hardening.sql` is a review candidate and is applied only to the ephemeral local Supabase database created by CI.
- `phase2-rls.test.sql` creates synthetic role fixtures in a transaction and rolls them back.
- `supabase-config.toml` points only to local services.

The workflow contains no Supabase credentials, does not link a remote Supabase project, and has no Render deployment step.
