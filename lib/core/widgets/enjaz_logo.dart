import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:flutter/material.dart';

/// شعار إنجاز الأصلي: علامة صح داخل مربع مستدير مع لمعة نجمة بسيطة.
class EnjazLogo extends StatelessWidget {
  const EnjazLogo({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    return Semantics(
      label: 'شعار تطبيق إنجاز',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.24),
          boxShadow: [
            BoxShadow(
              color: colors.primary.withValues(alpha: 0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(size * 0.24),
          child: Image.asset(
            'assets/icons/enjaz_icon_1024.png',
            width: size,
            height: size,
            fit: BoxFit.cover,
          ),
        ),
      ),
    );
  }
}
