# تفعيل إرسال رمز البريد للعبة لُغز

التطبيق يرسل رمز الدخول عبر `signInWithOtp` ويتوقع أن يصل للمستخدم رمز رقمي يدخله داخل التطبيق. نجاح الكود وحده لا يفعّل خادم إرسال البريد في مشروع Supabase؛ هذه الخطوات مطلوبة مرة واحدة من لوحة المشروع.

## 1) إعداد إرسال البريد (SMTP)

1. افتح مشروع LUGHZ في Supabase Dashboard.
2. اذهب إلى **Authentication → SMTP Settings**.
3. فعّل **Enable Custom SMTP**.
4. أدخل بيانات مزود بريد يدعم SMTP مثل Resend أو Brevo أو SendGrid: المضيف، المنفذ، اسم المستخدم، كلمة المرور، واسم/عنوان المرسل.
5. استخدم نطاقًا موثقًا لدى مزود البريد، وأكمل سجلات SPF وDKIM التي يطلبها.
6. احفظ الإعدادات ثم اختبر الإرسال إلى بريد ليس ضمن فريق Supabase.

> خادم SMTP الافتراضي التجريبي من Supabase لا يرسل إلى جميع المستخدمين؛ قد يقبل فقط العناوين المصرح بها ضمن فريق المؤسسة. لذلك لا يصلح لإطلاق اللعبة للجمهور.

## 2) ضبط قالب الرمز الرقمي

اذهب إلى **Authentication → Email Templates**، وافتح القالبين التاليين:

- **Confirm signup**
- **Magic Link**

اجعل محتوى القالب يعرض المتغير `{{ .Token }}` بدل الاعتماد على `{{ .ConfirmationURL }}` فقط، لأن شاشة لُغز تطلب من اللاعب إدخال الرمز الرقمي داخل التطبيق.

مثال بسيط لمحتوى القالب:

```html
<h2>رمز التحقق من لُغز</h2>
<p>استخدم الرمز التالي لتسجيل الدخول أو إنشاء حسابك:</p>
<p style="font-size:28px;font-weight:bold;letter-spacing:6px">{{ .Token }}</p>
<p>لا تشارك هذا الرمز مع أي شخص.</p>
```

## 3) اختبار الإعداد

1. جرّب عنوان بريد غير مستخدم من قبل لإنشاء حساب.
2. تأكد من وصول رسالة تحتوي رمزًا رقميًا، وليس رابطًا فقط.
3. أدخل الرمز في التطبيق.
4. سجّل خروجًا ثم أعد الدخول بالبريد نفسه للتأكد من استعادة الحساب.
5. راجع سجل **Authentication → Logs** عند حدوث خطأ. التطبيق المحدّث يعرض الآن رد Supabase بدل الرسالة العامة السابقة.

## ملاحظات

- لا تضع كلمة مرور SMTP أو مفاتيح سرية داخل كود Flutter أو GitHub.
- لا يحتاج مسار OTP الرقمي إلى فتح رابط خارجي من الهاتف.
- الإشعارات الموجودة في هذا المشروع صندوق إشعارات داخل التطبيق؛ هذه الحزمة تضبط عداد غير المقروء والتنبيه الهادئ أثناء عمل التطبيق، ولا تضيف إشعارات دفع FCM عند إغلاق التطبيق. ذلك يحتاج إعداد Firebase/FCM وخدمة خلفية منفصلة.

## 4) إصلاح خطأ Google: Unacceptable audience in id_token

هذه الرسالة تعني أن رمز الهوية الذي أصدرته Google يحمل OAuth Client ID غير موجود ضمن المعرّفات المسموح بها في موفّر Google داخل Supabase. في إعدادات اللعبة الحالية يجب استخدام **Web application OAuth Client ID** كقيمة `GOOGLE_SERVER_CLIENT_ID`؛ لا تضع Android Client ID في هذا المتغير.

1. في Google Cloud Console افتح **APIs & Services → Credentials** وأنشئ/راجع OAuth Client من نوع **Web application**. احتفظ بالـ Client ID والـ Client Secret في مكان آمن.
2. أنشئ/راجع OAuth Client من نوع **Android** مع package name: `com.lughz.game`، وأضف بصمة SHA-1 لشهادة التوقيع التي تستخدمها نسخة Android الفعلية. نسخة Play App Signing قد تحتاج SHA-1 الخاصة بشهادة App signing من Play Console، بينما نسخة الرفع تحتاج SHA-1 لشهادة upload؛ أضف البصمات اللازمة بحسب النسخة التي تختبرها.
3. في Supabase افتح **Authentication → Sign In / Providers → Google**. فعّل Google، واجعل Web Client ID أول قيمة في قائمة Client IDs، ثم أضف Android Client ID بعده مفصولاً بفاصلة. ضع Client Secret الخاص بالـ Web Client في خانة السر.
4. في Google Cloud Console أضف عنوان **Callback URL** الذي يعرضه Supabase في إعدادات Google كـ Authorized redirect URI للـ Web OAuth Client. استخدم العنوان الظاهر في لوحة المشروع كما هو.
5. في مجموعة متغيرات البناء `LUGHZ` في Codemagic، وفي GitHub Environment `android-release`، اضبط `GOOGLE_SERVER_CLIENT_ID` على Web Client ID نفسه فقط. لا تضع Client Secret أو أي مفتاح سري داخل Flutter أو مستودع GitHub.
6. أعد بناء APK/AAB وجرّب تسجيل الدخول بحساب Google. إذا استمر الرفض، راجع Authentication → Logs وتأكد أن قيمة `aud` في الرمز تطابق أحد Client IDs المضافة.

**مهم:** هذا الإصلاح يتطلب حفظ قائمة Client IDs وClient Secret في إعداد موفّر Google داخل Supabase وبيانات الاعتماد في Google Cloud. لا يستطيع كود Flutter وحده تغيير إعدادات المزوّد من الخادم.
