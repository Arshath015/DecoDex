-- Keep manually created products in the Global Library without inventing a
-- source URL. The originating project product ID makes these inserts idempotent.
alter table brand_catalogue_products
  alter column source_url drop not null;

alter table brand_catalogue_products
  add column if not exists origin_product_id uuid;

create unique index if not exists brand_catalogue_products_origin_product_idx
  on brand_catalogue_products (origin_product_id);
