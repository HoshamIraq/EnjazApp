import 'dart:math' as math;

import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:flutter/material.dart';

/// رسوم متجهة أصلية عالية الدقة متوافقة مع الهوية البصرية لتطبيق إنجاز (الفاتح والداكن).

/// رسم شاشة البداية: لوحة مهام بنفسجية ثلاثية الأبعاد مع علامات صح خضراء وهدف وجرس ذهبي.
class OnboardingHeroIllustration extends StatelessWidget {
  const OnboardingHeroIllustration({super.key, this.size = 240});

  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'رسم توضيحي لتطبيق إنجاز',
      image: true,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _OnboardingIllustrationPainter(isDark: isDark),
        ),
      ),
    );
  }
}

class _OnboardingIllustrationPainter extends CustomPainter {
  _OnboardingIllustrationPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // هالة خلفية لافندر ناعمة
    final blobPaint = Paint()
      ..shader =
          RadialGradient(
            colors: [
              (isDark ? const Color(0xFF4C3599) : const Color(0xFFDCD3FF))
                  .withValues(alpha: 0.65),
              (isDark ? const Color(0xFF1D2036) : const Color(0xFFF6F5FC))
                  .withValues(alpha: 0.0),
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(w * 0.5, h * 0.52),
              radius: w * 0.48,
            ),
          );
    canvas.drawCircle(Offset(w * 0.5, h * 0.52), w * 0.48, blobPaint);

    // ورقة نبات خضراء خلفية يمين ويسار
    final leafPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF34D399), Color(0xFF059669)],
      ).createShader(Rect.fromLTWH(0, h * 0.3, w, h * 0.5));

    canvas.save();
    canvas.translate(w * 0.16, h * 0.62);
    canvas.rotate(-0.45);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w * 0.14, height: h * 0.32),
      leafPaint,
    );
    canvas.restore();

    canvas.save();
    canvas.translate(w * 0.78, h * 0.46);
    canvas.rotate(0.42);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w * 0.15, height: h * 0.34),
      leafPaint,
    );
    canvas.restore();

    // لوحة المهام البنفسجية المائلة قليلاً
    canvas.save();
    canvas.translate(w * 0.45, h * 0.52);
    canvas.rotate(-0.11);

    final boardRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w * 0.48, height: h * 0.58),
      Radius.circular(w * 0.06),
    );
    // ظل اللوحة
    canvas.drawRRect(
      boardRect.shift(Offset(0, h * 0.03)),
      Paint()
        ..color = const Color(0xFF3B1D9E).withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    // جسم اللوحة البنفسجي المتدرج
    canvas.drawRRect(
      boardRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7C4DFF), Color(0xFF4F2CE8)],
        ).createShader(boardRect.outerRect),
    );

    // الورقة البيضاء الداخلية
    final paperRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, h * 0.025),
        width: w * 0.40,
        height: h * 0.48,
      ),
      Radius.circular(w * 0.035),
    );
    canvas.drawRRect(paperRect, Paint()..color = Colors.white);

    // مشبك اللوحة العلوي
    final clipRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, -h * 0.27),
        width: w * 0.22,
        height: h * 0.09,
      ),
      Radius.circular(w * 0.03),
    );
    canvas.drawRRect(clipRect, Paint()..color = const Color(0xFF5B35E5));
    canvas.drawCircle(
      Offset(0, -h * 0.28),
      w * 0.025,
      Paint()..color = Colors.white,
    );

    // 3 صفوف مهام بعلامات صح خضراء
    for (var i = 0; i < 3; i++) {
      final y = -h * 0.11 + (i * h * 0.13);
      final checkBox = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(-w * 0.11, y),
          width: w * 0.085,
          height: w * 0.085,
        ),
        Radius.circular(w * 0.02),
      );
      canvas.drawRRect(checkBox, Paint()..color = const Color(0xFF10B981));

      final checkPath = Path()
        ..moveTo(-w * 0.135, y)
        ..lineTo(-w * 0.115, y + w * 0.022)
        ..lineTo(-w * 0.082, y - w * 0.022);
      canvas.drawPath(
        checkPath,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.015
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

      // سطر النص
      final lineRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(-w * 0.04, y - h * 0.014, w * 0.19, h * 0.028),
        Radius.circular(h * 0.014),
      );
      canvas.drawRRect(lineRect, Paint()..color = const Color(0xFFE2E8F0));
    }
    canvas.restore();

    // دائرة الهدف الحمراء/البيضاء أسفل اليمين
    final targetCenter = Offset(w * 0.72, h * 0.67);
    final r = w * 0.17;
    canvas.drawCircle(
      targetCenter.translate(0, 6),
      r,
      Paint()
        ..color = const Color(0xFFE11D48).withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawCircle(
      targetCenter,
      r,
      Paint()..color = const Color(0xFFF43F5E),
    );
    canvas.drawCircle(targetCenter, r * 0.72, Paint()..color = Colors.white);
    canvas.drawCircle(
      targetCenter,
      r * 0.45,
      Paint()..color = const Color(0xFFF43F5E),
    );
    canvas.drawCircle(targetCenter, r * 0.20, Paint()..color = Colors.white);

    // سهم الهدف
    final arrowPaint = Paint()
      ..color = const Color(0xFF2563EB)
      ..strokeWidth = w * 0.022
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(targetCenter, Offset(w * 0.87, h * 0.50), arrowPaint);

    // جرس ذهبي عائم أعلى اليمين
    final bellCenter = Offset(w * 0.78, h * 0.24);
    canvas.drawCircle(
      bellCenter,
      w * 0.08,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFDE047), Color(0xFFF59E0B)],
        ).createShader(Rect.fromCircle(center: bellCenter, radius: w * 0.08)),
    );
    canvas.drawCircle(
      bellCenter.translate(0, w * 0.075),
      w * 0.022,
      Paint()..color = const Color(0xFFD97706),
    );

    // نجوم ولمعات خفيفة
    _drawSparkle(
      canvas,
      Offset(w * 0.20, h * 0.25),
      w * 0.032,
      const Color(0xFF8B5CF6),
    );
    _drawSparkle(
      canvas,
      Offset(w * 0.86, h * 0.36),
      w * 0.024,
      const Color(0xFFEC4899),
    );
    _drawSparkle(
      canvas,
      Offset(w * 0.28, h * 0.82),
      w * 0.022,
      const Color(0xFFF59E0B),
    );
  }

  void _drawSparkle(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r);
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _OnboardingIllustrationPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// بانر الغروب والجبال المتدرج للوحة الرئيسية (مستوحى من الصورتين المرجعيتين).
class MountainSunsetBanner extends StatelessWidget {
  const MountainSunsetBanner({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(24)),
  });

  final Widget child;
  final BorderRadiusGeometry borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: borderRadius,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(painter: _MountainSunsetPainter(isDark: isDark)),
          ),
          child,
        ],
      ),
    );
  }
}

