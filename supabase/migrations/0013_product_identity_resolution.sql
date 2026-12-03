alter table products
  add column if not exists identity_attributes jsonb not null default '{}'::jsonb,
  add column if not exists duplicate_of_id uuid references products(id) on delete set null;

alter table brand_catalogue_products
  add column if not exists identity_attributes jsonb not null default '{}'::jsonb,
  add column if not exists canonical_url text;

alter table product_images
  add column if not exists perceptual_hash text;

create index if not exists products_identity_attributes_gin_idx
  on products using gin (identity_attributes);
create index if not exists brand_catalogue_products_identity_attributes_gin_idx
  on brand_catalogue_products using gin (identity_attributes);

create table if not exists product_identity_sources (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid references brands(id) on delete cascade,
  scope_id uuid,
  entity_kind text not null check (entity_kind in ('catalogue', 'project')),
  catalogue_product_id uuid references brand_catalogue_products(id) on delete cascade,
  product_id uuid references products(id) on delete cascade,
  source_url text not null,
  normalized_url text not null,
  variant_key text not null default '',
  source_kind text not null check (source_kind in ('source', 'canonical', 'redirect', 'alternate')),
  metadata jsonb not null default '{}'::jsonb,
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  constraint product_identity_sources_entity_check check (
    (entity_kind = 'catalogue' and catalogue_product_id is not null and product_id is null)
    or (entity_kind = 'project' and product_id is not null and catalogue_product_id is null)
  )
);

create unique index if not exists product_identity_sources_url_idx
  on product_identity_sources (
    entity_kind,
    coalesce(scope_id, '00000000-0000-0000-0000-000000000000'::uuid),
    coalesce(brand_id, '00000000-0000-0000-0000-000000000000'::uuid),
    normalized_url,
    variant_key
  );
create index if not exists product_identity_sources_catalogue_product_idx
  on product_identity_sources (catalogue_product_id) where catalogue_product_id is not null;
create index if not exists product_identity_sources_project_product_idx
  on product_identity_sources (product_id) where product_id is not null;

create table if not exists product_identity_keys (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid references brands(id) on delete cascade,
  key_type text not null,
  normalized_value text not null,
  scope_key text not null,
  entity_kind text not null check (entity_kind in ('catalogue', 'project')),
  catalogue_product_id uuid references brand_catalogue_products(id) on delete cascade,
  product_id uuid references products(id) on delete cascade,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  constraint product_identity_keys_entity_check check (
    (entity_kind = 'catalogue' and catalogue_product_id is not null and product_id is null)
    or (entity_kind = 'project' and product_id is not null and catalogue_product_id is null)
  )
);

create unique index if not exists product_identity_keys_value_idx
  on product_identity_keys (entity_kind, key_type, scope_key, normalized_value);
create index if not exists product_identity_keys_catalogue_product_idx
  on product_identity_keys (catalogue_product_id) where catalogue_product_id is not null;
create index if not exists product_identity_keys_project_product_idx
  on product_identity_keys (product_id) where product_id is not null;

create table if not exists product_identity_review_queue (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid references brands(id) on delete set null,
  entity_kind text not null check (entity_kind in ('catalogue', 'project')),
  entity_id uuid not null,
  candidate_entity_kind text not null check (candidate_entity_kind in ('catalogue', 'project')),
  candidate_entity_id uuid not null,
  confidence numeric(5, 4) not null check (confidence >= 0 and confidence <= 1),
  decision text not null check (decision in ('review', 'related_variant')),
  reason text not null,
  evidence jsonb not null default '[]'::jsonb,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'rejected', 'merged')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (entity_id <> candidate_entity_id)
);

create unique index if not exists product_identity_review_queue_pending_idx
  on product_identity_review_queue (
    entity_kind,
    least(entity_id, candidate_entity_id),
    greatest(entity_id, candidate_entity_id)
  ) where status = 'pending';
create index if not exists product_identity_review_queue_status_idx
  on product_identity_review_queue (status, created_at desc);

