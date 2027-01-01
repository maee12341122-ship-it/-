import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CloudService {
  static const String _rawUrl = String.fromEnvironment('SUPABASE_URL');
  static const String _rawKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  /// Google Web OAuth client ID (not its secret). On Android this is the
  /// serverClientId used to mint an ID token accepted by Supabase Auth.
  static const String _googleServerClientId =
      String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
  static const String _googleIosClientId =
      String.fromEnvironment('GOOGLE_IOS_CLIENT_ID');
  static Future<void>? _googleInitialization;
  static bool _googleInitialized = false;

  static String get _url => _rawUrl.trim();
  static String get _key => _rawKey.trim();

  /// Only a public client key may be embedded in a Flutter application.
  /// New keys start with `sb_publishable_`; legacy anon keys are JWTs whose
  /// payload contains role=anon. Secret/service_role keys are rejected.
  static bool isSupportedPublicKey(String value) {
    final key = value.trim();
    if (key.isEmpty ||
        key.startsWith('sb_secret_') ||
        key.startsWith('service_role_')) {
      return false;
    }

    if (key.startsWith('sb_publishable_')) {
      return key.length > 'sb_publishable_'.length + 8;
    }

    final parts = key.split('.');
    if (parts.length != 3 || parts.any((part) => part.isEmpty)) {
      return false;
    }

    try {
      final payloadBytes = base64Url.decode(base64Url.normalize(parts[1]));
      final payload = jsonDecode(utf8.decode(payloadBytes));
      return payload is Map && payload['role'] == 'anon';
    } catch (_) {
      return false;
    }
  }

  static bool isValidProjectUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        uri.scheme.toLowerCase() == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
  }

  static bool get configured =>
      isValidProjectUrl(_url) && isSupportedPublicKey(_key);
  static bool get initialized => configured && _initialized;
  static bool _initialized = false;

  static String get configurationError {
    if (_url.isEmpty) {
      return 'رابط Supabase غير موجود في إعدادات البناء. راجع SUPABASE_URL داخل مجموعة LUGHZ في Codemagic.';
    }
    if (!isValidProjectUrl(_url)) {
      return 'رابط Supabase غير صحيح. استخدم Project URL الذي يبدأ بـ https من المشروع نفسه.';
    }
    if (_key.isEmpty) {
      return 'مفتاح Supabase غير موجود. أضف SUPABASE_PUBLISHABLE_KEY إلى مجموعة LUGHZ في Codemagic.';
    }
    if (_key.startsWith('sb_secret_') || _key.startsWith('service_role_')) {
      return 'هذا مفتاح سري غير مسموح داخل تطبيق الهاتف. استخدم Publishable key أو anon key العام فقط.';
    }
    if (!isSupportedPublicKey(_key)) {
      return 'صيغة مفتاح Supabase غير معروفة. استخدم sb_publishable_ أو مفتاح anon القديم من المشروع نفسه.';
    }
    return '';
  }

  static SupabaseClient? get client =>
      initialized ? Supabase.instance.client : null;
  static User? get currentUser => client?.auth.currentUser;

  /// Server-recognised administrator status; the server remains authoritative.
  static final ValueNotifier<bool> adminNotifier = ValueNotifier<bool>(false);
  static final ValueNotifier<String?> adminRoleNotifier = ValueNotifier<String?>(null);
  static String adminStatusMessage = 'لم يتم التحقق من صلاحية الإدارة بعد.';
  static final ValueNotifier<int> authRevisionNotifier = ValueNotifier<int>(0);
  static final ValueNotifier<int> progressRevisionNotifier = ValueNotifier<int>(0);
  static bool get isAdmin => adminNotifier.value;
  static bool get isOwner => adminRoleNotifier.value == 'owner';

  static Future<void> initialize() async {
    if (_initialized) return;
    if (!configured) throw StateError(configurationError);

    await Supabase.initialize(url: _url, publishableKey: _key);
    _initialized = true;
    client!.auth.onAuthStateChange.listen((state) {
      authRevisionNotifier.value++;
      if (state.session == null) {
        adminNotifier.value = false;
        adminRoleNotifier.value = null;
        adminStatusMessage = 'سجّل الدخول بالبريد الإلكتروني المعتمد للمشرف.';
      } else if (state.event == AuthChangeEvent.signedIn ||
          state.event == AuthChangeEvent.initialSession ||
          state.event == AuthChangeEvent.tokenRefreshed) {
        refreshAdminStatus();
      }
    });
  }

  /// Asks the server whether the current account is an administrator.
  /// Any failure simply means that the interface must not show admin tools.
  static Future<bool> refreshAdminStatus() async {
    final c = client;
    if (c == null) {
      adminNotifier.value = false;
      adminRoleNotifier.value = null;
      adminStatusMessage = configured
          ? 'تعذر تهيئة الاتصال بـ Supabase. تحقق من إعدادات الاتصال.'
          : configurationError;
      return false;
    }
    if (c.auth.currentUser == null) {
      adminNotifier.value = false;
      adminRoleNotifier.value = null;
      adminStatusMessage = 'سجّل الدخول أولاً بالبريد الإلكتروني الذي اعتمدته للمشرف.';
      return false;
    }
    try {
      final result = await c.rpc('claim_admin_access');
      final data = result is Map
          ? Map<String, dynamic>.from(result)
          : <String, dynamic>{};
      adminNotifier.value = data['is_admin'] == true;
      adminRoleNotifier.value = adminNotifier.value
          ? (data['role'] as String? ?? 'moderator')
          : null;
      if (adminNotifier.value) {
        adminStatusMessage = '';
      } else {
        final code = data['code']?.toString();
        adminStatusMessage = switch (code) {
          'not_signed_in' => 'انتهت جلسة الدخول. سجّل الدخول مجدداً.',
          _ => 'هذا البريد غير معتمد كمشرف أو لم يتم تأكيده بعد. '
              'تحقق من وجوده في private.admin_emails ومن تأكيد البريد في Supabase Auth.',
        };
      }
    } catch (error) {
      adminNotifier.value = false;
      adminRoleNotifier.value = null;
      final details = error.toString().toLowerCase();
      if (details.contains('claim_admin_access') || details.contains('pgrst202')) {
        adminStatusMessage = 'دالة التحقق من المشرف غير موجودة في قاعدة البيانات. '
            'راجع تطبيق ترحيلات 004 و012 ثم حدّث مخطط Supabase.';
      } else {
        adminStatusMessage = 'تعذر التحقق من صلاحية المشرف بسبب خطأ في اتصال قاعدة البيانات. '
            'تحقق من الاتصال وترحيلات الإدارة وسياسات قاعدة البيانات.';
      }
    }
    return adminNotifier.value;
  }

  static Future<void> _ensureGoogleInitialized() async {
    if (_googleInitialized) return;
    if (_googleServerClientId.trim().isEmpty) {
      throw StateError(
        'إعداد Google غير مكتمل: أضف GOOGLE_SERVER_CLIENT_ID إلى مجموعة LUGHZ في Codemagic.',
      );
    }

    _googleInitialization ??= GoogleSignIn.instance.initialize(
      clientId: _googleIosClientId.trim().isEmpty
          ? null
          : _googleIosClientId.trim(),
      serverClientId: _googleServerClientId.trim(),
    );

    try {
      await _googleInitialization;
      _googleInitialized = true;
    } catch (_) {
      _googleInitialization = null;
      rethrow;
    }
  }

  /// Uses the native Google account chooser on Android/iOS/macOS, then
  /// exchanges Google's ID/access tokens with Supabase Auth. Web and
  /// platforms without native authenticate support use Supabase OAuth.
  static Future<void> signInWithGoogle() async {
    final c = client;
    if (c == null) {
      throw StateError(
        configured ? 'تعذر تهيئة الاتصال السحابي.' : configurationError,
      );
    }

    final google = GoogleSignIn.instance;
    if (kIsWeb || !google.supportsAuthenticate()) {
      final launched = await c.auth.signInWithOAuth(OAuthProvider.google);
      if (!launched) {
        throw StateError('تعذر فتح صفحة تسجيل الدخول باستخدام Google.');
      }
      return;
    }

    await _ensureGoogleInitialized();
    final account = await google.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw StateError(
        'لم تُرجع Google رمز الهوية. تحقق من Web Client ID وإعداد SHA-1.',
      );
    }

    // Supabase's current Flutter reference requires both Google's ID
    // token and access token. Ask for the email scope silently first; only
    // show Google's scope-consent UI if the account has not granted it yet.
    const emailScopes = <String>['email'];
    final existingAuthorization =
        await account.authorizationClient.authorizationForScopes(emailScopes);
    final authorization = existingAuthorization ??
        await account.authorizationClient.authorizeScopes(emailScopes);
    final accessToken = authorization.accessToken.trim();
    if (accessToken.isEmpty) {
      throw StateError(
        'لم تُرجع Google رمز الوصول المطلوب. أعد المحاولة واسمح بالوصول إلى بريدك.',
      );
    }

    final response = await c.auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
      accessToken: accessToken,
    );
    if (response.session == null || c.auth.currentUser == null) {
      throw StateError(
        'أعادت Google رمز الهوية، لكن Supabase لم ينشئ جلسة دخول. تحقق من إعداد موفر Google ومعرّفات OAuth في Supabase.',
      );
    }
  }

  static String normalizeEmail(String email) => email.trim().toLowerCase();

  static bool isValidEmail(String email) => RegExp(
        r"^[A-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?(?:\.[A-Z0-9](?:[A-Z0-9-]{0,61}[A-Z0-9])?)+$",
        caseSensitive: false,
      ).hasMatch(normalizeEmail(email));

  static Future<void> sendEmailCode(String email, {bool shouldCreateUser = true}) async {
    final c = client;
    if (c == null) {
      throw StateError(
        configured
            ? 'تعذر تهيئة الاتصال السحابي.'
            : configurationError,
      );
    }
    final normalizedEmail = normalizeEmail(email);
    if (!isValidEmail(normalizedEmail)) {
      throw const FormatException('أدخل عنوان بريد إلكتروني صحيحاً.');
    }

    await c.auth.signInWithOtp(
      email: normalizedEmail,
      shouldCreateUser: shouldCreateUser,
    );
  }

  static Future<void> verifyEmailCode(String email, String token) async {
    final c = client;
    if (c == null) {
      throw StateError(configured ? 'تعذر تهيئة الاتصال السحابي.' : configurationError);
    }
    final normalizedEmail = normalizeEmail(email);
    final normalizedToken = token.trim();
    if (!isValidEmail(normalizedEmail)) {
      throw const FormatException('عنوان البريد الإلكتروني غير صحيح.');
    }
    if (!RegExp(r'^\d{6,8}$').hasMatch(normalizedToken)) {
      throw const FormatException('رمز التحقق يجب أن يتكون من 6 إلى 8 أرقام.');
    }

    await c.auth.verifyOTP(
      email: normalizedEmail,
      token: normalizedToken,
      type: OtpType.email,
    );
  }

  /// Converts errors into actionable Arabic messages while retaining the
  /// server detail. This distinguishes an invalid API key from SMTP failures.
  static String authErrorForUi(Object error) {
    final raw = error is AuthException ? error.message : error.toString();
    final message = raw.trim();
    final lower = message.toLowerCase();

    if (error is GoogleSignInException &&
        error.code == GoogleSignInExceptionCode.canceled) {
      return 'تم إلغاء تسجيل الدخول باستخدام Google.';
    }
    if (error is FormatException) return error.message;
    if (lower.contains('unacceptable audience') ||
        lower.contains('invalid audience')) {
      return 'رفض Supabase رمز Google لأن معرّف OAuth الموجود في رمز الهوية غير مضاف إلى قائمة Client IDs المسموح بها. افتح Authentication ثم Sign In / Providers ثم Google في Supabase، وضع Web OAuth Client ID نفسه المستخدم في GOOGLE_SERVER_CLIENT_ID أولاً، ثم أضف Android OAuth Client ID بعده مفصولاً بفاصلة. تأكد أن Client Secret يعود إلى Web Client ID نفسه، ثم أعد بناء التطبيق. التفاصيل: $message';
    }
    if (lower.contains('invalid api key') ||
        lower.contains('invalid apikey') ||
        lower.contains('bad api key')) {
      return 'مفتاح Supabase غير صالح أو لا يخص رابط المشروع الحالي. راجع SUPABASE_URL وSUPABASE_PUBLISHABLE_KEY في مجموعة LUGHZ، وتأكد أنهما من مشروع Supabase نفسه وأن المفتاح عام وليس secret أو service_role. أعد بناء التطبيق بعد التصحيح. التفاصيل: $message';
    }
    if (lower.contains('rate limit') || lower.contains('too many')) {
      return 'تم تجاوز عدد محاولات الإرسال. انتظر قليلاً ثم أعد المحاولة. ($message)';
    }
    if (lower.contains('smtp') ||
        lower.contains('error sending') ||
        lower.contains('email provider') ||
        lower.contains('sending confirmation')) {
      return 'خدمة البريد في Supabase رفضت الإرسال. بعد إصلاح المفتاح افحص إعداد SMTP وقالب البريد. التفاصيل: $message';
    }
    if (lower.contains('signup') && lower.contains('disabled')) {
      return 'إنشاء الحسابات بالبريد معطّل في إعدادات Supabase. التفاصيل: $message';
    }
    if (lower.contains('socket') ||
        lower.contains('network') ||
        lower.contains('timeout') ||
        lower.contains('connection')) {
      return 'تعذر الاتصال بخدمة Supabase. افحص الإنترنت وحاول مجدداً. التفاصيل: $message';
    }
    return 'رفضت خدمة Supabase العملية. التفاصيل: $message';
  }

  static Future<void> signOut() async {
    final c = client;
    if (_googleInitialized) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (error) {
        debugPrint('GOOGLE SIGN-OUT ERROR: $error');
      }
    }
    if (c != null) await c.auth.signOut();
    adminNotifier.value = false;
    adminRoleNotifier.value = null;
    authRevisionNotifier.value++;
  }
}
