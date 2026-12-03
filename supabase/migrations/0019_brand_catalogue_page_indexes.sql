create extension if not exists pg_trgm;

create index if not exists brand_catalogue_products_active_page_idx
  on brand_catalogue_products (brand_id, name, id)
  where duplicate_of_id is null;

create index if not exists brand_catalogue_products_active_category_page_idx
  on brand_catalogue_products (brand_id, category_name, name, id)
  where duplicate_of_id is null;

create index if not exists brand_catalogue_products_active_name_search_idx
  on brand_catalogue_products using gin (name gin_trgm_ops)
  where duplicate_of_id is null;
