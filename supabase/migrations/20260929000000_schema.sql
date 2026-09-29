-- Adawy monorepo — initial schema (multitenancy.md §3/§4 + sync-design.md)
-- Golden rule (multitenancy.md §2): every business table carries
-- company_id TEXT NOT NULL — no exceptions. System tables (companies,
-- user_companies) are the only ones without it.
--
-- Column conventions mirror the Drift side 1:1 so the edge functions
-- (S2/S3) never convert:
--   timestamps  = bigint epoch-ms (local sync stores epoch ms ints)
--   deleted_at  = bigint epoch-ms, NULL = alive (soft delete, sync-design §5)
--   updated_at  = maintained by trigger = the local `server_updated_at`

-- ─────────────────────────────────────────────────────────────────────────────
-- System tables (no company_id — multitenancy.md §2)
-- ─────────────────────────────────────────────────────────────────────────────

-- companies.id IS the tenant slug sent in X-Company-ID ('supplies', 'pack'...)
create table companies (
  id   text primary key,
  name text not null,
  slug text not null unique
);

-- roles: admin | manager | worker | viewer (multitenancy.md §4)
create table user_companies (
  user_id    uuid not null references auth.users(id) on delete cascade,
  company_id text not null references companies(id) on delete cascade,
  role       text not null check (role in ('admin','manager','worker','viewer')),
  primary key (user_id, company_id)
);
create index user_companies_user_idx on user_companies(user_id);
create index user_companies_company_idx on user_companies(company_id);

-- ─────────────────────────────────────────────────────────────────────────────
-- Business tables (company_id NOT NULL + index — multitenancy.md §2/§3)
-- ─────────────────────────────────────────────────────────────────────────────

-- Master data: the SERVER curates the catalog (T7: no scraping — the server
-- never invents store codes). No write policies: app + anon are denied;
-- rows change via dashboard/service_role (migrations only — multitenancy.md §4).
create table products (
  id              uuid primary key default gen_random_uuid(),
  company_id      text not null references companies(id),
  code            text not null,
  name_ar         text not null,
  name_en         text not null,
  category        text not null,
  retail_price    double precision not null check (retail_price > 0),
  wholesale_price double precision check (wholesale_price is null or (wholesale_price > 0 and wholesale_price <= retail_price)),
  unit            text not null,
  image           text not null default '',
  best_seller     boolean not null default false,
  deleted_at      bigint,
  created_at      bigint not null default (extract(epoch from now()) * 1000)::bigint,
  updated_at      bigint not null default (extract(epoch from now()) * 1000)::bigint,
  unique (company_id, code)
);
create index products_company_idx on products(company_id);
create index products_company_updated_idx on products(company_id, updated_at);

-- Transactional: append-only (sync-design §6) — writes come ONLY through the
-- push edge function with the user's own JWT (multitenancy.md §3).
create table quotes (
  id              uuid primary key,            -- client quote_id (idempotent retry = same row)
  company_id      text not null references companies(id),
  status          text not null default 'draft',  -- draft | sent (lifecycle grows later)
  total_retail    double precision not null default 0,
  total_wholesale double precision not null default 0,
  deleted_at      bigint,
  created_at      bigint not null default (extract(epoch from now()) * 1000)::bigint,
  updated_at      bigint not null default (extract(epoch from now()) * 1000)::bigint
);
create index quotes_company_idx on quotes(company_id);
create index quotes_company_updated_idx on quotes(company_id, updated_at);

-- Detail rows ride NESTED inside the quote's outbox payload (sync-design §2/
-- shop_tables.dart): no per-row server link, only company_id for isolation.
-- product_id stays FK-free: the payload carries the CLIENT-side product id;
-- resolving it to the server row is the push function's job (S2).
create table quote_items (
  id             uuid primary key default gen_random_uuid(),
  company_id     text not null references companies(id),
  quote_id       uuid not null references quotes(id) on delete cascade,
  product_id     text not null,
  qty            integer not null default 1 check (qty > 0),
  price_snapshot double precision not null check (price_snapshot > 0),
  created_at     bigint not null default (extract(epoch from now()) * 1000)::bigint,
  updated_at     bigint not null default (extract(epoch from now()) * 1000)::bigint
);
create index quote_items_company_quote_idx on quote_items(company_id, quote_id);