create table if not exists product_identity_audit_log (
  id uuid primary key default gen_random_uuid(),
  brand_id uuid references brands(id) on delete set null,
  decision text not null check (
    decision in ('auto_merge', 'review', 'related_variant', 'distinct', 'merge_confirmed', 'merge_reversed')
  ),
  entity_kind text not null check (entity_kind in ('catalogue', 'project')),
  entity_id uuid not null,
  candidate_entity_kind text not null check (candidate_entity_kind in ('catalogue', 'project')),
  candidate_entity_id uuid not null,
  confidence numeric(5, 4) not null check (confidence >= 0 and confidence <= 1),
  reason text not null,
  evidence jsonb not null default '[]'::jsonb,
  source_context jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index if not exists product_identity_audit_log_entities_idx
  on product_identity_audit_log (entity_kind, entity_id, created_at desc);

insert into product_identity_sources (
  brand_id, entity_kind, catalogue_product_id, source_url, normalized_url, source_kind
)
select brand_id, 'catalogue', id, source_url,
       regexp_replace(regexp_replace(trim(source_url), '#.*$', ''), '/+$', ''),
       'source'
from brand_catalogue_products
where source_url is not null and trim(source_url) <> ''
on conflict do nothing;

insert into product_identity_sources (
  brand_id, scope_id, entity_kind, product_id, source_url, normalized_url, source_kind
)
select brand_id, project_id, 'project', id, source_url,
       regexp_replace(regexp_replace(trim(source_url), '#.*$', ''), '/+$', ''),
       'source'
from products
where source_url is not null and trim(source_url) <> ''
on conflict do nothing;

insert into product_identity_sources (
  brand_id, scope_id, entity_kind, product_id, source_url, normalized_url, source_kind
)
select brand_id, project_id, 'project', id, canonical_url,
       regexp_replace(regexp_replace(trim(canonical_url), '#.*$', ''), '/+$', ''),
       'canonical'
from products
where canonical_url is not null and trim(canonical_url) <> ''
on conflict do nothing;

create or replace function register_product_identity_sources(
  p_entity_kind text,
  p_entity_id uuid,
  p_brand_id uuid,
  p_scope_id uuid,
  p_aliases jsonb default '[]'::jsonb,
  p_keys jsonb default '[]'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  alias jsonb;
  identity_key jsonb;
  alias_url text;
  alias_variant text;
  key_type text;
  key_value text;
  key_scope text;
  existing_kind text;
  existing_id uuid;
begin
  if p_entity_kind not in ('catalogue', 'project')
    or jsonb_typeof(p_aliases) <> 'array'
    or jsonb_typeof(p_keys) <> 'array' then
    raise exception 'Invalid product identity registration payload.';
  end if;

  for alias in select value from jsonb_array_elements(p_aliases)
  loop
    alias_url := nullif(alias->>'normalizedUrl', '');
    alias_variant := coalesce(alias->>'variantKey', '');
    if alias_url is null then
      continue;
    end if;
    perform pg_advisory_xact_lock(hashtextextended(
      p_entity_kind || ':' || coalesce(p_scope_id::text, 'global') || ':' ||
      coalesce(p_brand_id::text, 'global') || ':' || alias_url || ':' || alias_variant,
      0
    ));
    select source.entity_kind,
           coalesce(source.catalogue_product_id, source.product_id)
    into existing_kind, existing_id
    from product_identity_sources source
    where coalesce(source.scope_id, '00000000-0000-0000-0000-000000000000'::uuid)
        = coalesce(p_scope_id, '00000000-0000-0000-0000-000000000000'::uuid)
      and coalesce(source.brand_id, '00000000-0000-0000-0000-000000000000'::uuid)
        = coalesce(p_brand_id, '00000000-0000-0000-0000-000000000000'::uuid)
      and source.normalized_url = alias_url
      and source.variant_key = alias_variant
      and source.entity_kind = p_entity_kind;

    if found and existing_id is distinct from p_entity_id then
      return jsonb_build_object(
        'conflictKind', existing_kind,
        'conflictEntityId', existing_id,
        'reason', 'normalized_url'
      );
    end if;
  end loop;

  for identity_key in select value from jsonb_array_elements(p_keys)
  loop
    key_type := nullif(identity_key->>'type', '');
    key_value := nullif(identity_key->>'value', '');
    key_scope := coalesce(nullif(identity_key->>'scope', ''), coalesce(p_brand_id::text, 'global'));
    if key_type is null or key_value is null then
      continue;
    end if;

    perform pg_advisory_xact_lock(hashtextextended(
      p_entity_kind || ':' || key_type || ':' || key_scope || ':' || key_value,
      0
    ));
    select identity.entity_kind,
           coalesce(identity.catalogue_product_id, identity.product_id)
    into existing_kind, existing_id
    from product_identity_keys identity
    where identity.key_type = key_type
      and identity.scope_key = key_scope
      and identity.normalized_value = key_value
      and identity.entity_kind = p_entity_kind;

    if found and existing_id is distinct from p_entity_id then
      return jsonb_build_object(
        'conflictKind', existing_kind,
        'conflictEntityId', existing_id,
        'reason', 'stable_identifier:' || key_type
      );
    end if;
  end loop;

  for alias in select value from jsonb_array_elements(p_aliases)
  loop
    alias_url := nullif(alias->>'normalizedUrl', '');
    alias_variant := coalesce(alias->>'variantKey', '');
    if alias_url is null then
      continue;
    end if;
    insert into product_identity_sources (
      brand_id, scope_id, entity_kind, catalogue_product_id, product_id,
      source_url, normalized_url, variant_key, source_kind, metadata
    )
    values (
      p_brand_id,
      p_scope_id,
      p_entity_kind,
      case when p_entity_kind = 'catalogue' then p_entity_id else null end,
      case when p_entity_kind = 'project' then p_entity_id else null end,
      coalesce(nullif(alias->>'sourceUrl', ''), alias_url),
      alias_url,
      coalesce(alias->>'variantKey', ''),
      coalesce(nullif(alias->>'sourceKind', ''), 'source'),
      coalesce(alias->'metadata', '{}'::jsonb)
    )
    on conflict do nothing;
  end loop;

  for identity_key in select value from jsonb_array_elements(p_keys)
  loop
    key_type := nullif(identity_key->>'type', '');
    key_value := nullif(identity_key->>'value', '');
    key_scope := coalesce(nullif(identity_key->>'scope', ''), coalesce(p_brand_id::text, 'global'));
    if key_type is null or key_value is null then
      continue;
    end if;
    insert into product_identity_keys (
      brand_id, key_type, normalized_value, scope_key, entity_kind,
      catalogue_product_id, product_id, metadata
    )
    values (
      p_brand_id,
      key_type,
      key_value,
      key_scope,
      p_entity_kind,
      case when p_entity_kind = 'catalogue' then p_entity_id else null end,
      case when p_entity_kind = 'project' then p_entity_id else null end,
      coalesce(identity_key->'metadata', '{}'::jsonb)
    )
    on conflict do nothing;
  end loop;

  return jsonb_build_object(
    'conflictKind', null,
    'conflictEntityId', null,
    'reason', null
  );
end;
$$;

revoke all on function register_product_identity_sources(text, uuid, uuid, uuid, jsonb, jsonb) from public;
grant execute on function register_product_identity_sources(text, uuid, uuid, uuid, jsonb, jsonb) to service_role;
