# Travel AI Enterprise System
## علا للسفر والسياحة — مخطط التنفيذ

## 1. الحدود الأمنية
- المصادقة: جلسات قصيرة العمر عبر access token وrefresh token داخل HttpOnly Secure cookies.
- كلمات المرور: Argon2id، مع MFA إلزامي للمطور والمدير العام.
- الصلاحيات تُفرض في الخادم وقاعدة البيانات، وليس في React فقط.
- مفاتيح API لا تُعرض بعد حفظها؛ تُشفّر في التطبيق بـ AES-256-GCM، ويُخزّن المفتاح الرئيسي في Secret Manager/KMS خارج PostgreSQL.
- `key_fingerprint` يستخدم HMAC-SHA-256 لاكتشاف التكرار دون كشف المفتاح.
- كل عمليات الإدارة الحساسة تُسجّل في `audit_logs`.
- لا تُرسل بيانات العملاء أو مفاتيح API إلى سجلات التطبيق أو نماذج الذكاء الاصطناعي بلا تنقيح.

## 2. RBAC
| الدور | الصلاحيات الأساسية |
|---|---|
| developer | إدارة المستخدمين، المفاتيح، الإعدادات، السجلات، كل البيانات |
| general_manager | BI والتقارير، الموافقات التسويقية، متابعة الأداء، دون قراءة قيمة المفاتيح السرية |
| staff | الحجوزات، التعديلات، المرتجعات، المحادثات المحولة |

المستخدم الرئيسي: `mustafa.mohamed38@gmail.com`. استبدل قيمة `REPLACE_WITH_ARGON2ID_HASH` قبل الإنتاج.

## 3. واجهات الخادم المقترحة
- `POST /auth/login`, `POST /auth/refresh`, `POST /auth/logout`
- `GET /users`, `POST /users`, `PATCH /users/:id`, `POST /users/:id/suspend`
- `GET /api-keys`, `POST /api-keys`, `PATCH /api-keys/:id`, `POST /api-keys/:id/test`, `POST /api-keys/:id/rotate`
- `GET /conversations`, `GET /conversations/:id/messages`, `POST /conversations/:id/escalate`
- `GET /bookings`, `POST /bookings`, `PATCH /bookings/:id`
- `GET /reports/summary`, `GET /reports/:period`
- `POST /webhooks/whatsapp` مع التحقق من توقيع مزود WhatsApp قبل المعالجة.

## 4. التفعيل اللحظي للمفاتيح
1. تحفظ الخدمة المفتاح بعد التحقق والتشفير.
2. تكتب نسخة منقحة إلى Redis channel مثل `api_keys.changed`.
3. كل worker يعيد تحميل cache المحلي ويفك التشفير عند الحاجة فقط.
4. عند فشل الاختبار لا يصبح المفتاح active.
5. لا يلزم Restart، مع وجود TTL وإلغاء فوري للمفتاح المعطّل.

## 5. Multi-Agent / RAG
- WhatsApp Agent: يستقبل webhook، يسترجع سياق المحادثة، ثم يستدعي Travel Engine عند الحاجة، ويحوّل الحالات غير الآمنة إلى موظف.
- Smart Travel Agent: يستدعي موصلات GDS مع rate limiting وcircuit breakers، ولا يضمن سعراً قبل تأكيد الحجز.
- Marketing Agent: ينشئ مسودة فقط؛ النشر يحتاج اعتماد المدير العام.
- BI Agent: يقرأ views مجمعة لا جداول الأسرار، ويولد تقارير مع مصدر كل رقم.
- Qdrant/Pinecone: فهرسة سياسات الوكالة والباقات وشروط الأمتعة والتأشيرات. استخدم tenant metadata وعزل البيانات.

## 6. اللغات والواجهة
- العربية افتراضية مع `dir="rtl"`، والإنجليزية `dir="ltr"`.
- جميع النصوص عبر مفاتيح i18n، لا نصوص ثابتة داخل المكونات.
- التوقيت الافتراضي `Africa/Khartoum`، والعملات قابلة للتهيئة.
- التذييل الثابت في كل route ولوحة تحكم:
  **جميع الحقوق محفوظة لشركة علا للسفر والسياحة © 2026**

## 7. التشغيل المحلي
1. أنشئ PostgreSQL وRedis.
2. نفّذ `database/schema.sql` بعد إنشاء مستخدم التطبيق.
3. أضف أسرار KMS وJWT وموصلات WhatsApp/GDS إلى Secret Manager.
4. شغّل migrations في CI/CD، وليس من واجهة المستخدم.
5. اختبر: RLS، منع staff من المفاتيح، تدوير refresh tokens، توقيع webhook، وidempotency للرسائل.

> المخطط لا يدّعي أن الوكلاء أو GDS يعملون فعلياً قبل إضافة بيانات الاعتماد والعقود الرسمية ومراجعة الامتثال.
