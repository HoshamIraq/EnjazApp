import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشات 14–17 الموحدة لإدارة الجهات، الكادر، التصنيفات، والمشاريع ضمن المؤسسة الحالية.
class ReferenceManagementPage extends ConsumerStatefulWidget {
  const ReferenceManagementPage({super.key, required this.type});

  final ReferenceType type;

  @override
  ConsumerState<ReferenceManagementPage> createState() =>
      _ReferenceManagementPageState();
}

class _ReferenceManagementPageState
    extends ConsumerState<ReferenceManagementPage> {
  final _searchCtrl = TextEditingController();
  bool? _activeFilter = true;
  List<ReferenceItem> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) {
      setState(() {
        _items = const [];
        _loading = false;
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    final res = await ref
        .read(referenceRepositoryProvider)
        .list(
          type: widget.type,
          organizationId: orgId,
          isActive: _activeFilter,
          searchQuery: _searchCtrl.text,
        );
    if (!mounted) return;
    res.when(
      success: (list) => setState(() {
        _items = list;
        _loading = false;
      }),
      failure: (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
    );
  }

  Future<void> _showForm({ReferenceItem? existing}) async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) return;

    List<ReferenceItem> beneficiaries = const [];
    if (widget.type == ReferenceType.project) {
      final bRes = await ref
          .read(referenceRepositoryProvider)
          .list(
            type: ReferenceType.beneficiary,
            organizationId: orgId,
            isActive: true,
          );
      beneficiaries = bRes.dataOrNull ?? const [];
    }
    if (!mounted) return;

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    int? selectedBeneficiaryId = existing?.beneficiaryId;
    final formKey = GlobalKey<FormState>();
    String? errorText;
    var saving = false;

    final saved = await AppSheet.show<bool>(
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
                      existing == null
                          ? 'إضافة ${widget.type.singularLabel}'
                          : 'تعديل ${widget.type.singularLabel}',
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                    const SizedBox(height: EnjazSpacing.md),
                    TextFormField(
                      controller: nameCtrl,
                      maxLength: 120,
                      decoration: InputDecoration(
                        labelText: 'الاسم *',
                        hintText: 'أدخل اسم ${widget.type.singularLabel}',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'يرجى إدخال الاسم.'
                          : null,
                    ),
                    if (widget.type == ReferenceType.project) ...[
                      const SizedBox(height: EnjazSpacing.sm),
                      DropdownButtonFormField<int?>(
                        initialValue:
                            beneficiaries.any(
                              (b) => b.id == selectedBeneficiaryId,
                            )
                            ? selectedBeneficiaryId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'الجهة المرتبطة (اختياري)',
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('بدون جهة (عام للمؤسسة)'),
                          ),
                          ...beneficiaries.map(
                            (b) => DropdownMenuItem<int?>(
                              value: b.id,
                              child: Text(b.name),
                            ),
                          ),
                        ],
                        onChanged: (v) =>
                            setModalState(() => selectedBeneficiaryId = v),
                      ),
                    ],
                    if (widget.type.supportsDescription) ...[
                      const SizedBox(height: EnjazSpacing.sm),
                      TextFormField(
                        controller: descCtrl,
                        maxLines: 2,
                        maxLength: 300,
                        decoration: const InputDecoration(
                          labelText: 'الوصف (اختياري)',
                        ),
                      ),
                    ],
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
                      label: existing == null ? 'حفظ' : 'حفظ التعديل',
                      isLoading: saving,
                      onPressed: () async {
                        if (!(formKey.currentState?.validate() ?? false)) {
                          return;
                        }
                        setModalState(() {
                          saving = true;
                          errorText = null;
                        });
                        final repo = ref.read(referenceRepositoryProvider);
                        final res = existing == null
                            ? await repo.create(
                                type: widget.type,
                                organizationId: orgId,
                                name: nameCtrl.text,
                                description: descCtrl.text,
                                beneficiaryId: selectedBeneficiaryId,
                              )
                            : await repo.update(
                                type: widget.type,
                                id: existing.id,
                                organizationId: orgId,
                                name: nameCtrl.text,
                                description: descCtrl.text,
                                beneficiaryId: selectedBeneficiaryId,
                              );
                        if (!ctx.mounted) return;
                        res.when(
                          success: (_) => Navigator.of(ctx).pop(true),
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
    if (saved == true) {
      await _load();
    }
  }

  Future<void> _toggleActive(ReferenceItem item) async {
    if (item.isActive) {
      final confirmed = await ConfirmDialog.show(
        context,
        title: 'إيقاف ${widget.type.singularLabel}',
        message:
            'سيبقى السجل ظاهراً في المهام والتقارير التاريخية، ولن يظهر للاختيار الجديد حتى إعادة تفعيله.',
        confirmLabel: 'إيقاف',
        isDestructive: true,
      );
      if (!confirmed || !mounted) return;
    }

    final res = await ref
        .read(referenceRepositoryProvider)
        .setActive(
          type: widget.type,
          id: item.id,
          organizationId: item.organizationId,
          isActive: !item.isActive,
        );
    if (!mounted) return;
    res.when(
      success: (_) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              item.isActive
                  ? 'تم الإيقاف مع الحفاظ على السجل التاريخي.'
                  : 'تمت إعادة التفعيل.',
            ),
          ),
        );
        _load();
      },
      failure: (f) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(f.message)));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    ref.listen(currentOrganizationIdProvider, (_, _) => _load());

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.type.pluralLabel),
        actions: [
          IconAction(
            icon: Icons.add_rounded,
            tooltip: 'إضافة ${widget.type.singularLabel}',
            color: colors.primary,
            onPressed: () => _showForm(),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                EnjazSpacing.pagePadding,
                EnjazSpacing.xs,
                EnjazSpacing.pagePadding,
                EnjazSpacing.xs,
              ),
              child: TextField(
                controller: _searchCtrl,
                onChanged: (_) => _load(),
                decoration: InputDecoration(
                  hintText: 'بحث في ${widget.type.pluralLabel}...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _searchCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear_rounded),
                          onPressed: () {
                            _searchCtrl.clear();
                            _load();
                          },
                        ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: EnjazSpacing.pagePadding,
                vertical: EnjazSpacing.xs,
              ),
              child: Row(
                children: [
                  EnjazFilterChip(
                    label: 'الفعّال',
                    selected: _activeFilter == true,
                    onSelected: (_) {
                      setState(() => _activeFilter = true);
                      _load();
                    },
                  ),
                  const SizedBox(width: EnjazSpacing.xs),
                  EnjazFilterChip(
                    label: 'الموقوف',
                    selected: _activeFilter == false,
                    onSelected: (_) {
                      setState(() => _activeFilter = false);
                      _load();
                    },
                  ),
                  const SizedBox(width: EnjazSpacing.xs),
                  EnjazFilterChip(
                    label: 'الكل',
                    selected: _activeFilter == null,
                    onSelected: (_) {
                      setState(() => _activeFilter = null);
                      _load();
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Padding(
                      padding: EdgeInsets.all(EnjazSpacing.pagePadding),
                      child: Column(
                        children: [
                          LoadingSkeleton(height: 64),
                          SizedBox(height: EnjazSpacing.sm),
                          LoadingSkeleton(height: 64),
                        ],
                      ),
                    )
                  : _error != null
                  ? ErrorState(message: _error!, onRetry: _load)
                  : _items.isEmpty
                  ? EmptyState(
                      icon: Icons.folder_open_outlined,
                      title: 'لا توجد عناصر',
                      description:
                          'أضف أول ${widget.type.singularLabel} للمؤسسة الحالية.',
                      actionLabel: 'إضافة ${widget.type.singularLabel}',
                      onAction: () => _showForm(),
                    )
                  : widget.type == ReferenceType.category
                  ? _CategoryBentoView(
                      items: _items,
                      onEdit: (item) => _showForm(existing: item),
                      onToggleActive: _toggleActive,
                      onAdd: () => _showForm(),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
                      itemCount: _items.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: EnjazSpacing.xs),
                      itemBuilder: (context, index) {
                        final item = _items[index];
                        return AppCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: EnjazSpacing.md,
                            vertical: EnjazSpacing.xs,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            item.name,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleSmall,
                                          ),
                                        ),
                                        if (!item.isActive) ...[
                                          const SizedBox(
                                            width: EnjazSpacing.xs,
                                          ),
                                          Text(
                                            '(موقوف)',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: colors.warning,
                                                ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (item.beneficiaryName != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 2),
                                        child: Row(
                                          children: [
                                            Icon(
                                              Icons.groups_outlined,
                                              size: 14,
                                              color: colors.primary,
                                            ),
                                            const SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                'الجهة: ${item.beneficiaryName!}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: colors.primary,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    if (item.description != null)
                                      Text(
                                        item.description!,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                              IconAction(
                                icon: Icons.edit_outlined,
                                tooltip: 'تعديل',
                                onPressed: () => _showForm(existing: item),
                              ),
                              IconAction(
                                icon: item.isActive
                                    ? Icons.pause_circle_outline_rounded
                                    : Icons.play_circle_outline_rounded,
                                tooltip: item.isActive ? 'إيقاف' : 'تفعيل',
                                color: item.isActive
                                    ? colors.warning
                                    : colors.success,
                                onPressed: () => _toggleActive(item),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// عرض بطاقات باستيل شبكية للتصنيفات (عمودان) مع زر إضافة متقطع مستوحى من المرجع 01.
class _CategoryBentoView extends StatelessWidget {
  const _CategoryBentoView({
    required this.items,
    required this.onEdit,
    required this.onToggleActive,
    required this.onAdd,
  });

  final List<ReferenceItem> items;
  final ValueChanged<ReferenceItem> onEdit;
  final ValueChanged<ReferenceItem> onToggleActive;
  final VoidCallback onAdd;

  static const List<(Color, IconData)> _palette = [
    (Color(0xFF0984E3), Icons.work_rounded),
    (Color(0xFFFF6B9D), Icons.person_rounded),
    (Color(0xFF00B894), Icons.school_rounded),
    (Color(0xFFF39C12), Icons.home_rounded),
    (Color(0xFF6C5CE7), Icons.layers_rounded),
    (Color(0xFF0EA5E9), Icons.label_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
      children: [
        BentoGrid(
          children: [
            for (var i = 0; i < items.length; i++)
              _CategoryPastelCard(
                item: items[i],
                accent: _palette[i % _palette.length].$1,
                icon: _palette[i % _palette.length].$2,
                onEdit: () => onEdit(items[i]),
                onToggleActive: () => onToggleActive(items[i]),
              ),
          ],
        ),
        const SizedBox(height: EnjazSpacing.md),
        InkWell(
          onTap: onAdd,
          borderRadius: BorderRadius.circular(EnjazRadius.card),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: EnjazSpacing.md),
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: isDark ? 0.10 : 0.05),
              borderRadius: BorderRadius.circular(EnjazRadius.card),
              border: Border.all(
                color: colors.primary.withValues(alpha: 0.40),
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add_rounded, color: colors.primary),
                const SizedBox(width: EnjazSpacing.xs),
                Text(
                  'إضافة تصنيف',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryPastelCard extends StatelessWidget {
  const _CategoryPastelCard({
    required this.item,
    required this.accent,
    required this.icon,
    required this.onEdit,
    required this.onToggleActive,
  });

  final ReferenceItem item;
  final Color accent;
  final IconData icon;
  final VoidCallback onEdit;
  final VoidCallback onToggleActive;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AppCard(
      onTap: onEdit,
      backgroundColor: accent.withValues(alpha: isDark ? 0.16 : 0.12),
      borderColor: accent.withValues(alpha: isDark ? 0.35 : 0.24),
      padding: const EdgeInsets.all(EnjazSpacing.md),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              InkWell(
                onTap: onToggleActive,
                borderRadius: BorderRadius.circular(EnjazRadius.pill),
                child: Icon(
                  item.isActive
                      ? Icons.pause_circle_outline_rounded
                      : Icons.play_circle_outline_rounded,
                  size: 18,
                  color: item.isActive ? colors.muted : colors.success,
                ),
              ),
            ],
          ),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: isDark ? 0.28 : 0.18),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: accent, size: 26),
          ),
          const SizedBox(height: EnjazSpacing.sm),
          Text(
            item.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          if (!item.isActive) ...[
            const SizedBox(height: 2),
            Text(
              'موقوف',
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: colors.warning),
            ),
          ],
        ],
      ),
    );
  }
}
