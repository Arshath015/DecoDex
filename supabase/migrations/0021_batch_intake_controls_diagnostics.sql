alter table batch_intake_runs
  drop constraint if exists batch_intake_runs_status_check;

alter table batch_intake_runs
  add constraint batch_intake_runs_status_check
    check (status in ('queued', 'processing', 'paused', 'review', 'committing', 'complete', 'partial', 'failed', 'stopped')),
  add column if not exists control_request text
    check (control_request is null or control_request in ('pause', 'stop')),
  add column if not exists active_stage text not null default 'queued',
  add column if not exists resume_stage text,
  add column if not exists current_brand_job_id uuid
    references batch_intake_brand_jobs(id) on delete set null,
  add column if not exists last_progress_at timestamptz not null default now(),
  add column if not exists stall_timeout_seconds integer not null default 180
    check (stall_timeout_seconds between 30 and 1800);

alter table batch_intake_brand_jobs
  add column if not exists active_stage text,
  add column if not exists current_source_url text,
  add column if not exists last_progress_at timestamptz not null default now(),
  add column if not exists started_at timestamptz,
  add column if not exists completed_at timestamptz;

alter table batch_intake_items
  add column if not exists brand_import_run_id uuid
    references library_import_runs(id) on delete set null,
  add column if not exists transfer_status text
    check (transfer_status is null or transfer_status in ('queued', 'processing', 'completed', 'failed')),
  add column if not exists transfer_attempt_count integer not null default 0,
  add column if not exists transfer_started_at timestamptz,
  add column if not exists transferred_at timestamptz,
  add column if not exists transfer_error text;

alter table batch_intake_brand_jobs
  drop constraint if exists batch_intake_brand_jobs_status_check;

alter table batch_intake_brand_jobs
  add constraint batch_intake_brand_jobs_status_check
    check (status in ('queued', 'processing', 'paused', 'complete', 'partial', 'failed', 'stopped'));

alter table batch_intake_items
  drop constraint if exists batch_intake_items_status_check;

alter table batch_intake_items
  add constraint batch_intake_items_status_check
    check (status in ('queued', 'extracting', 'extracted', 'duplicate', 'failed', 'committed', 'stopped'));

create table if not exists batch_intake_diagnostics (
  id uuid primary key default gen_random_uuid(),
  batch_intake_id uuid not null references batch_intake_runs(id) on delete cascade,
  brand_job_id uuid references batch_intake_brand_jobs(id) on delete set null,
  item_id uuid references batch_intake_items(id) on delete set null,
  source_url text,
  stage text not null,
  status text not null,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  duration_ms integer,
  retry_count integer not null default 0,
  progress jsonb not null default '{}'::jsonb,
  error text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists batch_intake_diagnostics_run_time_idx
  on batch_intake_diagnostics (batch_intake_id, created_at desc);
create index if not exists batch_intake_diagnostics_brand_stage_idx
  on batch_intake_diagnostics (brand_job_id, stage, status, created_at desc);
create index if not exists batch_intake_diagnostics_run_filters_idx
  on batch_intake_diagnostics (batch_intake_id, brand_job_id, stage, status, created_at desc);
create index if not exists batch_intake_items_import_run_idx
  on batch_intake_items (brand_import_run_id)
  where brand_import_run_id is not null;

alter table batch_intake_diagnostics enable row level security;
