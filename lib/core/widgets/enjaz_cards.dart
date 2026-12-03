import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:flutter/material.dart';

/// بطاقة موحدة بظل خفيف في الفاتح وحدود واضحة في الداكن.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(EnjazSpacing.md),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.radius = EnjazRadius.card,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = backgroundColor ?? colors.surface;

    final content = Padding(padding: padding, child: child);

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? colors.border),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: colors.cardShadow,
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: onTap == null
          ? content
          : Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(radius),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(radius),
                child: content,
              ),
            ),
    );
  }
}

/// بطاقة مؤشر رقمي للوحة الرئيسية والإحصاءات (شبكة Bento 2×2).
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.accentColor,
    this.subtitle,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color accentColor;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = accentColor.withValues(alpha: isDark ? 0.16 : 0.10);

    return Semantics(
      button: onTap != null,
      label: '$label: $value',
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(EnjazSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(EnjazRadius.field),
                  ),
                  child: Icon(icon, color: accentColor, size: 22),
                ),
                const Spacer(),
                if (onTap != null)
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.muted,
                    size: 20,
                  ),
              ],
            ),
            const SizedBox(height: EnjazSpacing.sm),
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(color: colors.text),
            ),
            const SizedBox(height: EnjazSpacing.xxs),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: colors.muted),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: EnjazSpacing.xxs),
              Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// ترويسة قسم مع خيار "عرض الكل" اختياري.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    return Row(
      children: [
        Expanded(
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: colors.primary,
              minimumSize: const Size(
                EnjazSpacing.minTouchTarget,
                EnjazSpacing.minTouchTarget,
              ),
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

/// شريط تقدم مرئي بنسبة مئوية مع دلالة نصية (لا ألوان وحدها).
class EnjazProgressBar extends StatelessWidget {
  const EnjazProgressBar({
    super.key,
    required this.progress,
    this.color,
    this.showLabel = true,
  });

  /// القيمة من 0 إلى 100.
  final int progress;
  final Color? color;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final clamped = progress.clamp(0, 100);
    final fillColor =
        color ?? (clamped == 100 ? colors.success : colors.primary);

    return Semantics(
      label: 'نسبة الإنجاز $clamped بالمئة',
      value: '$clamped%',
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(EnjazRadius.pill),
              child: LinearProgressIndicator(
                value: clamped / 100.0,
                minHeight: 8,
                backgroundColor: colors.border,
                valueColor: AlwaysStoppedAnimation<Color>(fillColor),
              ),
            ),
          ),
          if (showLabel) ...[
            const SizedBox(width: EnjazSpacing.xs),
            Text(
              '$clamped%',
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: fillColor),
            ),
          ],
        ],
      ),
    );
  }
}

/// شبكة 2×2 مرنة الارتفاع (تتمدد تلقائياً مع تكبير الخط حتى 200% دون قص أو overflow).
class BentoGrid extends StatelessWidget {
  const BentoGrid({
    super.key,
    required this.children,
    this.gap = EnjazSpacing.gridGap,
  });

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += 2) {
      final hasSecond = i + 1 < children.length;
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              SizedBox(width: gap),
              Expanded(
                child: hasSecond ? children[i + 1] : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
      if (i + 2 < children.length) {
        rows.add(SizedBox(height: gap));
      }
    }
    return Column(children: rows);
  }
}
