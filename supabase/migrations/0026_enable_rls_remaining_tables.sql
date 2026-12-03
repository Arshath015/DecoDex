-- These tables were readable with the public (anon) key. The app only uses the
-- service role on the server, which bypasses row level security.
alter table brand_catalogue_products enable row level security;
alter table product_identity_audit_log enable row level security;
alter table product_identity_keys enable row level security;
alter table product_identity_review_queue enable row level security;
alter table product_identity_sources enable row level security;