-- ─────────────────────────────────────────────────────────────────────────────
-- updated_at trigger (epoch-ms, matches local server_updated_at)
-- ─────────────────────────────────────────────────────────────────────────────

create or replace function set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at = (extract(epoch from now()) * 1000)::bigint;
  return new;
end;
$$;

create trigger products_set_updated_at before update on products
  for each row execute function set_updated_at();
create trigger quotes_set_updated_at before update on quotes
  for each row execute function set_updated_at();
create trigger quote_items_set_updated_at before update on quote_items
  for each row execute function set_updated_at();

-- ─────────────────────────────────────────────────────────────────────────────
-- RLS — the two templates per table (multitenancy.md §4), read split from
-- write. user_companies is the ONLY membership source — never
-- current_setting('app.current_company') (SDK never sets it).
-- ─────────────────────────────────────────────────────────────────────────────

alter table companies enable row level security;
create policy companies_read on companies
  for select using (auth.role() = 'authenticated');

alter table user_companies enable row level security;
-- Members see their own memberships only. NO insert/update/delete policies:
-- membership is granted from migrations / dashboard only (multitenancy.md §4).
create policy uc_read on user_companies
  for select using (user_id = auth.uid());

alter table products enable row level security;
-- Read: every member of the company. Write: none (server-curated, see above).
create policy products_read on products
  for select using (
    company_id in (select company_id from user_companies where user_id = auth.uid())
  );

alter table quotes enable row level security;

-- Read: every member of the company.
create policy quotes_read on quotes
  for select using (
    company_id in (select company_id from user_companies where user_id = auth.uid())
  );

-- Write: admin/manager/worker only — viewer denied (multitenancy.md §4).
create policy quotes_insert on quotes
  for insert with check (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role in ('admin','manager','worker'))
  );
create policy quotes_update on quotes
  for update using (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role in ('admin','manager','worker'))
  ) with check (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role in ('admin','manager','worker'))
  );
create policy quotes_delete on quotes
  for delete using (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role in ('admin','manager'))
  );

alter table quote_items enable row level security;

create policy quote_items_read on quote_items
  for select using (
    company_id in (select company_id from user_companies where user_id = auth.uid())
  );
create policy quote_items_insert on quote_items
  for insert with check (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role in ('admin','manager','worker'))
  );
create policy quote_items_update on quote_items
  for update using (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role in ('admin','manager','worker'))
  ) with check (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role in ('admin','manager','worker'))
  );
create policy quote_items_delete on quote_items
  for delete using (
    company_id in (select company_id from user_companies where user_id = auth.uid() and role in ('admin','manager'))
  );

-- ─────────────────────────────────────────────────────────────────────────────
-- Seed: tenant 'supplies' + the 48-product catalog (8 rows transcribed 1:1
-- from the FROZEN demo MockData + 40 synthetic — same split documented in
-- apps/shop_app/lib/data/database/seed.dart, codes sort identically).
-- Runs as migration owner → bypasses RLS by definition.
-- ─────────────────────────────────────────────────────────────────────────────

insert into companies (id, name, slug) values
  ('supplies', 'Supplies', 'supplies');
-- NOTE: 'Supplies' is a placeholder display name — real AR/EN names come from
-- the dashboard before any app surface reads it.

