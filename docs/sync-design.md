# Sync Design — Offline-First (Drift Local, Supabase Sync)

> مسودة أوفلاين — بدون كود. التنفيذ لما النت يرجع. الديمو الحالي مجمد ولا يمس.

## 1. المبدأ
- المصدر المحلي = Drift (SQLite). كل قراءة/كتابة من UI تروح للمحلي أولاً.
- Supabase = طبقة مزامنة فقط (Postgres + RLS). لا قراءة مباشرة من الشبكة في UI.
- ممنوع `workmanager` (يكسر بناء Windows — مثبت في `AGENTS.md`). المزامنة فورجراوند فقط.

## 2. جدول Outbox (واحد لكل App)
```sql
-- Drift table: sync_outbox
id TEXT PRIMARY KEY,              -- uuid v4 محلي
company_id TEXT NOT NULL,         -- انظر multitenancy.md
entity_type TEXT NOT NULL,        -- مثال: quote, qc_check, order_note
entity_id TEXT NOT NULL,          -- id السجل المحلي
operation TEXT NOT NULL,          -- create | update | delete
payload_json TEXT NOT NULL,       -- نسخة السجل وقت الكتابة
idempotency_key TEXT NOT NULL UNIQUE, -- uuid v4، يتبعت للسيرفر لمنع التكرار
status TEXT NOT NULL,             -- pending | syncing | failed | acked
retry_count INTEGER NOT NULL DEFAULT 0,
last_error TEXT,
created_at INTEGER NOT NULL,      -- epoch ms
updated_at INTEGER NOT NULL
```

- كل كتابة محلية ناجحة = صف outbox واحد `pending` في نفس الـ transaction.
- `idempotency_key` يتولد مرة واحدة مع الصف ولا يتغير أبداً مع الـ retry.

## 3. محفزات المزامنة (فورجراوند فقط)
1. فتح التطبيق (بعد اكتمال Auth).
2. تغير الاتصال من offline → online (عبر `connectivity_plus` مستقبلاً — حالياً مستمع يدوي).
3. Pull-to-refresh يدوي من المستخدم.
4. بعد أي كتابة محلية (debounce 2 ثانية لو أونلاين).

- عند كل فتح: أي صف `syncing` يرجع `pending` قبل أي مزامنة (recovery من crash — آمن لأن `idempotency_key` يمنع التكرار).

ممنوع: مزامنة في الخلفية، timers دورية، `workmanager`.

## 4. Push (محلي → سيرفر)
1. اختر أقدم N صف `pending` فقط (مثلاً 20) مرتبة بـ `created_at` — `failed` لا يُختار أبداً (نهائي حتى الـ retry اليدوي، §7).
2. علّمها `syncing` محلياً.
3. ابعتها واحدة واحدة عبر Dio مع هيدر `Idempotency-Key: <key>` + `X-Company-ID: <company_id>`.
4. السيرفر يخزن ويرجع `server_id + server_updated_at` — علّم الصف `acked` واحفظ الربط في جدول السجل.
5. أي فشل شبكة/5xx → رجّعها `pending/failed` + `retry_count+1` + `last_error`.

## 5. Pull (سيرفر → محلي)
- Master data (منتجات/أسعار/شركات): **السيرفر يكسب دائماً** — استبدال محلي كامل حسب `server_updated_at`.
- Transactional (quotes/QC كتبها نفس الجهاز): لا overwrite — الـ outbox هو المرجع حتى `acked`.
- تسجيلات قادمة من أجهزة أخرى داخل نفس الشركة: `upsert` بـ `server_id`، مع تخطي أي سجل عنده صف outbox لسه مش `acked` محلياً (المحلي أحدث).
- الحذف من السيرفر يصل كتسجيل `deleted_at` (soft delete) عبر نفس الـ pull — مفيش حذف فيزيائي من السيرفر، فالمحذوفات تظهر في الـ `since` طبيعي.
- Pull يكون بـ `?since=<last_pull_at>&company_id=<id>` مع ترقيم صفحات (`limit/offset` أو cursor) — 53 صنف اليوم قد تكون آلافاً غداً.
- `last_pull_at` يُحفظ في جدول `sync_meta` في Drift — ويُحدَّث في نفس transaction تطبيق الـ pull. ممنوع `shared_preferences` هنا (تتمسح وتنفصل عن الداتا).
```sql
-- Drift table: sync_meta
scope TEXT PRIMARY KEY,  -- مثال: quotes:supplies
last_pull_at INTEGER NOT NULL
```

## 6. تعارضات
- Master: last-write-wins حسب `server_updated_at`.
- Transactional: append-only — لا حذف/تعديل متعارض من جهازين لنفس السجل. أي تعديل = عملية `update` جديدة في Outbox.
- الحذف: soft delete (`deleted_at`) — ممنوع حذف فيزيائي قبل `acked`.

## 7. Retry
- Exponential backoff: 2s → 8s → 30s → 5min. بعد 10 محاولات → `failed` وتظهر للمستخدم مع زرار "إعادة المحاولة".
- لا retry تلقائي في الخلفية — فقط مع المحفزات الأربعة فوق.

## 8. UI المطلوب (Shop App أولاً)
- بانر offline/online + عداد `pending` ("3 عمليات بانتظار المزامنة").
- زرار "مزامنة الآن" + حالة آخر مزامنة ناجحة.
- كل النصوص عبر `context.str` (عربي/إنجليزي) — ممنوع هاردكود حسب `AGENTS.md`.

## 9. أمان
- التوكن في `flutter_secure_storage` فقط. الـ Outbox لا يحتوي توكنات أو كلمات سر.
- كل طلب مزامنة يحمل `company_id` ويخضع لـ RLS (انظر multitenancy.md).

## 10. checklist التنفيذ (لما النت يرجع)
- [ ] Drift tables + outbox في `adawy_core`.
- [ ] Dio retry/logging interceptors.
- [ ] شاشة حالة المزامنة + بانر الاتصال.
- [ ] اختبار: كتابة أوفلاين كاملة → إغلاق App → فتح أونلاين → كل الصفوف `acked` بدون تكرار (اختبار idempotency بإعادة نفس الـ key).
- [ ] اختبار crash: قتل التطبيق أثناء المزامنة (صفوف `syncing`) → فتح → ترجع `pending` وتكمل لـ `acked` بدون تكرار.
- [ ] قاعدة التثبيت: أي باكج ثبت أنه يكسر التوافق (أولهم `go_router`) يُثبَّت بالاسم بدون `^` في كل الـ workspace.
