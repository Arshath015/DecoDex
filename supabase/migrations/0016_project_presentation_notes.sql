alter table project_presentation_items
  add column if not exists notes text not null default '';
