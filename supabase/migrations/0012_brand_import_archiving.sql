alter table brands
  add column if not exists brand_import_archived_at timestamptz;
