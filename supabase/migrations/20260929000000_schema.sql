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
  image_path      text not null default '',
  best_seller     boolean not null default false,
  description     text,
  min_qty         integer not null default 1,
  qty_multiple    integer not null default 1,
  is_new          boolean not null default false,
  source_url      text,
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
-- Seed: tenant 'supplies' (+ real catalog below).
-- ─────────────────────────────────────────────────────────────────────────────

insert into companies (id, name, slug) values
  ('supplies', 'Supplies', 'supplies');
-- NOTE: 'Supplies' is a placeholder display name — real AR/EN names come from
-- the dashboard before any app surface reads it.

insert into products (company_id, code, name_ar, name_en, category, retail_price, wholesale_price, unit, description, min_qty, qty_multiple, best_seller, is_new, image_path, source_url) values
  ('supplies', '59', 'كوب شاي ورق ٧ أونصة', 'Paper Tea Cup, 7 oz', 'مستلزمات المائدة', 30, 28, 'باكو', 'كوب ورق بجدار واحد لتقديم الشاي. متوفر بعمق.', 20, 10, true, false, 'assets/products/59.webp', 'https://aladawyshop.com/product/paper-tea-cup-7oz/'),
  ('supplies', '136', 'كيس زيبر مكسرات', 'Zipper Nut Bags', 'أكياس وتغليف', 245, 242, 'كيلو', 'أكياس زيبر قابلة لإعادة الغلق للمكسرات والمواد الجافة، تُباع بالكيلو.', 3, 1, true, false, 'assets/products/136.webp', 'https://aladawyshop.com/product/zipper-nut-bags/'),
  ('supplies', '363', 'رول فويل ١٠ متر', 'Aluminium Foil Roll, 10 m', 'فويل وورق', 60, 60, 'رول', 'فويل مطبخ عشرة أمتار. متوفر بكميات طول السنة.', 12, 6, true, false, 'assets/products/363.webp', 'https://aladawyshop.com/product/foil-roll-10m/'),
  ('supplies', '229', 'بكرة لاصق كريستال ١٥٠ متر', 'Crystal Tape, 150 m', 'لواصق', 40, 38, 'قطعة', 'لاصق تغليف شفاف، بكرة ١٥٠ مترًا. صنف سريع دائم.', 24, 12, true, false, 'assets/products/229.webp', 'https://aladawyshop.com/product/crystal-tape-150m/'),
  ('supplies', '198', 'أعواد شيش طاووك', 'Shish Tawook Skewers', 'أدوات المطبخ', 12, 10, 'باكو', 'أعواد بامبو بثلاثة أطوال. حركة كثيفة في موسم الشوي.', 10, 5, true, false, 'assets/products/198.webp', 'https://aladawyshop.com/product/skewer-sticks/'),
  ('supplies', '445', 'جوانتي ماسك قطن', 'Cotton Grip Gloves', 'العناية بالمنزل', 45, 45, 'قطعة', 'جوانتي قطن بكف مانع للانزلاق، لحمل الصواني الساخنة.', 12, 6, true, false, 'assets/products/445.webp', 'https://aladawyshop.com/product/cotton-grip-gloves/'),
  ('supplies', '224', 'كوب شاي ورق ٩ أونصة', 'Paper Tea Cup, 9 oz', 'مستلزمات المائدة', 32, 30, 'باكو', 'كوب الشاي الأكبر — نفس الجدار وسعة أكبر.', 20, 10, false, false, 'assets/products/224.webp', 'https://aladawyshop.com/product/paper-tea-cup-9oz/'),
  ('supplies', '107', 'كوب قهوة ٤ أونصة', 'Coffee Cup, 4 oz', 'مستلزمات المائدة', 25, 23, 'باكو', 'مقاس الإسبريسو والقهوة التركي، جدار واحد.', 20, 10, false, false, 'assets/products/107.webp', 'https://aladawyshop.com/product/coffee-cup-4oz/'),
  ('supplies', '212', 'كوب سعودي أبيض', 'Saudi Cup, White', 'مستلزمات المائدة', 22, 20, 'باكو', 'كوب سعودي بدون يد، أبيض، خمسون في الباكو.', 10, 5, false, false, 'assets/products/212.webp', 'https://aladawyshop.com/product/saudi-cup-white/'),
  ('supplies', '308', 'معلقة تركي أبيض', 'Turkish Spoon, White', 'مستلزمات المائدة', 20, 17, 'باكو', 'معلقة بلاستيك بيضاء قصيرة، خمسون في الباكو.', 10, 5, false, false, 'assets/products/308.webp', 'https://aladawyshop.com/product/turkish-spoon-white/'),
  ('supplies', '71', 'معالق ألوان', 'Coloured Spoons', 'مستلزمات المائدة', 15, 12, 'باكو', 'ألوان متنوعة، خمسة وعشرون في الباكو.', 10, 5, false, false, 'assets/products/71.webp', 'https://aladawyshop.com/product/colored-spoons/'),
  ('supplies', '216', 'شاليموه سوستة', 'Flexible Straws', 'مستلزمات المائدة', 25, 20, 'باكو', 'شاليموه قابل للثني بألوان متنوعة.', 20, 10, false, true, 'assets/products/216.webp', 'https://aladawyshop.com/product/flexible-straws/'),
  ('supplies', '329', 'ورق كات كيك', 'Cupcake Liners', 'مستلزمات المائدة', 20, 20, 'باكو', 'ورق مقاوم للدهون للكب كيك وتقطيع التورت.', 10, 5, false, false, 'assets/products/329.webp', 'https://aladawyshop.com/product/cupcake-liners/'),
  ('supplies', '386', 'مفرش سفرة', 'Table Cover Roll', 'مستلزمات المائدة', 80, 80, 'رول', 'مفرش سفرة يُستخدم مرة واحدة، يُباع بالكيلو.', 5, 1, false, false, 'assets/products/386.webp', 'https://aladawyshop.com/product/table-cover-roll/'),
  ('supplies', '283', 'رول سفرة ألوان', 'Coloured Table Roll', 'مستلزمات المائدة', 40, 40, 'رول', 'رول سفرة نصف كيلو بالألوان للمناسبات والتقديم.', 5, 1, false, false, 'assets/products/283.webp', 'https://aladawyshop.com/product/table-roll-colored/'),
  ('supplies', '4', 'كيس أورينتد سادة', 'Oriented Plain Bags', 'أكياس وتغليف', 140, 135, 'كيلو', 'أكياس فيلم أورينتد شفافة بدون طباعة، بأربعة مقاسات.', 5, 1, false, false, 'assets/products/4.webp', 'https://aladawyshop.com/product/oriented-plain-bags/'),
  ('supplies', '354', 'رول أكياس ثلاجة', 'Fridge Bag Roll', 'أكياس وتغليف', 40, 35, 'باكو', 'أكياس ثلاجة ٢٠ × ٣٥ سم على رول مخرّم.', 12, 6, false, false, 'assets/products/354.webp', 'https://aladawyshop.com/product/fridge-bags-roll/'),
  ('supplies', '352', 'رول قمامة', 'Bin Liner Roll', 'أكياس وتغليف', 70, 70, 'كيلو', 'أكياس قمامة على رول، تُباع بالكيلو.', 5, 1, false, false, 'assets/products/352.webp', 'https://aladawyshop.com/product/garbage-bag-roll/'),
  ('supplies', '74', 'شنط أهلاً وسهلاً', 'Ahlan Wa Sahlan Carriers', 'أكياس وتغليف', 85, 82, 'كيلو', 'شنط مطبوعة بثلاثة مقاسات.', 10, 5, false, false, 'assets/products/74.webp', 'https://aladawyshop.com/product/welcome-bags/'),
  ('supplies', '314', 'شنطة وردة يد خارجية', 'Rose Handle Carrier', 'أكياس وتغليف', 150, 147, 'كيلو', 'شنطة مطبوعة بيد خارجية.', 10, 5, false, true, 'assets/products/314.webp', 'https://aladawyshop.com/product/rose-handle-bag/'),
  ('supplies', '358', 'ورق اير فراير مدور', 'Air Fryer Liners, Round', 'فويل وورق', 100, 100, 'باكو', 'ورق مخرّم مدور، مائة في الباكو.', 10, 5, false, true, 'assets/products/358.webp', 'https://aladawyshop.com/product/air-fryer-paper-round/'),
  ('supplies', '418', 'رول فوطة ممتصة للزيت', 'Oil-Absorbing Towel Roll', 'فويل وورق', 45, 45, 'رول', 'رول ورق ممتص لتصفية المقليات.', 12, 6, false, true, 'assets/products/418.webp', 'https://aladawyshop.com/product/oil-absorbing-towel/'),
  ('supplies', '328', 'رول استيكر رمضان ٥ متر', 'Ramadan Sticker Roll, 5 m', 'فويل وورق', 45, 45, 'رول', 'ورق استيكر مطبوع بأشكال موسمية. يُطلب بكثافة قبل رمضان.', 10, 5, false, false, 'assets/products/328.webp', 'https://aladawyshop.com/product/ramadan-sticker-roll/'),
  ('supplies', '211', 'مناديل جيب وايت', 'Pocket Tissues, White', 'فويل وورق', 25, 20, 'باكو', 'عشرة باكوات في الشريط، أبيض سادة.', 20, 10, false, false, 'assets/products/211.webp', 'https://aladawyshop.com/product/pocket-tissues/'),
  ('supplies', '242', 'بكر لاصق ألوان', 'Coloured Tape', 'لواصق', 160, 155, 'كيلو', 'لاصق تغليف ملون يُباع بالكيلو.', 3, 1, false, false, 'assets/products/242.webp', 'https://aladawyshop.com/product/colored-tape/'),
  ('supplies', '158', 'مسدس شمع تايواني', 'Glue Gun, Taiwanese', 'لواصق', 225, 225, 'قطعة', 'مسدس شمع ساخن للتغليف وأعمال العرض.', 6, 3, false, false, 'assets/products/158.webp', 'https://aladawyshop.com/product/glue-gun/'),
  ('supplies', '384', 'كيس شمع مسدس ٢٥ قطعة', 'Glue Sticks, 25 pcs', 'لواصق', 160, 120, 'باكو', 'أصابع شمع ساخن مطابقة للمسدس، خمسة وعشرون في الكيس.', 10, 5, false, false, 'assets/products/384.webp', 'https://aladawyshop.com/product/glue-sticks/'),
  ('supplies', '253', 'ولاعة غاز', 'Gas Lighter', 'أدوات المطبخ', 30, 30, 'قطعة', 'ولاعة طويلة العنق قابلة لإعادة التعبئة للبوتاجاز والشوايات.', 12, 6, false, false, 'assets/products/253.webp', 'https://aladawyshop.com/product/gas-lighter/'),
  ('supplies', '396', 'ولاعة غاز لوكس', 'Gas Lighter, Deluxe', 'أدوات المطبخ', 30, 30, 'قطعة', 'جسم أثقل، لهب قابل للضبط، ومحبس أفضل.', 12, 6, false, false, 'assets/products/396.webp', 'https://aladawyshop.com/product/gas-lighter-deluxe/'),
  ('supplies', '397', 'مصفي كبيرة', 'Strainer, Large', 'أدوات المطبخ', 60, 60, 'قطعة', 'مصفاة شبكية كبيرة مفردة.', 6, 3, false, false, 'assets/products/397.webp', 'https://aladawyshop.com/product/large-strainer/'),
  ('supplies', '319', 'طقم مصفي استيل كبير', 'Steel Strainer Set, Large', 'أدوات المطبخ', 70, 70, 'طقم', 'مصافي استانلس متداخلة بالمقاس الكبير.', 4, 2, false, false, 'assets/products/319.webp', 'https://aladawyshop.com/product/steel-strainer-set-large/'),
  ('supplies', '256', 'طقم مصفي استيل صغير', 'Steel Strainer Set, Small', 'أدوات المطبخ', 55, 55, 'طقم', 'مصافي استانلس متداخلة بالمقاس الصغير.', 4, 2, false, false, 'assets/products/256.webp', 'https://aladawyshop.com/product/steel-strainer-set-small/'),
  ('supplies', '337', 'طقم مصفي استيل ألوان', 'Steel Strainer Set, Coloured', 'أدوات المطبخ', 60, 60, 'طقم', 'طقم مصافي استانلس مطلي بألوان متنوعة.', 4, 2, false, true, 'assets/products/337.webp', 'https://aladawyshop.com/product/steel-strainer-set-colored/'),
  ('supplies', '45', 'قشارة بطاطس يد خشب', 'Peeler, Wooden Handle', 'أدوات المطبخ', 13, 13, 'قطعة', 'سلاح كربوني ويد خشب مخروطة.', 12, 6, false, false, 'assets/products/45.webp', 'https://aladawyshop.com/product/peeler-wood-handle/'),
  ('supplies', '122', 'قشارة بطاطس بلاستيك لوكس', 'Peeler, Plastic Deluxe', 'أدوات المطبخ', 24, 24, 'قطعة', 'قبضة مصبوبة وسلاح استانلس دوّار.', 12, 6, false, false, 'assets/products/122.webp', 'https://aladawyshop.com/product/peeler-plastic-deluxe/'),
  ('supplies', '149', 'عصارة ليمون استانلس', 'Lemon Squeezer, Stainless', 'أدوات المطبخ', 45, 45, 'قطعة', 'عصارة استانلس بمفصل لليمون.', 6, 3, false, false, 'assets/products/149.webp', 'https://aladawyshop.com/product/lemon-squeezer/'),
  ('supplies', '371', 'معلقة سيليكون', 'Silicone Spoon', 'أدوات المطبخ', 35, 35, 'قطعة', 'معلقة سيليكون مقاومة للحرارة، تُباع بالقطعة.', 6, 3, false, false, 'assets/products/371.webp', 'https://aladawyshop.com/product/silicone-spoon/'),
  ('supplies', '370', 'طقم معالق خشب ٣×١', 'Wooden Spoon Set, 3-in-1', 'أدوات المطبخ', 45, 45, 'طقم', 'ثلاث أدوات خشب مخروطة في الطقم.', 6, 3, false, false, 'assets/products/370.webp', 'https://aladawyshop.com/product/wooden-spoon-set/'),
  ('supplies', '334', 'طقم كاتشب وسط', 'Ketchup Dispenser Set, Medium', 'أدوات المطبخ', 35, 35, 'طقم', 'زجاجات ضغط لتقديم الصوص على المائدة.', 6, 3, false, false, 'assets/products/334.webp', 'https://aladawyshop.com/product/ketchup-dispenser-set/'),
  ('supplies', '409', 'زمزمية إليجانت', 'Elegant Water Bottle', 'أدوات المطبخ', 35, 35, 'قطعة', 'زمزمية معزولة بغطاء لولبي.', 6, 3, false, true, 'assets/products/409.webp', 'https://aladawyshop.com/product/water-bottle-elegant/'),
  ('supplies', '332', 'جوانتي مطبخ', 'Kitchen Gloves', 'أدوات المطبخ', 50, 50, 'قطعة', 'جوانتي مطاط مبطن للغسيل والتحضير.', 12, 6, false, false, 'assets/products/332.webp', 'https://aladawyshop.com/product/kitchen-gloves/'),
  ('supplies', '263', 'فوطة ماركات ألوان', 'Kitchen Towels, Assorted', 'العناية بالمنزل', 30, 30, 'قطعة', 'فوط قطن ماركات بألوان متنوعة.', 10, 5, false, false, 'assets/products/263.webp', 'https://aladawyshop.com/product/kitchen-towels/'),
  ('supplies', '272', 'مشبك خشب زان', 'Beech Clothespins', 'العناية بالمنزل', 30, 30, 'باكو', 'مشابك زان بزنبرك، باكو جاهز للرف.', 10, 5, false, false, 'assets/products/272.webp', 'https://aladawyshop.com/product/beech-clothespins/'),
  ('supplies', '235', 'مشبك بلاستيك', 'Plastic Clothespins', 'العناية بالمنزل', 17, 17, 'باكو', 'مشابك بلاستيك بزنبرك بألوان متنوعة.', 10, 5, false, false, 'assets/products/235.webp', 'https://aladawyshop.com/product/plastic-clothespins/'),
  ('supplies', '264', 'مشبك بطانية', 'Blanket Clips', 'العناية بالمنزل', 25, 25, 'باكو', 'مشابك كبيرة للبطاطين والغسيل الثقيل.', 10, 5, false, false, 'assets/products/264.webp', 'https://aladawyshop.com/product/blanket-clips/'),
  ('supplies', '444', 'شماعة بلاستيك لوكس', 'Plastic Hangers, Deluxe', 'العناية بالمنزل', 70, 70, 'باكو', 'شماعات مصبوبة بكتف مشكّل.', 10, 5, false, false, 'assets/products/444.webp', 'https://aladawyshop.com/product/plastic-hanger/'),
  ('supplies', '232', 'سلك مواعين استانلس', 'Stainless Steel Scourer', 'العناية بالمنزل', 6, 5.75, 'قطعة', 'سلك استانلس للحلل والصواني.', 12, 6, false, false, 'assets/products/232.webp', 'https://aladawyshop.com/product/steel-scourer/'),
  ('supplies', '325', 'شياطة سوداء', 'Black Scouring Pad', 'العناية بالمنزل', 60, 60, 'باكو', 'ليفة سوداء ثقيلة للاحتراق العنيد.', 12, 6, false, false, 'assets/products/325.webp', 'https://aladawyshop.com/product/black-scourer/'),
  ('supplies', '448', 'لبفة مغربي ألوان', 'Moroccan Loofah', 'العناية بالمنزل', 20, 20, 'قطعة', 'ليفة استحمام خشنة بألوان متنوعة.', 10, 5, false, true, 'assets/products/448.webp', 'https://aladawyshop.com/product/moroccan-loofah/'),
  ('supplies', '335', 'هراشة خشب', 'Wooden Scrubber', 'العناية بالمنزل', 20, 20, 'قطعة', 'فرشة تنظيف خشب بشعيرات قاسية.', 12, 6, false, false, 'assets/products/335.webp', 'https://aladawyshop.com/product/wooden-scrubber/'),
  ('supplies', '339', 'مضرب ذباب', 'Fly Swatter', 'العناية بالمنزل', 8, 8, 'قطعة', 'مضرب بلاستيك مرن، يُباع بالقطعة.', 12, 6, false, false, 'assets/products/339.webp', 'https://aladawyshop.com/product/fly-swatter/'),
  ('supplies', '312', 'نفتالين بالكيس', 'Naphthalene Balls', 'العناية بالمنزل', 40, 37, 'باكو', 'كرات نفتالين معبأة للتخزين ودواليب الملابس.', 12, 6, false, false, 'assets/products/312.webp', 'https://aladawyshop.com/product/naphthalene-balls/'),
  ('supplies', '262', 'معطر جو', 'Air Freshener', 'العناية بالمنزل', 65, 65, 'قطعة', 'معطر جو بخاخ بروائح متنوعة.', 12, 6, false, false, 'assets/products/262.webp', 'https://aladawyshop.com/product/air-freshener/')
;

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
