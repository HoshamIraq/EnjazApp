import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/domain/entities/organization.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة 13 — إدارة المؤسسات: إضافة، تعديل، تبديل السياق، إيقاف/تفعيل.
class OrganizationsPage extends ConsumerWidget {
  const OrganizationsPage({super.key});

  Future<void> _showForm(
    BuildContext context,
    WidgetRef ref, {
    Organization? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final formKey = GlobalKey<FormState>();
    String? errorText;
    var saving = false;

    await AppSheet.show<void>(
      context,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final colors = ctx.enjazColors;
            return Padding(
              padding: EdgeInsets.fromLTRB(
                EnjazSpacing.md,
                EnjazSpacing.sm,
                EnjazSpacing.md,
                MediaQuery.of(ctx).viewInsets.bottom + EnjazSpacing.lg,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      existing == null ? 'إضافة مؤسسة جديدة' : 'تعديل المؤسسة',
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                    const SizedBox(height: EnjazSpacing.md),
                    TextFormField(
                      controller: nameCtrl,
                      maxLength: 120,
                      decoration: const InputDecoration(
                        labelText: 'اسم المؤسسة *',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'يرجى إدخال اسم المؤسسة.'
                          : null,
                    ),
                    const SizedBox(height: EnjazSpacing.sm),
                    TextFormField(
                      controller: descCtrl,
                      maxLines: 2,
                      maxLength: 300,
                      decoration: const InputDecoration(
                        labelText: 'الوصف (اختياري)',
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: EnjazSpacing.xs),
                      Text(
                        errorText!,
                        style: Theme.of(
                          ctx,
                        ).textTheme.bodySmall?.copyWith(color: colors.danger),
                      ),
                    ],
                    const SizedBox(height: EnjazSpacing.md),
                    PrimaryButton(
                      label: existing == null ? 'حفظ المؤسسة' : 'حفظ التعديل',
                      isLoading: saving,
                      onPressed: () async {
                        if (!(formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        setModalState(() {
                          saving = true;
                          errorText = null;
                        });
                        final notifier = ref.read(
                          organizationContextProvider.notifier,
                        );
                        final res = existing == null
                            ? await notifier.createOrganization(
                                name: nameCtrl.text,
                                description: descCtrl.text,
                              )
                            : await notifier.updateOrganization(
                                id: existing.id,
                                name: nameCtrl.text,
                                description: descCtrl.text,
                              );
                        if (!ctx.mounted) return;
                        res.when(
                          success: (_) => Navigator.of(ctx).pop(),
                          failure: (f) => setModalState(() {
                            saving = false;
                            errorText = f.message;
                          }),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    nameCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _toggleActive(
    BuildContext context,
    WidgetRef ref,
    Organization org,
  ) async {
    if (org.isActive) {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'إيقاف المؤسسة',
        message:
            'سيتم حفظ جميع المهام والتاريخ المرتبط بهذه المؤسسة، لكن لن يمكن إضافة مهام جديدة لها حتى إعادة تفعيلها.',
        confirmLabel: 'إيقاف',
        isDestructive: true,
      );
      if (!confirmed || !context.mounted) return;
    }

    final res = await ref
        .read(organizationContextProvider.notifier)
        .setOrganizationActive(id: org.id, isActive: !org.isActive);
    if (!context.mounted) return;
    res.when(
      success: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              org.isActive
                  ? 'تم إيقاف المؤسسة مع حفظ التاريخ.'
                  : 'تم تفعيل المؤسسة.',
            ),
          ),
        );
      },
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('المؤسسات'),
        actions: [
          IconAction(
            icon: Icons.add_business_rounded,
            tooltip: 'إضافة مؤسسة',
            color: colors.primary,
            onPressed: () => _showForm(context, ref),
          ),
        ],
      ),
      body: SafeArea(
        child: stateAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(EnjazSpacing.pagePadding),
            child: Column(
              children: [
                LoadingSkeleton(height: 84),
                SizedBox(height: EnjazSpacing.sm),
                LoadingSkeleton(height: 84),
              ],
            ),
          ),
          error: (e, _) => ErrorState(
            message: e.toString(),
            onRetry: () =>
                ref.read(organizationContextProvider.notifier).refresh(),
          ),
          data: (ctx) {
            if (ctx.organizations.isEmpty) {
              return EmptyState(
                icon: Icons.business_outlined,
                title: 'لا توجد مؤسسات',
                description: 'أضف أول مؤسسة لبدء توثيق أعمالك ومهامك.',
                actionLabel: 'إضافة مؤسسة',
                onAction: () => _showForm(context, ref),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
              itemCount: ctx.organizations.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: EnjazSpacing.sm),
              itemBuilder: (context, index) {
                final org = ctx.organizations[index];
                final isCurrent = org.id == ctx.currentOrganizationId;
                return AppCard(
                  borderColor: isCurrent ? colors.primary : colors.border,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              org.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          if (isCurrent)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: EnjazSpacing.sm,
                                vertical: EnjazSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: colors.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(
                                  EnjazRadius.pill,
                                ),
                              ),
                              child: Text(
                                'الحالية',
                                style: Theme.of(context).textTheme.labelMedium
                                    ?.copyWith(color: colors.primary),
                              ),
                            )
                          else if (!org.isActive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: EnjazSpacing.sm,
                                vertical: EnjazSpacing.xxs,
                              ),
                              decoration: BoxDecoration(
                                color: colors.muted.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(
                                  EnjazRadius.pill,
                                ),
                              ),
                              child: Text(
                                'موقوفة',
                                style: Theme.of(context).textTheme.labelMedium,
                              ),
                            ),
                        ],
                      ),
                      if (org.description != null) ...[
                        const SizedBox(height: EnjazSpacing.xxs),
                        Text(
                          org.description!,
                          style: Theme.of(
                            context,
                          ).textTheme.bodySmall?.copyWith(color: colors.muted),
                        ),
                      ],
                      const SizedBox(height: EnjazSpacing.sm),
                      Row(
                        children: [
                          Icon(
                            Icons.task_alt_rounded,
                            size: 16,
                            color: colors.muted,
                          ),
                          const SizedBox(width: EnjazSpacing.xxs),
                          Text(
                            '${org.taskCount} مهمة',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const Spacer(),
                          if (org.isActive && !isCurrent)
                            TextButton(
                              onPressed: () => ref
                                  .read(organizationContextProvider.notifier)
                                  .switchOrganization(org.id),
                              child: const Text('تعيين كحالية'),
                            ),
                          IconAction(
                            icon: Icons.edit_outlined,
                            tooltip: 'تعديل المؤسسة',
                            onPressed: () =>
                                _showForm(context, ref, existing: org),
                          ),
                          IconAction(
                            icon: org.isActive
                                ? Icons.pause_circle_outline_rounded
                                : Icons.play_circle_outline_rounded,
                            tooltip: org.isActive ? 'إيقاف' : 'تفعيل',
                            color: org.isActive
                                ? colors.warning
                                : colors.success,
                            onPressed: () => _toggleActive(context, ref, org),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
