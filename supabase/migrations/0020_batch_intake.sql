create table if not exists batch_intake_runs (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references projects(id) on delete cascade,
  name text not null,
  status text not null default 'queued'
    check (status in ('queued', 'processing', 'review', 'committing', 'complete', 'partial', 'failed')),
  input_link_count integer not null default 0,
  unique_link_count integer not null default 0,
  duplicate_link_count integer not null default 0,
  invalid_link_count integer not null default 0,
  invalid_links jsonb not null default '[]'::jsonb,
  brand_count integer not null default 0,
  completed_brand_count integer not null default 0,
  discovered_product_count integer not null default 0,
  extracted_product_count integer not null default 0,
  direct_product_count integer not null default 0,
  category_product_count integer not null default 0,
  brand_product_count integer not null default 0,
  source_overlap_product_count integer not null default 0,
  duplicate_product_count integer not null default 0,
  failed_product_count integer not null default 0,
  attention_count integer not null default 0,
  approved_product_count integer not null default 0,
  committed_product_count integer not null default 0,
  progress_message text,
  error text,
  attempt_count integer not null default 0,
  worker_token uuid,
  worker_lease_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  completed_at timestamptz
);

create table if not exists batch_intake_brand_jobs (
  id uuid primary key default gen_random_uuid(),
  batch_intake_id uuid not null references batch_intake_runs(id) on delete cascade,
  brand_key text not null,
  brand_name text not null,
  website_url text not null,
  source_links jsonb not null default '[]'::jsonb,
  source_results jsonb not null default '{}'::jsonb,
  estimated_size integer not null default 0,
  job_order integer not null default 0,
  status text not null default 'queued'
    check (status in ('queued', 'processing', 'complete', 'partial', 'failed')),
  discovery_complete boolean not null default false,
  discovered_count integer not null default 0,
  extracted_count integer not null default 0,
  duplicate_count integer not null default 0,
  failed_count integer not null default 0,
  error text,
  attempt_count integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (batch_intake_id, brand_key)
);

create table if not exists batch_intake_items (
  id uuid primary key default gen_random_uuid(),
  batch_intake_id uuid not null references batch_intake_runs(id) on delete cascade,
  brand_job_id uuid not null references batch_intake_brand_jobs(id) on delete cascade,
  identity_key text not null,
  source_url text not null,
  canonical_url text,
  source_kinds text[] not null default '{}',
  category_hints jsonb not null default '[]'::jsonb,
  status text not null default 'queued'
    check (status in ('queued', 'extracting', 'extracted', 'duplicate', 'failed', 'committed')),
  extracted_data jsonb,
  duplicate_of_catalogue_product_id uuid references brand_catalogue_products(id) on delete set null,
  needs_attention boolean not null default false,
  attention_reasons jsonb not null default '[]'::jsonb,
  error text,
  attempt_count integer not null default 0,
  approved boolean not null default true,
  catalogue_product_id uuid references brand_catalogue_products(id) on delete set null,
  project_product_id uuid references products(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (batch_intake_id, identity_key)
);

create index if not exists batch_intake_runs_project_updated_idx
  on batch_intake_runs (project_id, updated_at desc);
create index if not exists batch_intake_brand_jobs_order_idx
  on batch_intake_brand_jobs (batch_intake_id, job_order);
create index if not exists batch_intake_items_page_idx
  on batch_intake_items (batch_intake_id, status, created_at desc);
create index if not exists batch_intake_items_brand_idx
  on batch_intake_items (brand_job_id, status, created_at);

alter table batch_intake_runs enable row level security;
alter table batch_intake_brand_jobs enable row level security;
alter table batch_intake_items enable row level security;

alter table library_import_runs
  add column if not exists batch_intake_id uuid references batch_intake_runs(id) on delete set null,
  add column if not exists batch_intake_name text,
  add column if not exists staged_product_data jsonb not null default '{}'::jsonb;

alter table brand_catalogue_products
  add column if not exists batch_intake_id uuid references batch_intake_runs(id) on delete set null,
  add column if not exists batch_intake_name text;

create index if not exists library_import_runs_batch_idx
  on library_import_runs (batch_intake_id, created_at desc);
create index if not exists brand_catalogue_products_batch_idx
  on brand_catalogue_products (batch_intake_id, brand_id);

create or replace function set_batch_intake_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists batch_intake_runs_updated_at on batch_intake_runs;
create trigger batch_intake_runs_updated_at
  before update on batch_intake_runs
  for each row execute function set_batch_intake_updated_at();

drop trigger if exists batch_intake_brand_jobs_updated_at on batch_intake_brand_jobs;
create trigger batch_intake_brand_jobs_updated_at
  before update on batch_intake_brand_jobs
  for each row execute function set_batch_intake_updated_at();

drop trigger if exists batch_intake_items_updated_at on batch_intake_items;
create trigger batch_intake_items_updated_at
  before update on batch_intake_items
  for each row execute function set_batch_intake_updated_at();
