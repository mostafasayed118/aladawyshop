# Multi-Tenancy — `company_id` + RLS

> مسودة أوفلاين. قرار لو اتاخد غلط = إعادة بناء. يُعتمد قبل أول جدول في Shop App.

## 1. الشركات (الـ 10 الظاهرة)
من `MockData.companies` في السوبر آب: `studio, pack, print, supplies, marketing, bizdev, media, ai, it, production`.
- أول App مستقل = **Shop (supplies)** — `company_id='supplies'`.
- كل App يثبت `company_id` واحد في config ولا يقبل بيانات شركة أخرى.

## 2. القاعدة الذهبية
**كل جدول business يحتوي `company_id TEXT NOT NULL` — بدون استثناء.**
يشمل: products, quotes, quote_items, orders, qc_checks, media_tasks, sync_outbox.

جداول النظام فقط بدون `company_id`: المستخدمون، قائمة الشركات.

## 3. شكل الجداول (Supabase/Postgres)
```sql
-- مثال: quotes
company_id text not null references companies(id),
-- + فهرس إجباري:
create index quotes_company_idx on quotes(company_id);
```

- الـ Drift المحلي يطابق نفس الأعمدة + فلتر دائم `where company_id = currentCompany`.
- الـ App يبعت `X-Company-ID` مع كل طلب، والسيرفر يتجاهل أي `company_id` في الـ payload ويستخدم الهيدر + الـ JWT.
- فحص الـ `403` يتم في **طبقة الـ sync API** (مش PostgREST المباشر): التطبيق يكتب عبر الـ API بتوكن المستخدم نفسه (بدون `service_role`)، والـ RLS يبقى الحكم النهائي. كتابة مباشرة بـ `supabase_flutter` بدون المرور بالـ API ستتجاهل الهيدر.

## 4. RLS (قالبان لكل جدول — قراءة منفصلة عن كتابة)
```sql
alter table quotes enable row level security;

-- قراءة: كل أعضاء الشركة
create policy quotes_read on quotes
for select using (
  company_id in (select company_id from user_companies where user_id = auth.uid())
);

-- كتابة: admin/manager/worker فقط — viewer ممنوع يكتب
create policy quotes_write on quotes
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
```

> اعتمدنا على جدول `user_companies` فقط. لا نستخدم `current_setting('app.current_company')` — الـ Supabase client SDK لا يضبطها، فكانت سترجع NULL وتعطي إحساساً زائفاً بالأمان.

### عزل جدول العضويات نفسه (إلزامي — بدونها ينهار العزل)
```sql
alter table user_companies enable row level security;
-- المستخدم يشوف عضوياته فقط
create policy uc_read on user_companies
for select using (user_id = auth.uid());
-- ممنوع insert/update/delete من الـ App نهائياً (بدون سياسات = رفض).
-- منح العضويات من migrations / لوحة الإدارة فقط.

-- نفس المنطق: companies قراءة فقط للـ authenticated، وجدول المستخدمين مقفول.
alter table companies enable row level security;
create policy companies_read on companies for select using (auth.role() = 'authenticated');
```

- جدول الربط: `user_companies(user_id, company_id, role)` — roles: `admin | manager | worker | viewer`.
- السيرفر يرفض (`403`) أي `X-Company-ID` غير موجود في `user_companies` للمستخدم — بدون هذا الرفض الهيدر بلا قيمة فعلية.
- ممنوع `service_role` في الـ App — للـ migrations فقط.

## 5. ما الذي يمنع التسرب بين الشركات؟
1. فلتر إجباري في repository المحلي (`adawy_core`): أي query بدون `company_id` مرفوض في code review.
2. RLS على السيرفر هو الحكم النهائي — حتى لو الـ App بعت `company_id` غلط، السيرفر يرفض.
3. الـ Outbox يحمل `company_id` لكل عملية (انظر sync-design.md) — المزامنة لا تخلط شركات.

## 6. قرار "10 تطبيقات vs تطبيق واحد بفليفورز"
- تقنياً: Monorepo واحد + `company_id` ثابت لكل App = نفس الكود، براند/أيقونة/اسم مختلف (`flutter_launcher_icons` + `flutter_native_splash`).
- تجارياً: قرار نشر (10 قوائم في المتاجر vs Flavor واحد) يُحسم مع Adawy — المعمارية هنا تدعم الاتجاهين بدون إعادة بناء.

## 7. checklist الاعتماد
- [ ] كل جدول جديد يمر على سؤال: "فين `company_id`؟ + فين الـ RLS policy؟ + فين الـ index؟"
- [ ] اختبار عزل: مستخدم `supplies` لا يرى/يكتب `pack` — محلياً وعلى السيرفر.
- [ ] توثيق قاعدة الحوكمة في `AGENTS.md`: أي باكج في `adawy_core` يخدم ≥2 apps.
