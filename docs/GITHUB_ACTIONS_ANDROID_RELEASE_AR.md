# إعداد GitHub Actions لبناء LUGHZ Android

## 1) أنشئ Environment
افتح المستودع ثم:
Settings → Environments → New environment

اسم البيئة حرفياً:
`android-release`

## 2) أضف Environment secrets
داخل البيئة `android-release` أضف الأسرار التالية (كل اسم في Secret مستقل):

| Secret name | القيمة المطلوبة |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | ملف التوقيع JKS/keystore بعد تحويله إلى Base64 كسطر واحد |
| `ANDROID_KEYSTORE_PASSWORD` | كلمة مرور ملف keystore |
| `ANDROID_KEY_ALIAS` | Alias المفتاح الموجود داخل keystore |
| `ANDROID_KEY_PASSWORD` | كلمة مرور المفتاح |
| `SUPABASE_URL` | Project URL من مشروع Supabase المرتبط بالتطبيق |
| `SUPABASE_PUBLISHABLE_KEY` | مفتاح Publishable أو anon القديم للمشروع نفسه |
| `GOOGLE_SERVER_CLIENT_ID` | Google OAuth Web application client ID وينتهي بـ `.apps.googleusercontent.com` |

لا تضف `service_role` أو `sb_secret_` إلى التطبيق. لا ترفع ملف JKS/keystore إلى GitHub ولا ترسله في المحادثة.

## 3) تحويل ملف التوقيع إلى Base64

Windows PowerShell:
```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("C:\path\to\upload-keystore.jks")) | Set-Clipboard
```

macOS / Linux:
```bash
base64 -i upload-keystore.jks | tr -d '\n'
```

انسخ الناتج إلى قيمة `ANDROID_KEYSTORE_BASE64` فقط. لا تغيّر المفتاح إذا كان هو المفتاح المستخدم فعلاً لتحديث التطبيق المنشور على Google Play.

قبل إدخال القيم، تحقّق محلياً من alias والبصمة:
```bash
keytool -list -v -keystore upload-keystore.jks
```
لا ترسل كلمة المرور أو ملف المفتاح. قارن بصمة شهادة الرفع SHA-1/SHA-256 مع بيانات Play Console.

## 4) Supabase وGoogle
- Supabase: Project Settings → API للحصول على Project URL وPublishable key.
- Google: Google Cloud Console → APIs & Services → Credentials → OAuth 2.0 Client IDs، واختر Web application client ID.
- تأكد أن Google provider مفعّل في Supabase وأن Web client ID نفسه مضبوط في إعداداته.

## 5) الأيقونة الجديدة
ارفع ملف الأيقونة المربّع المرفق إلى:
`lughz_game/tool/branding/lughz_icon_blue_512.png`

بعدها ينشئ سكربت `tool/generate_android_launcher_icons.py` كل مقاسات Android launcher icon ويستبدل الأيقونة القديمة عند البناء.

## 6) تشغيل البناء
بعد دمج طلب الدمج إلى `main` وإضافة كل الأسرار، افتح:
Actions → LUGHZ Android Release → Run workflow

كما يبدأ البناء تلقائياً عند وصول تحديث إلى `main`.

## المخرجات
ينتج GitHub Actions ملفين موقّعين:
- `app-release.aab` للنشر على Google Play.
- `app-release.apk` للتثبيت والاختبار المباشر.

تُرفع الملفات في Actions → workflow run → Artifacts باسم `LUGHZ-Android-Release-<run number>`.

يستخدم الـ workflow إعداد Gradle الحالي `CM_KEYSTORE_*` دون إدخال أسرار التوقيع في المستودع. إذا كان أي Secret ناقصاً، يفشل البناء برسالة تحدد اسم السر المفقود ولا تطبع قيمته.
