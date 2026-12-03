create table if not exists project_presentation_items (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null references projects(id) on delete cascade,
  item_type text not null check (item_type in ('product', 'catalogue_product', 'inspiration')),
  product_id uuid references products(id) on delete cascade,
  catalogue_product_id uuid references brand_catalogue_products(id) on delete cascade,
  inspiration_id uuid references inspirations(id) on delete cascade,
  name text not null,
  brand_name text,
  category_name text,
  source_url text,
  image_url text,
  details jsonb not null default '{}'::jsonb,
  section_order integer not null default 0,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (
    (item_type = 'product' and product_id is not null and catalogue_product_id is null and inspiration_id is null) or
    (item_type = 'catalogue_product' and product_id is null and catalogue_product_id is not null and inspiration_id is null) or
    (item_type = 'inspiration' and product_id is null and catalogue_product_id is null and inspiration_id is not null)
  )
);

create unique index if not exists project_presentation_product_unique
  on project_presentation_items (project_id, product_id)
  where product_id is not null;
create unique index if not exists project_presentation_catalogue_product_unique
  on project_presentation_items (project_id, catalogue_product_id)
  where catalogue_product_id is not null;
create unique index if not exists project_presentation_inspiration_unique
  on project_presentation_items (project_id, inspiration_id)
  where inspiration_id is not null;
create index if not exists project_presentation_order_idx
  on project_presentation_items (project_id, section_order, sort_order);

drop trigger if exists project_presentation_items_set_updated_at on project_presentation_items;
create trigger project_presentation_items_set_updated_at
  before update on project_presentation_items
  for each row execute function set_updated_at();

alter table project_presentation_items enable row level security;

create or replace function add_project_presentation_items(p_project_id uuid, p_items jsonb)
returns table (added integer, duplicates integer)
language plpgsql
as $$
declare
  inserted_count integer;
  requested_count integer;
begin
  requested_count := jsonb_array_length(p_items);
  insert into project_presentation_items (
    project_id, item_type, product_id, catalogue_product_id, inspiration_id,
    name, brand_name, category_name, source_url, image_url, details,
    section_order, sort_order
  )
  select
    p_project_id,
    rows.item_type,
    rows.product_id,
    rows.catalogue_product_id,
    rows.inspiration_id,
    rows.name,
    rows.brand_name,
    rows.category_name,
    rows.source_url,
    rows.image_url,
    coalesce(rows.details, '{}'::jsonb),
    coalesce(rows.section_order, 0),
    coalesce(rows.sort_order, 0)
  from jsonb_to_recordset(p_items) as rows(
    item_type text,
    product_id uuid,
    catalogue_product_id uuid,
    inspiration_id uuid,
    name text,
    brand_name text,
    category_name text,
    source_url text,
    image_url text,
    details jsonb,
    section_order integer,
    sort_order integer
  )
  on conflict do nothing;
  get diagnostics inserted_count = row_count;
  return query select inserted_count, requested_count - inserted_count;
end;
$$;
