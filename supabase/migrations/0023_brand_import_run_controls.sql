alter table library_import_runs
  add column if not exists control_state text not null default 'running'
  check (control_state in ('running', 'pause_requested', 'paused', 'stop_requested', 'stopped'));
