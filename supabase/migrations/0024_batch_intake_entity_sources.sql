alter table batch_intake_runs
  add column if not exists extracted_entity_count integer not null default 0,
  add column if not exists extracted_work_count integer not null default 0,
  add column if not exists uncertain_classification_count integer not null default 0,
  add column if not exists approved_entity_count integer not null default 0,
  add column if not exists committed_entity_count integer not null default 0;

alter table batch_intake_brand_jobs
  add column if not exists source_type text,
  add column if not exists classification_confidence numeric,
  add column if not exists classification_evidence jsonb not null default '[]'::jsonb;

alter table batch_intake_items
  add column if not exists source_type text,
  add column if not exists classification_confidence numeric,
  add column if not exists classification_evidence jsonb not null default '[]'::jsonb,
  add column if not exists transfer_route text not null default 'brand_import'
    check (transfer_route in ('brand_import', 'global_catalogue'));

create table if not exists creative_entities (
  id uuid primary key default gen_random_uuid(),
  entity_type text not null check (entity_type in (
    'designer', 'artist_artisan', 'workshop', 'association', 'directory',
    'gallery_curator', 'marketplace'
  )),
  name text not null,
  profile text,
  location text,
  discipline text,
  materials jsonb not null default '[]'::jsonb,
  website_url text,
  source_url text not null,
  canonical_url text,
  image_urls jsonb not null default '[]'::jsonb,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (entity_type, source_url)
);

create index if not exists creative_entities_type_name_idx
  on creative_entities (entity_type, lower(name));
create index if not exists creative_entities_source_idx
  on creative_entities (source_url);
alter table creative_entities enable row level security;

create table if not exists creative_entity_projects (
  entity_id uuid not null references creative_entities(id) on delete cascade,
  project_id uuid not null references projects(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (entity_id, project_id)
);
alter table creative_entity_projects enable row level security;

create table if not exists creative_entity_relationships (
  id uuid primary key default gen_random_uuid(),
  from_entity_id uuid not null references creative_entities(id) on delete cascade,
  to_entity_id uuid not null references creative_entities(id) on delete cascade,
  relationship_type text not null check (relationship_type in (
    'member_of', 'represented_by', 'curated_by', 'part_of', 'associated_with'
  )),
  source_url text,
  created_at timestamptz not null default now(),
  unique (from_entity_id, to_entity_id, relationship_type)
);
alter table creative_entity_relationships enable row level security;

create table if not exists creative_entity_works (
  entity_id uuid not null references creative_entities(id) on delete cascade,
  catalogue_product_id uuid not null references brand_catalogue_products(id) on delete cascade,
  project_id uuid not null references projects(id) on delete cascade,
  relationship_type text not null check (relationship_type in ('created_by', 'designed_by', 'crafted_by')),
  source_url text,
  created_at timestamptz not null default now(),
  primary key (entity_id, catalogue_product_id, project_id)
);
alter table creative_entity_works enable row level security;

create table if not exists batch_intake_entities (
  id uuid primary key default gen_random_uuid(),
  batch_intake_id uuid not null references batch_intake_runs(id) on delete cascade,
  brand_job_id uuid not null references batch_intake_brand_jobs(id) on delete cascade,
  entity_type text not null check (entity_type in (
    'designer', 'artist_artisan', 'workshop', 'association', 'directory',
    'gallery_curator', 'marketplace', 'unknown'
  )),
  name text not null,
  profile text,
  location text,
  discipline text,
  materials jsonb not null default '[]'::jsonb,
  website_url text,
  source_url text not null,
  canonical_url text,
  image_urls jsonb not null default '[]'::jsonb,
  parent_source_url text,
  relationship_type text check (relationship_type in (
    'member_of', 'represented_by', 'curated_by', 'part_of', 'associated_with'
  )),
  classification_confidence numeric not null default 0,
  classification_evidence jsonb not null default '[]'::jsonb,
  status text not null default 'extracted'
    check (status in ('extracted', 'duplicate', 'uncertain', 'failed', 'committed')),
  approved boolean not null default true,
  creative_entity_id uuid references creative_entities(id) on delete set null,
  error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (batch_intake_id, entity_type, source_url)
);

create index if not exists batch_intake_entities_page_idx
  on batch_intake_entities (batch_intake_id, status, created_at);
create index if not exists batch_intake_entities_job_idx
  on batch_intake_entities (brand_job_id, status, created_at);
alter table batch_intake_entities enable row level security;

drop trigger if exists creative_entities_updated_at on creative_entities;
create trigger creative_entities_updated_at
  before update on creative_entities
  for each row execute function set_batch_intake_updated_at();

drop trigger if exists batch_intake_entities_updated_at on batch_intake_entities;
create trigger batch_intake_entities_updated_at
  before update on batch_intake_entities
  for each row execute function set_batch_intake_updated_at();
