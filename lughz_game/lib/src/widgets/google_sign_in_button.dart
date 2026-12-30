import 'package:flutter/material.dart';

/// White Google-style action used by the guest home and account screens.
class GoogleSignInButton extends StatelessWidget {
  const GoogleSignInButton({
    super.key,
    required this.onPressed,
    this.busy = false,
    this.compact = false,
  });

  final VoidCallback? onPressed;
  final bool busy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: busy ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: const Color(0xFFF8F9FA),
          foregroundColor: const Color(0xFF202124),
          disabledBackgroundColor: const Color(0xFFE7E9EC),
          side: const BorderSide(color: Color(0xFFDADCE0)),
          shape: const StadiumBorder(),
          minimumSize: Size(0, compact ? 46 : 52),
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 13 : 17,
            vertical: compact ? 8 : 10,
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              const SizedBox(
                width: 19,
                height: 19,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Color(0xFF4285F4),
                ),
              )
            else
              const _GoogleMark(),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                busy ? 'جارٍ الاتصال بحساب Google...' : 'تسجيل الدخول باستخدام Google',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 13 : 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF202124),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleMark extends StatelessWidget {
  const _GoogleMark();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 22,
      height: 22,
      child: Center(
        child: Text(
          'G',
          style: TextStyle(
            fontSize: 23,
            height: 1,
            fontWeight: FontWeight.w900,
            foreground: null,
            color: Color(0xFF4285F4),
          ),
        ),
      ),
    );
  }
}
