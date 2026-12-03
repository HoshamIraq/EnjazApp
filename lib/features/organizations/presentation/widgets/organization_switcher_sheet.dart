import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/domain/entities/organization.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// ورقة سفلية لتبديل المؤسسة الفعالة مع التحقق من وجود مسودة غير محفوظة (Q28).
class OrganizationSwitcherSheet extends ConsumerWidget {
  const OrganizationSwitcherSheet({super.key});

  static Future<void> show(BuildContext context) {
    return AppSheet.show<void>(
      context,
      builder: (_) => const OrganizationSwitcherSheet(),
    );
  }

  Future<void> _select(
    BuildContext context,
    WidgetRef ref,
    Organization org,
    int? currentId,
  ) async {
    if (org.id == currentId) {
      Navigator.of(context).pop();
      return;
    }

    final hasDraft = ref.read(hasUnsavedDraftProvider);
    if (hasDraft) {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'تبديل المؤسسة',
        message:
            'لديك مسودة غير محفوظة تخص المؤسسة الحالية. هل تريد التبديل وتجاهل المسودة؟',
        confirmLabel: 'تبديل',
        isDestructive: true,
      );
      if (!confirmed || !context.mounted) return;
    }

    final res = await ref
        .read(organizationContextProvider.notifier)
        .switchOrganization(org.id);
    if (!context.mounted) return;
    res.when(
      success: (_) => Navigator.of(context).pop(),
      failure: (f) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(f.message)));
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.enjazColors;
    final stateAsync = ref.watch(organizationContextProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        EnjazSpacing.md,
        EnjazSpacing.sm,
        EnjazSpacing.md,
        EnjazSpacing.lg,
      ),
      child: stateAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(EnjazSpacing.lg),
          child: LoadingSkeleton(height: 56),
        ),
        error: (e, _) => ErrorState(
          message: e.toString(),
          onRetry: () =>
              ref.read(organizationContextProvider.notifier).refresh(),
        ),
        data: (ctx) {
          final active = ctx.activeOrganizations;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'اختر المؤسسة الفعالة',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: EnjazSpacing.sm),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: active.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: EnjazSpacing.xs),
                  itemBuilder: (context, index) {
                    final org = active[index];
                    final isCurrent = org.id == ctx.currentOrganizationId;
                    return AppCard(
                      onTap: () =>
                          _select(context, ref, org, ctx.currentOrganizationId),
                      borderColor: isCurrent ? colors.primary : colors.border,
                      padding: const EdgeInsets.symmetric(
                        horizontal: EnjazSpacing.md,
                        vertical: EnjazSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            isCurrent
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: isCurrent ? colors.primary : colors.muted,
                          ),
                          const SizedBox(width: EnjazSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  org.name,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                                Text(
                                  '${org.taskCount} مهمة',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (isCurrent)
                            Text(
                              'الحالية',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: colors.primary),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