class _MountainSunsetPainter extends CustomPainter {
  _MountainSunsetPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // سماء متدرجة من البنفسجي الغني إلى الوردي الدافئ
    final skyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? const [Color(0xFF2E1A78), Color(0xFF4C289A), Color(0xFF7B3FA0)]
            : const [Color(0xFF5424DB), Color(0xFF7B3FE4), Color(0xFFD969B8)],
      ).createShader(rect);
    canvas.drawRect(rect, skyPaint);

    // شمس متوهجة في الأفق
    final sunCenter = Offset(size.width * 0.32, size.height * 0.66);
    final sunGlow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              const Color(0xFFFFE082).withValues(alpha: 0.95),
              const Color(0xFFFFB74D).withValues(alpha: 0.45),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(center: sunCenter, radius: size.height * 0.48),
          );
    canvas.drawCircle(sunCenter, size.height * 0.48, sunGlow);
    canvas.drawCircle(
      sunCenter,
      size.height * 0.18,
      Paint()..color = const Color(0xFFFFE57F),
    );

    // طبقة جبال بعيدة
    final farMtn = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.18,
        size.height * 0.44,
        size.width * 0.38,
        size.height * 0.68,
      )
      ..quadraticBezierTo(
        size.width * 0.62,
        size.height * 0.42,
        size.width * 0.84,
        size.height * 0.66,
      )
      ..lineTo(size.width, size.height * 0.56)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      farMtn,
      Paint()
        ..color = (isDark ? const Color(0xFF39218A) : const Color(0xFF6B3FD8))
            .withValues(alpha: 0.55),
    );

    // طبقة جبال قريبة
    final nearMtn = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.80)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.60,
        size.width * 0.52,
        size.height * 0.82,
      )
      ..quadraticBezierTo(
        size.width * 0.78,
        size.height * 0.58,
        size.width,
        size.height * 0.78,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      nearMtn,
      Paint()
        ..color = (isDark ? const Color(0xFF23165B) : const Color(0xFF4C22C4))
            .withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(covariant _MountainSunsetPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// بانر الجبال الهادئة والبحيرة لشاشة الإعدادات (مستوحى من صورة المرجع 01).
class SettingsLandscapeBanner extends StatelessWidget {
  const SettingsLandscapeBanner({super.key, this.height = 110});

  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _SettingsLandscapePainter(isDark: isDark)),
    );
  }
}

