# OLLA Travel AI Enterprise System

واجهة ويب تفاعلية متجاوبة لوكالة علا للسفر والسياحة.

## التشغيل المحلي

افتح ملف `index.html` مباشرة في المتصفح، أو شغّل خادماً محلياً:

```bash
python3 -m http.server 4173
```

ثم افتح: `http://localhost:4173`

## حساب المطور التجريبي

- البريد: `mustafa.mohamed38@gmail.com`
- كلمة المرور: `mustafa@123`

> هذه بيانات Prototype فقط. قبل الإنتاج يجب نقل المصادقة إلى Backend واستخدام Argon2id وعدم تخزين كلمات المرور في المتصفح.

## رفع المشروع إلى GitHub من المتصفح

1. أنشئ مستودعاً جديداً على GitHub.
2. اختر **Add file → Upload files**.
3. فك ضغط هذا الملف، ثم ارفع الملفات والمجلد `database`.
4. اضغط **Commit changes**.

## النشر على GitHub Pages

1. من المستودع افتح **Settings → Pages**.
2. في **Build and deployment** اختر **Deploy from a branch**.
3. اختر `main` و`/ (root)` ثم **Save**.
4. سيظهر رابط الموقع خلال دقائق.

النسخة الحالية Frontend Prototype ببيانات تجريبية. ملف `database/schema.sql` جاهز للمرحلة التالية عند إضافة Backend وPostgreSQL.

جميع الحقوق محفوظة لشركة علا للسفر والسياحة © 2026
