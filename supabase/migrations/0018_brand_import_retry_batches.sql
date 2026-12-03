alter table library_import_runs
  add column if not exists retry_urls jsonb not null default '[]'::jsonb,
  add column if not exists retry_cursor integer not null default 0;

alter table library_import_runs
  drop constraint if exists library_import_runs_status_check;

alter table library_import_runs
  add constraint library_import_runs_status_check
  check (status in ('ready', 'complete', 'failed', 'partial'));