class _SettingsLandscapePainter extends CustomPainter {
  _SettingsLandscapePainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final sky = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? const [Color(0xFF26204A), Color(0xFF382B6B)]
            : const [Color(0xFFF6D5F7), Color(0xFFDDE4FF)],
      ).createShader(rect);
    canvas.drawRect(rect, sky);

    // جبال ناعمة
    final m1 = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.55)
      ..lineTo(size.width * 0.22, size.height * 0.24)
      ..lineTo(size.width * 0.48, size.height * 0.62)
      ..lineTo(size.width * 0.74, size.height * 0.30)
      ..lineTo(size.width, size.height * 0.54)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      m1,
      Paint()
        ..color = isDark ? const Color(0xFF473780) : const Color(0xFFB49BF2),
    );

    // بحيرة في الأسفل
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.72, size.width, size.height * 0.28),
      Paint()
        ..color = isDark ? const Color(0xFF1D4E7A) : const Color(0xFF0EA5A4),
    );

    // أشجار صنوبر على الجانبين
    final treeColor = isDark
        ? const Color(0xFF10375C)
        : const Color(0xFF0F766E);
    for (final xFrac in [0.05, 0.11, 0.16, 0.85, 0.91, 0.96]) {
      final cx = size.width * xFrac;
      final tree = Path()
        ..moveTo(cx, size.height * 0.44)
        ..lineTo(cx - 12, size.height * 0.82)
        ..lineTo(cx + 12, size.height * 0.82)
        ..close();
      canvas.drawPath(tree, Paint()..color = treeColor);
    }
  }

  @override
  bool shouldRepaint(covariant _SettingsLandscapePainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// مخطط خطي مساحي لتقدم المهام خلال آخر 7 أيام (مثل شاشة التقارير في المرجع).
class SevenDayTrendChart extends StatelessWidget {
  const SevenDayTrendChart({
    super.key,
    required this.labels,
    required this.values,
    this.height = 170,
  });

  final List<String> labels;
  final List<int> values;
  final double height;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _SevenDayTrendPainter(
          labels: labels,
          values: values,
          lineColor: colors.primary,
          gridColor: colors.border,
          labelColor: colors.muted,
        ),
      ),
    );
  }
}

class _SevenDayTrendPainter extends CustomPainter {
  _SevenDayTrendPainter({
    required this.labels,
    required this.values,
    required this.lineColor,
    required this.gridColor,
    required this.labelColor,
  });

  final List<String> labels;
  final List<int> values;
  final Color lineColor;
  final Color gridColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const leftPad = 28.0;
    const rightPad = 14.0;
    const topPad = 14.0;
    const bottomPad = 26.0;

    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;
    final maxVal = math.max(values.reduce(math.max), 4);

    // خطوط الشبكة الأفقية
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = topPad + (chartH * i / 3);
      canvas.drawLine(
        Offset(leftPad, y),
        Offset(size.width - rightPad, y),
        gridPaint,
      );
      final valLabel = (maxVal * (3 - i) / 3).round().toString();
      final tp = TextPainter(
        text: TextSpan(
          text: valLabel,
          style: TextStyle(color: labelColor, fontSize: 10),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(2, y - tp.height / 2));
    }

    // حساب النقاط
    final points = <Offset>[];
    final count = values.length;
    for (var i = 0; i < count; i++) {
      final x = count == 1
          ? leftPad + chartW / 2
          : leftPad + (chartW * i / (count - 1));
      final ratio = values[i] / maxVal;
      final y = topPad + chartH - (chartH * ratio);
      points.add(Offset(x, y));
    }

    // تعبئة التدرج أسفل الخط
    final areaPath = Path()
      ..moveTo(points.first.dx, topPad + chartH)
      ..lineTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      areaPath.lineTo(points[i].dx, points[i].dy);
    }
    areaPath
      ..lineTo(points.last.dx, topPad + chartH)
      ..close();

    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.34),
            lineColor.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH)),
    );

    // رسم الخط الرئيسي
    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      linePath.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..strokeJoin = StrokeJoin.round,
    );

    // النقاط وتسميات الأيام
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 4.5, Paint()..color = Colors.white);
      canvas.drawCircle(points[i], 3.2, Paint()..color = lineColor);

      if (i < labels.length) {
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: TextStyle(color: labelColor, fontSize: 10),
          ),
          textDirection: TextDirection.rtl,
        )..layout();
        tp.paint(
          canvas,
          Offset(points[i].dx - tp.width / 2, topPad + chartH + 6),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SevenDayTrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.lineColor != lineColor;
}
