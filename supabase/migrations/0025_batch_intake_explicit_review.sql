alter table batch_intake_items
  add column if not exists reviewed_at timestamptz;

alter table batch_intake_entities
  add column if not exists reviewed_at timestamptz;

alter table batch_intake_items
  alter column approved set default false;

alter table batch_intake_entities
  alter column approved set default false;

alter table batch_intake_entities
  drop constraint if exists batch_intake_entities_status_check;

alter table batch_intake_entities
  add constraint batch_intake_entities_status_check
  check (status in ('extracted', 'duplicate', 'uncertain', 'failed', 'ignored', 'committed'));

update batch_intake_items
set reviewed_at = coalesce(reviewed_at, updated_at)
where status = 'committed'
  and approved = true;

update batch_intake_entities
set reviewed_at = coalesce(reviewed_at, updated_at)
where status = 'committed'
  and approved = true;

update batch_intake_items
set approved = false
where approved = true
  and status in ('extracted', 'duplicate');

update batch_intake_entities
set approved = false
where approved = true
  and status in ('extracted', 'duplicate', 'uncertain', 'failed');

update batch_intake_runs as run
set approved_product_count = (
      select count(*)::integer
      from batch_intake_items as item
      where item.batch_intake_id = run.id
        and item.approved = true
        and item.status in ('extracted', 'duplicate', 'committed')
    ),
    approved_entity_count = (
      select count(*)::integer
      from batch_intake_entities as entity
      where entity.batch_intake_id = run.id
        and entity.approved = true
        and entity.entity_type <> 'unknown'
        and entity.status in ('extracted', 'duplicate', 'committed')
    );
