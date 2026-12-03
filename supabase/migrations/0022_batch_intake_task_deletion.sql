alter table batch_intake_runs
  add column if not exists deletion_requested_at timestamptz;

alter table batch_intake_diagnostics
  add column if not exists event_key uuid default gen_random_uuid();

update batch_intake_diagnostics
set event_key = gen_random_uuid()
where event_key is null;

alter table batch_intake_diagnostics
  alter column event_key set not null;

create unique index if not exists batch_intake_diagnostics_event_key_idx
  on batch_intake_diagnostics (event_key);

create index if not exists batch_intake_runs_pending_deletion_idx
  on batch_intake_runs (worker_lease_at)
  where deletion_requested_at is not null;