insert into products (company_id, code, name_ar, name_en, category, retail_price, wholesale_price, unit, best_seller) values
  -- ── the 8 frozen-demo rows ──
  ('supplies', '59',  'كوب شاي ورق ٧ أونصة',        'Paper Tea Cup 7oz',        'مستلزمات المائدة', 35,  30,  'باكو', true),
  ('supplies', '136', 'كيس زيبر مكسرات',            'Zipper Nut Bags',          'أكياس وتغليف',     260, 245, 'كيلو', true),
  ('supplies', '363', 'رول فويل ١٠ متر',            'Foil Roll 10m',            'فويل وورق',        60,  60,  'رول',  true),
  ('supplies', '229', 'بكرة لاصق كريستال ١٥٠ متر',   'Crystal Tape 150m',        'لواصق',            48,  40,  'قطعة', true),
  ('supplies', '198', 'أعواد شيش طاووك',             'Skewer Sticks',            'أدوات المطبخ',     15,  12,  'باكو', false),
  ('supplies', '445', 'جوانتي ماسك قطن',             'Cotton Grip Gloves',       'العناية بالمنزل',  45,  45,  'قطعة', false),
  ('supplies', '216', 'شاليموه سوستة',               'Flexible Straws',          'مستلزمات المائدة', 28,  25,  'باكو', false),
  ('supplies', '314', 'شنطة وردة يد خارجية',         'Rose Handle Bag',          'أكياس وتغليف',     165, 150, 'كيلو', false),
  -- ── the 40 synthetic rows (seed.dart parity) ──
  ('supplies', '601', 'طبق ورق مسطح 26سم',           'Flat Paper Plate 26cm',        'مستلزمات المائدة', 42,  36,  'باكو', false),
  ('supplies', '602', 'شوكة بلاستيك سودا تقيلة',     'Heavy Black Plastic Fork',     'مستلزمات المائدة', 55,  48,  'باكو', true),
  ('supplies', '603', 'سكينة بلاستيك شفاف',          'Clear Plastic Knife',          'مستلزمات المائدة', 50,  50,  'باكو', false),
  ('supplies', '604', 'منديل سفرة مجوز',             '2-Ply Dinner Napkin',          'مستلزمات المائدة', 38,  32,  'باكو', false),
  ('supplies', '605', 'كوب قهوة ورق 4 أونصة',        'Paper Coffee Cup 4oz',         'مستلزمات المائدة', 30,  26,  'باكو', false),
  ('supplies', '606', 'علبة برجر كرافت',             'Kraft Burger Box',             'مستلزمات المائدة', 65,  58,  'باكو', false),
  ('supplies', '611', 'إسفنجة مواعين خشنة',          'Scouring Kitchen Sponge',      'أدوات المطبخ',     18,  15,  'باكو', false),
  ('supplies', '612', 'سلك مواعين ستانلس',           'Stainless Scouring Pad',       'أدوات المطبخ',     22,  19,  'باكو', false),
  ('supplies', '613', 'جوانتي مطبخ لاتكس',           'Latex Kitchen Gloves',         'أدوات المطبخ',     40,  35,  'باكو', true),
  ('supplies', '614', 'فوطة مطبخ قطن',               'Cotton Kitchen Towel',         'أدوات المطبخ',     30,  27,  'قطعة', false),
  ('supplies', '615', 'مصفاة بلاستيك',               'Plastic Strainer',             'أدوات المطبخ',     55,  50,  'قطعة', false),
  ('supplies', '616', 'قطاعة خضار يدوي',            'Manual Vegetable Cutter',      'أدوات المطبخ',     85,  78,  'قطعة', false),
  ('supplies', '617', 'مشبك أكياس',                  'Food Bag Clip Set',            'أدوات المطبخ',     25,  22,  'باكو', false),
  ('supplies', '701', 'كيس ساندوتش ورق',             'Paper Sandwich Bag',           'أكياس وتغليف',     25,  22,  'كيلو', false),
  ('supplies', '702', 'رول ستريتش شفاف 50سم',        'Clear Stretch Film Roll 50cm', 'أكياس وتغليف',     180, 165, 'رول',  true),
  ('supplies', '703', 'شنطة قماش غير منسوج',         'Non-Woven Fabric Bag',         'أكياس وتغليف',     22,  18,  'قطعة', false),
  ('supplies', '704', 'كيس حفظ شفاف بسوستة',         'Clear Zip Storage Bag',        'أكياس وتغليف',     70,  63,  'باكو', false),
  ('supplies', '705', 'شنطة هدايا كرافت بيد',        'Kraft Gift Bag with Handles',  'أكياس وتغليف',     35,  30,  'قطعة', false),
  ('supplies', '706', 'بابلز تغليف فقاعات',          'Bubble Wrap Roll',             'أكياس وتغليف',     120, 108, 'رول',  false),
  ('supplies', '801', 'ورق زبدة 30سم',               'Parchment Baking Paper 30cm',  'فويل وورق',        48,  44,  'رول',  false),
  ('supplies', '802', 'رول نايلون غذائي 45سم',       'Cling Food Wrap 45cm',         'فويل وورق',        52,  47,  'رول',  false),
  ('supplies', '803', 'ورق كرافت لف 70سم',           'Kraft Wrapping Paper 70cm',    'فويل وورق',        40,  36,  'رول',  false),
  ('supplies', '804', 'صينية فويل مستطيلة',          'Rectangular Foil Tray',        'فويل وورق',        33,  29,  'باكو', true),
  ('supplies', '805', 'غطا صينية فويل',              'Foil Tray Lid',                'فويل وورق',        28,  25,  'باكو', false),
  ('supplies', '806', 'ورق ألومنيوم تقيل',           'Heavy Aluminum Foil Roll',     'فويل وورق',        210, 195, 'رول',  false),
  ('supplies', '807', 'مفرش سفرة بلاستيك رول',       'Plastic Table Cover Roll',     'فويل وورق',        75,  68,  'رول',  false),
  ('supplies', '901', 'بكرة سلوتيب عريض 48مم',       'Wide Packing Tape 48mm',       'لواصق',            32,  27,  'قطعة', true),
  ('supplies', '902', 'سلوتيب شفاف رفيع 24مم',       'Clear Tape Narrow 24mm',       'لواصق',            18,  16,  'قطعة', false),
  ('supplies', '903', 'دبل فيس فوم',                 'Double-Sided Foam Tape',       'لواصق',            45,  40,  'قطعة', false),
  ('supplies', '904', 'لاصق ماسك دهانات',            'Painter Masking Tape',         'لواصق',            27,  24,  'قطعة', false),
  ('supplies', '905', 'أمير لاصق سريع',              'Super Glue Tube',              'لواصق',            15,  13,  'قطعة', false),
  ('supplies', '906', 'شمع مسدس رفيع',               'Glue Gun Stick Slim',          'لواصق',            12,  10,  'قطعة', false),
  ('supplies', '907', 'ستيكر سعر أبيض',              'White Price Sticker Roll',     'لواصق',            20,  18,  'رول',  false),
  ('supplies', '951', 'ملمع زجاج بخاخ',              'Glass Cleaner Spray',          'العناية بالمنزل',  48,  43,  'قطعة', false),
  ('supplies', '952', 'منظف أرضيات لافندر',          'Lavender Floor Cleaner',       'العناية بالمنزل',  65,  58,  'قطعة', true),
  ('supplies', '953', 'صابون مواعين ليمون',          'Lemon Dish Soap',              'العناية بالمنزل',  38,  34,  'قطعة', false),
  ('supplies', '954', 'فرشة تواليت',                 'Toilet Brush',                 'العناية بالمنزل',  45,  40,  'قطعة', false),
  ('supplies', '955', 'جاروف ومقشة',                 'Dustpan and Broom Set',        'العناية بالمنزل',  95,  88,  'قطعة', false),
  ('supplies', '956', 'أكياس قمامة كبيرة',           'Large Garbage Bags',           'العناية بالمنزل',  58,  52,  'باكو', false),
  ('supplies', '957', 'فوطة مايكروفايبر',            'Microfiber Cloth',             'العناية بالمنزل',  32,  28,  'باكو', false);

-- ─────────────────────────────────────────────────────────────────────────────
-- Membership grant template (multitenancy.md §4: memberships come from
-- migrations / dashboard only — NOT from the app). Run AFTER the demo user
-- exists in auth.users (S7), then verify isolation: a supplies member must
-- see zero 'pack' rows (pack has no products seeded yet — the check is the
-- empty result + the 403 on write attempts).
--
-- insert into user_companies (user_id, company_id, role)
-- values ('<AUTH-USER-UUID>', 'supplies', 'worker');
-- ─────────────────────────────────────────────────────────────────────────────
