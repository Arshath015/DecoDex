-- Retain collection-page provenance across resumable catalogue import batches.
alter table library_import_runs
  add column if not exists product_category_hints jsonb not null default '{}'::jsonb;
