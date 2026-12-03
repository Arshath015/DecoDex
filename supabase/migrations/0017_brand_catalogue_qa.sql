alter table library_import_runs
  add column if not exists qa_status text not null default 'not_started',
  add column if not exists qa_report jsonb not null
    default '{"checkedProductIds":[],"issues":[]}'::jsonb;
