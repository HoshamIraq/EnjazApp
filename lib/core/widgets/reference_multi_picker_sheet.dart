import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة 06 — منتقي البيانات المتعدد مع البحث وإضافة سجل جديد دون فقد المسودة (P02 / R12).
class ReferenceMultiPickerSheet extends ConsumerStatefulWidget {
  const ReferenceMultiPickerSheet({
    super.key,
    required this.type,
    required this.organizationId,
    required this.initialSelectedIds,
  });

  final ReferenceType type;
  final int organizationId;
  final List<int> initialSelectedIds;

  static Future<List<int>?> show(
    BuildContext context, {
    required ReferenceType type,
    required int organizationId,
    required List<int> initialSelectedIds,
  }) {
    return AppSheet.show<List<int>>(
      context,
      builder: (_) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.78,
        child: ReferenceMultiPickerSheet(
          type: type,
          organizationId: organizationId,
          initialSelectedIds: initialSelectedIds,
        ),
      ),
    );
  }

  @override
  ConsumerState<ReferenceMultiPickerSheet> createState() =>
      _ReferenceMultiPickerSheetState();
}

class _ReferenceMultiPickerSheetState
    extends ConsumerState<ReferenceMultiPickerSheet> {
  final _searchCtrl = TextEditingController();
  late final Set<int> _selectedIds;
  List<ReferenceItem> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.initialSelectedIds.toSet();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final repo = ref.read(referenceRepositoryProvider);

    final activeRes = await repo.list(
      type: widget.type,
      organizationId: widget.organizationId,
      isActive: true,
      searchQuery: _searchCtrl.text,
    );

    if (!mounted) return;
    await activeRes.when(
      success: (activeList) async {
        final activeIds = activeList.map((e) => e.id).toSet();
        final missingSelected = _selectedIds
            .where((id) => !activeIds.contains(id))
            .toList();

        var combined = List<ReferenceItem>.from(activeList);
        if (missingSelected.isNotEmpty && _searchCtrl.text.trim().isEmpty) {
          final histRes = await repo.listByIds(
            type: widget.type,
            ids: missingSelected,
          );
          if (histRes.isSuccess) {
            combined = [...histRes.dataOrNull!, ...combined];
          }
        }
        if (!mounted) return;
        setState(() {
          _items = combined;
          _loading = false;
        });
      },
      failure: (f) async {
        setState(() {
          _error = f.message;
          _loading = false;
        });
      },
    );
  }

  Future<void> _addInline() async {
    final created = await showDialog<ReferenceItem>(
      context: context,
      builder: (_) => _InlineAddReferenceDialog(
        type: widget.type,
        organizationId: widget.organizationId,
        initialName: _searchCtrl.text.trim(),
      ),
    );

    if (created != null && mounted) {
      setState(() => _selectedIds.add(created.id));
      _searchCtrl.clear();
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        EnjazSpacing.md,
        EnjazSpacing.sm,
        EnjazSpacing.md,
        EnjazSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'اختيار ${widget.type.pluralLabel}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton.icon(
                onPressed: _addInline,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('إضافة جديد'),
              ),
            ],
          ),
          const SizedBox(height: EnjazSpacing.xs),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => _load(),
            decoration: const InputDecoration(
              hintText: 'بحث...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: EnjazSpacing.sm),
          Expanded(
            child: _loading
                ? const Center(child: LoadingSkeleton(height: 52))
                : _error != null
                ? ErrorState(message: _error!, onRetry: _load)
                : _items.isEmpty
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'لا توجد نتائج',
                    description: 'يمكنك إضافة سجل جديد مباشرة.',
                    actionLabel: 'إضافة جديد',
                    onAction: _addInline,
                  )
                : ListView.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final selected = _selectedIds.contains(item.id);
                      return CheckboxListTile(
                        value: selected,
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: colors.primary,
                        title: Text(item.name),
                        subtitle: item.isActive
                            ? null
                            : Text(
                                'موقوف (ارتباط تاريخي)',
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(color: colors.warning),
                              ),
                        onChanged: (checked) {
                          setState(() {
                            if (checked == true) {
                              _selectedIds.add(item.id);
                            } else {
                              _selectedIds.remove(item.id);
                            }
                          });
                        },
                      );
                    },
                  ),
          ),
          const SizedBox(height: EnjazSpacing.sm),
          PrimaryButton(
            label: 'تأكيد (${_selectedIds.length})',
            onPressed: () => Navigator.of(context).pop(_selectedIds.toList()),
          ),
        ],
      ),
    );
  }
}

class _InlineAddReferenceDialog extends ConsumerStatefulWidget {
  const _InlineAddReferenceDialog({
    required this.type,
    required this.organizationId,
    required this.initialName,
  });

  final ReferenceType type;
  final int organizationId;
  final String initialName;

  @override
  ConsumerState<_InlineAddReferenceDialog> createState() =>
      _InlineAddReferenceDialogState();
}

class _InlineAddReferenceDialogState
    extends ConsumerState<_InlineAddReferenceDialog> {
  late final TextEditingController _nameCtrl;
  final _formKey = GlobalKey<FormState>();
  String? _errorText;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });
    final res = await ref
        .read(referenceRepositoryProvider)
        .create(
          type: widget.type,
          organizationId: widget.organizationId,
          name: _nameCtrl.text,
        );
    if (!mounted) return;
    res.when(
      success: (item) => Navigator.of(context).pop(item),
      failure: (f) => setState(() {
        _saving = false;
        _errorText = f.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    return AlertDialog(
      title: Text('إضافة ${widget.type.singularLabel} جديد'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameCtrl,
              maxLength: 120,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'الاسم *'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'يرجى إدخال الاسم.' : null,
            ),
            if (_errorText != null)
              Text(
                _errorText!,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: colors.danger),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: const Text('إضافة'),
        ),
      ],
    );
  }
}
