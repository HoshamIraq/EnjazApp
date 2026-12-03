import 'dart:io';

import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/clock/app_clock.dart';
import 'package:enjaz_app/core/database/reference_repository.dart';
import 'package:enjaz_app/core/files/image_store.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/core/widgets/enjaz_chips.dart';
import 'package:enjaz_app/core/widgets/enjaz_states.dart';
import 'package:enjaz_app/core/widgets/reference_multi_picker_sheet.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:enjaz_app/features/reminders/data/repositories/reminder_repository.dart';
import 'package:enjaz_app/features/tasks/domain/entities/task_entity.dart';
import 'package:enjaz_app/features/tasks/presentation/providers/task_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

enum TaskFormMode { achievement, futureTask, edit }

/// خيارات حالة المهمة الموحدة عند الإضافة أو التعديل.
enum _TaskStatusChoice {
  completed('مكتمل', Icons.check_circle_rounded),
  inProgress('قيد العمل', Icons.timelapse_rounded),
  fresh('جديد', Icons.fiber_new_rounded),
  scheduled('مجدول / قادم', Icons.event_repeat_rounded);

  const _TaskStatusChoice(this.arabicLabel, this.icon);
  final String arabicLabel;
  final IconData icon;
}

/// شاشة موحدة لإضافة وتعديل المهام والإنجازات مع اختيار الحالة والتنبيه والمشروع المرتبط بالجهة.
class TaskFormPage extends ConsumerStatefulWidget {
  const TaskFormPage({
    super.key,
    this.mode = TaskFormMode.futureTask,
    this.existingTask,
  });

  final TaskFormMode mode;
  final TaskItem? existingTask;

  @override
  ConsumerState<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends ConsumerState<TaskFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _descCtrl = TextEditingController();
  final _imagePicker = ImagePicker();

  late String _taskDate;
  late _TaskStatusChoice _statusChoice;
  List<int> _beneficiaryIds = const [];
  List<int> _employeeIds = const [];
  List<ReferenceItem> _beneficiaryItems = const [];
  List<ReferenceItem> _employeeItems = const [];
  List<ReferenceItem> _categories = const [];
  List<ReferenceItem> _projects = const [];

  int? _categoryId;
  int? _projectId;
  TaskPriority _priority = TaskPriority.normal;
  int? _progress;
  bool _isPinned = false;

  // تنبيه اختياري للمهام غير المكتملة
  bool _addReminder = false;
  DateTime? _reminderDate;
  TimeOfDay? _reminderTime;

  String? _newLocalImagePath;
  String? _existingAttachmentPath;
  bool _removeExistingPhoto = false;

  bool _saving = false;
  bool _dirty = false;
  String? _errorText;

  bool get _isEdit => widget.mode == TaskFormMode.edit;
  bool get _isCompletedSelected => _statusChoice == _TaskStatusChoice.completed;

  /// المشاريع المتاحة بناءً على الجهات المختارة:
  /// عند اختيار جهة أو أكثر تظهر المشاريع المسندة لتلك الجهات بالإضافة للمشاريع العامة (بدون جهة).
  List<ReferenceItem> get _filteredProjects {
    if (_beneficiaryIds.isEmpty) return _projects;
    return _projects
        .where(
          (p) =>
              p.beneficiaryId == null ||
              _beneficiaryIds.contains(p.beneficiaryId),
        )
        .toList();
  }

  @override
  void initState() {
    super.initState();
    final clock = ref.read(appClockProvider);
    final todayStr = clock.todayLocalDate();
    final existing = widget.existingTask;
    if (existing != null) {
      _descCtrl.text = existing.description;
      _taskDate = existing.taskDate;
      _beneficiaryIds = existing.beneficiaries.map((b) => b.id).toList();
      _employeeIds = existing.employees.map((e) => e.id).toList();
      _beneficiaryItems = existing.beneficiaries;
      _employeeItems = existing.employees;
      _categoryId = existing.categoryId;
      _projectId = existing.projectId;
      _priority = existing.priority;
      _progress = existing.progress;
      _isPinned = existing.isPinned;
      _existingAttachmentPath = existing.attachment?.relativePath;
      _statusChoice = switch (existing.status) {
        TaskStatus.completed => _TaskStatusChoice.completed,
        TaskStatus.inProgress => _TaskStatusChoice.inProgress,
        TaskStatus.pending =>
          existing.taskDate.compareTo(todayStr) > 0
              ? _TaskStatusChoice.scheduled
              : _TaskStatusChoice.fresh,
        TaskStatus.cancelled => _TaskStatusChoice.fresh,
      };
    } else {
      _taskDate = todayStr;
      _statusChoice = widget.mode == TaskFormMode.achievement
          ? _TaskStatusChoice.completed
          : _TaskStatusChoice.fresh;
    }

    final nowLocal = DateTime.now().add(const Duration(hours: 1));
    _reminderDate = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    _reminderTime = TimeOfDay(hour: nowLocal.hour, minute: nowLocal.minute);

    _loadReferenceLists();
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) {
      _dirty = true;
      ref.read(hasUnsavedDraftProvider.notifier).state = true;
    }
  }

  Future<void> _loadReferenceLists() async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) return;
    final refRepo = ref.read(referenceRepositoryProvider);

    final cats = await refRepo.list(
      type: ReferenceType.category,
      organizationId: orgId,
      isActive: true,
    );
    final projs = await refRepo.list(
      type: ReferenceType.project,
      organizationId: orgId,
      isActive: true,
    );
    if (!mounted) return;
    setState(() {
      _categories = cats.dataOrNull ?? const [];
      _projects = projs.dataOrNull ?? const [];
    });
  }

  void _onStatusChoiceChanged(_TaskStatusChoice choice) {
    final todayStr = ref.read(appClockProvider).todayLocalDate();
    final today = AppClock.parseLocalDate(todayStr);

    setState(() {
      _statusChoice = choice;
      if (choice == _TaskStatusChoice.completed) {
        _addReminder = false;
        if (_taskDate.compareTo(todayStr) > 0) {
          _taskDate = todayStr;
        }
      } else if (choice == _TaskStatusChoice.scheduled) {
        if (_taskDate.compareTo(todayStr) <= 0) {
          final tomorrow = today.add(const Duration(days: 1));
          _taskDate = AppClock.formatLocalDate(tomorrow);
          _reminderDate = tomorrow;
        }
      }
      _markDirty();
    });
  }

  Future<void> _pickDate() async {
    final today = AppClock.parseLocalDate(
      ref.read(appClockProvider).todayLocalDate(),
    );
    final initial = AppClock.parseLocalDate(_taskDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: _isCompletedSelected && initial.isAfter(today)
          ? today
          : initial,
      firstDate: DateTime(2000),
      lastDate: _isCompletedSelected ? today : DateTime(2100),
      locale: const Locale('ar'),
    );
    if (picked != null && mounted) {
      setState(() {
        _taskDate = AppClock.formatLocalDate(picked);
        _markDirty();
      });
    }
  }

  Future<void> _pickReminderDate() async {
    final now = DateTime.now();
    final initial = _reminderDate ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime(now.year, now.month, now.day))
          ? now
          : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(2100),
      locale: const Locale('ar'),
    );
    if (picked != null && mounted) {
      setState(() {
        _reminderDate = picked;
        _markDirty();
      });
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _reminderTime ?? TimeOfDay.now(),
    );
    if (picked != null && mounted) {
      setState(() {
        _reminderTime = picked;
        _markDirty();
      });
    }
  }

  Future<void> _pickBeneficiaries() async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) return;
    final selected = await ReferenceMultiPickerSheet.show(
      context,
      type: ReferenceType.beneficiary,
      organizationId: orgId,
      initialSelectedIds: _beneficiaryIds,
    );
    if (selected == null || !mounted) return;
    final itemsRes = await ref
        .read(referenceRepositoryProvider)
        .listByIds(type: ReferenceType.beneficiary, ids: selected);
    if (!mounted) return;
    setState(() {
      _beneficiaryIds = selected;
      _beneficiaryItems = itemsRes.dataOrNull ?? const [];
      // إذا كان المشروع المختار سابقاً لا ينتمي للجهات الجديدة نعيد ضبطه إلى بدون مشروع
      if (_projectId != null &&
          !_filteredProjects.any((p) => p.id == _projectId)) {
        _projectId = null;
      }
      _errorText = null;
      _markDirty();
    });
  }

  Future<void> _pickEmployees() async {
    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) return;
    final selected = await ReferenceMultiPickerSheet.show(
      context,
      type: ReferenceType.employee,
      organizationId: orgId,
      initialSelectedIds: _employeeIds,
    );
    if (selected == null || !mounted) return;
    final itemsRes = await ref
        .read(referenceRepositoryProvider)
        .listByIds(type: ReferenceType.employee, ids: selected);
    if (!mounted) return;
    setState(() {
      _employeeIds = selected;
      _employeeItems = itemsRes.dataOrNull ?? const [];
      _markDirty();
    });
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final file = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
      if (file == null || !mounted) return;
      setState(() {
        _newLocalImagePath = file.path;
        _removeExistingPhoto = false;
        _markDirty();
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'تعذر الوصول إلى الكاميرا أو المعرض؛ يرجى التحقق من الصلاحيات.',
          ),
        ),
      );
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_beneficiaryIds.isEmpty) {
      setState(() => _errorText = 'يرجى اختيار جهة واحدة على الأقل.');
      return;
    }

    DateTime? reminderLocal;
    if (_addReminder && !_isCompletedSelected) {
      final d = _reminderDate;
      final t = _reminderTime;
      if (d == null || t == null) {
        setState(() => _errorText = 'يرجى تحديد تاريخ ووقت التنبيه.');
        return;
      }
      reminderLocal = DateTime(d.year, d.month, d.day, t.hour, t.minute);
      if (!reminderLocal.isAfter(DateTime.now())) {
        setState(() => _errorText = 'يرجى اختيار تاريخ ووقت مستقبلي للتنبيه.');
        return;
      }
    }

    final orgId = ref.read(currentOrganizationIdProvider);
    if (orgId == null) {
      setState(() => _errorText = 'يرجى تحديد مؤسسة فعالة أولاً.');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final repo = ref.read(taskRepositoryProvider);
    final res = _isEdit
        ? await repo.updateTask(
            UpdateTaskInput(
              taskId: widget.existingTask!.id,
              organizationId: orgId,
              description: _descCtrl.text,
              taskDate: _taskDate,
              beneficiaryIds: _beneficiaryIds,
              employeeIds: _employeeIds,
              categoryId: _categoryId,
              projectId: _projectId,
              priority: _priority,
              progress: _progress,
              isPinned: _isPinned,
            ),
          )
        : _isCompletedSelected
        ? await repo.createAchievement(
            CreateAchievementInput(
              organizationId: orgId,
              description: _descCtrl.text,
              taskDate: _taskDate,
              beneficiaryIds: _beneficiaryIds,
              employeeIds: _employeeIds,
              categoryId: _categoryId,
              projectId: _projectId,
              priority: _priority,
              isPinned: _isPinned,
            ),
          )
        : await repo.createFutureTask(
            CreateFutureTaskInput(
              organizationId: orgId,
              description: _descCtrl.text,
              taskDate: _taskDate,
              beneficiaryIds: _beneficiaryIds,
              employeeIds: _employeeIds,
              categoryId: _categoryId,
              projectId: _projectId,
              priority: _priority,
              progress: _progress,
              isPinned: _isPinned,
            ),
          );

    if (!mounted) return;
    await res.when(
      success: (savedTask) async {
        // تطبيق الحالة المختارة إذا كانت قيد العمل أو مكتملة بعد الإنشاء/التعديل
        final targetStatus = switch (_statusChoice) {
          _TaskStatusChoice.completed => TaskStatus.completed,
          _TaskStatusChoice.inProgress => TaskStatus.inProgress,
          _TaskStatusChoice.fresh ||
          _TaskStatusChoice.scheduled => TaskStatus.pending,
        };
        if (savedTask.status != targetStatus &&
            savedTask.status != TaskStatus.completed &&
            savedTask.status != TaskStatus.cancelled) {
          if (targetStatus == TaskStatus.completed) {
            await repo.completeTask(
              taskId: savedTask.id,
              organizationId: orgId,
            );
          } else {
            await repo.changeStatus(
              taskId: savedTask.id,
              organizationId: orgId,
              newStatus: targetStatus,
            );
          }
        }

        // حفظ التنبيه إن تم تفعيله للمهمة غير المكتملة
        if (reminderLocal != null && !_isCompletedSelected) {
          final remRes = await ref
              .read(reminderRepositoryProvider)
              .addReminder(
                taskId: savedTask.id,
                scheduledAtUtc: reminderLocal.toUtc(),
              );
          if (remRes.isFailure && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(remRes.failureOrNull!.message)),
            );
          }
        }

        final imageStore = ref.read(imageStoreProvider);
        if (_newLocalImagePath != null) {
          final imgRes = await imageStore.attachOrReplace(
            taskId: savedTask.id,
            sourcePath: _newLocalImagePath!,
          );
          if (imgRes.isFailure && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(imgRes.failureOrNull!.message)),
            );
          }
        } else if (_removeExistingPhoto) {
          await imageStore.removeAttachment(savedTask.id);
        }

        ref.read(hasUnsavedDraftProvider.notifier).state = false;
        ref.read(tasksRefreshTickProvider.notifier).state++;
        if (mounted) {
          Navigator.of(context).pop(savedTask);
        }
      },
      failure: (f) async {
        setState(() {
          _saving = false;
          _errorText = f.message;
        });
      },
    );
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final discard = await ConfirmDialog.show(
      context,
      title: 'تجاهل التغييرات؟',
      message: 'لديك بيانات لم تُحفظ بعد. هل تريد الرجوع دون حفظ؟',
      confirmLabel: 'تجاهل',
      isDestructive: true,
    );
    if (discard) {
      ref.read(hasUnsavedDraftProvider.notifier).state = false;
    }
    return discard;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canChooseStatus =
        !_isEdit ||
        (widget.existingTask?.status != TaskStatus.completed &&
            widget.existingTask?.status != TaskStatus.cancelled);
    final showProgressSlider = !_isCompletedSelected && canChooseStatus;
    final availableProjects = _filteredProjects;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard() && mounted) {
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(title: Text(_isEdit ? 'تعديل المهمة' : 'إضافة مهمة')),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
                    children: [
                      if (canChooseStatus) ...[
                        Text(
                          'حالة المهمة',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: EnjazSpacing.xs),
                        Wrap(
                          spacing: EnjazSpacing.xs,
                          runSpacing: EnjazSpacing.xs,
                          children: _TaskStatusChoice.values.map((choice) {
                            final selected = _statusChoice == choice;
                            final accent = switch (choice) {
                              _TaskStatusChoice.completed => colors.success,
                              _TaskStatusChoice.inProgress => colors.secondary,
                              _TaskStatusChoice.fresh => colors.primary,
                              _TaskStatusChoice.scheduled => colors.warning,
                            };
                            return ChoiceChip(
                              avatar: Icon(
                                choice.icon,
                                size: 18,
                                color: selected ? Colors.white : accent,
                              ),
                              label: Text(choice.arabicLabel),
                              selected: selected,
                              selectedColor: accent,
                              backgroundColor: accent.withValues(
                                alpha: isDark ? 0.16 : 0.10,
                              ),
                              labelStyle: TextStyle(
                                color: selected ? Colors.white : colors.text,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                              side: BorderSide(
                                color: selected
                                    ? accent
                                    : accent.withValues(alpha: 0.30),
                              ),
                              onSelected: (_) => _onStatusChoiceChanged(choice),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: EnjazSpacing.md),
                      ],
                      AppCard(
                        onTap: _pickDate,
                        child: Row(
                          children: [
                            Icon(
                              Icons.calendar_today_rounded,
                              color: colors.primary,
                            ),
                            const SizedBox(width: EnjazSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isCompletedSelected
                                        ? 'تاريخ الإنجاز'
                                        : _statusChoice ==
                                              _TaskStatusChoice.scheduled
                                        ? 'تاريخ الجدولة (الموعد القادم)'
                                        : 'تاريخ المهمة',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                  Text(
                                    _taskDate,
                                    textDirection: TextDirection.ltr,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.edit_calendar_rounded,
                              color: colors.muted,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: EnjazSpacing.md),
                      TextFormField(
                        controller: _descCtrl,
                        maxLines: 4,
                        maxLength: 5000,
                        onChanged: (_) => _markDirty(),
                        decoration: InputDecoration(
                          labelText: _isCompletedSelected
                              ? 'وصف الإنجاز *'
                              : 'وصف المهمة *',
                          hintText: 'اكتب تفاصيل العمل المنجز أو المطلوب...',
                          alignLabelWithHint: true,
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'يرجى إدخال الوصف.'
                            : null,
                      ),
                      const SizedBox(height: EnjazSpacing.md),
                      _MultiSelectFieldCard(
                        label: 'الجهات *',
                        emptyHint: 'اختر جهة واحدة على الأقل',
                        items: _beneficiaryItems,
                        icon: Icons.groups_rounded,
                        onTap: _pickBeneficiaries,
                      ),
                      const SizedBox(height: EnjazSpacing.sm),
                      if (availableProjects.isNotEmpty) ...[
                        DropdownButtonFormField<int?>(
                          key: ValueKey(
                            'proj_${_beneficiaryIds.join('_')}_$_projectId',
                          ),
                          initialValue:
                              availableProjects.any((p) => p.id == _projectId)
                              ? _projectId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'المشروع (اختياري)',
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('بدون مشروع'),
                            ),
                            ...availableProjects.map(
                              (p) => DropdownMenuItem<int?>(
                                value: p.id,
                                child: Text(
                                  p.beneficiaryName == null
                                      ? p.name
                                      : '${p.name} (${p.beneficiaryName})',
                                ),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() {
                            _projectId = v;
                            _markDirty();
                          }),
                        ),
                        const SizedBox(height: EnjazSpacing.sm),
                      ],
                      _MultiSelectFieldCard(
                        label: 'المنفذون / الكادر (اختياري)',
                        emptyHint: 'اختر المنفذين إن وجدوا',
                        items: _employeeItems,
                        icon: Icons.badge_outlined,
                        onTap: _pickEmployees,
                      ),
                      const SizedBox(height: EnjazSpacing.md),
                      if (_categories.isNotEmpty) ...[
                        DropdownButtonFormField<int?>(
                          initialValue:
                              _categories.any((c) => c.id == _categoryId)
                              ? _categoryId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'التصنيف (اختياري)',
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('بدون تصنيف'),
                            ),
                            ..._categories.map(
                              (c) => DropdownMenuItem<int?>(
                                value: c.id,
                                child: Text(c.name),
                              ),
                            ),
                          ],
                          onChanged: (v) => setState(() {
                            _categoryId = v;
                            _markDirty();
                          }),
                        ),
                        const SizedBox(height: EnjazSpacing.md),
                      ],
                      Text(
                        'الأولوية',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: EnjazSpacing.xs),
                      Wrap(
                        spacing: EnjazSpacing.xs,
                        runSpacing: EnjazSpacing.xs,
                        children: TaskPriority.values.map((p) {
                          return EnjazFilterChip(
                            label: p.arabicLabel,
                            selected: _priority == p,
                            onSelected: (_) => setState(() {
                              _priority = p;
                              _markDirty();
                            }),
                          );
                        }).toList(),
                      ),
                      if (showProgressSlider) ...[
                        const SizedBox(height: EnjazSpacing.md),
                        Row(
                          children: [
                            Text(
                              'نسبة الإنجاز (اختياري)',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const Spacer(),
                            Text(
                              _progress == null ? 'غير محددة' : '$_progress%',
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(color: colors.primary),
                            ),
                          ],
                        ),
                        Slider(
                          value: (_progress ?? 0).toDouble(),
                          min: 0,
                          max: 99,
                          divisions: 99,
                          onChanged: (v) => setState(() {
                            _progress = v.round();
                            _markDirty();
                          }),
                        ),
                        const SizedBox(height: EnjazSpacing.sm),
                        // بطاقة التنبيه الاختياري للمهام غير المكتملة
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                secondary: Icon(
                                  Icons.notifications_active_outlined,
                                  color: colors.warning,
                                ),
                                title: const Text('إضافة تنبيه لهذه المهمة'),
                                subtitle: const Text(
                                  'تحديد تاريخ ووقت التذكير',
                                ),
                                value: _addReminder,
                                activeThumbColor: colors.primary,
                                onChanged: (v) => setState(() {
                                  _addReminder = v;
                                  _markDirty();
                                }),
                              ),
                              if (_addReminder) ...[
                                const Divider(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _pickReminderDate,
                                        icon: const Icon(
                                          Icons.calendar_month_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          _reminderDate == null
                                              ? 'التاريخ'
                                              : AppClock.formatLocalDate(
                                                  _reminderDate!,
                                                ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: EnjazSpacing.xs),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _pickReminderTime,
                                        icon: const Icon(
                                          Icons.access_time_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          _reminderTime == null
                                              ? 'الوقت'
                                              : _reminderTime!.format(context),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: EnjazSpacing.md),
                      _buildPhotoSection(context, colors),
                      const SizedBox(height: EnjazSpacing.sm),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('تثبيت في الرئيسية'),
                        value: _isPinned,
                        activeThumbColor: colors.primary,
                        onChanged: (v) => setState(() {
                          _isPinned = v;
                          _markDirty();
                        }),
                      ),
                      if (_errorText != null) ...[
                        const SizedBox(height: EnjazSpacing.sm),
                        Text(
                          _errorText!,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: colors.danger),
                        ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(EnjazSpacing.pagePadding),
                  child: PrimaryButton(
                    label: _isEdit ? 'حفظ التعديلات' : 'حفظ',
                    isLoading: _saving,
                    onPressed: _save,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoSection(BuildContext context, EnjazColors colors) {
    final hasNew = _newLocalImagePath != null;
    final hasExisting =
        !_removeExistingPhoto && _existingAttachmentPath != null;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.image_outlined, color: colors.primary),
              const SizedBox(width: EnjazSpacing.xs),
              Text(
                'صورة مرفقة (اختياري — صورة واحدة)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: EnjazSpacing.sm),
          if (hasNew) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(EnjazRadius.field),
              child: Image.file(
                File(_newLocalImagePath!),
                height: 150,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: EnjazSpacing.xs),
          ] else if (hasExisting) ...[
            FutureBuilder<File>(
              future: ref
                  .read(imageStoreProvider)
                  .resolveFile(_existingAttachmentPath!),
              builder: (context, snap) {
                final f = snap.data;
                if (f == null || !f.existsSync()) {
                  return const Text('صورة محفوظة مسبقاً');
                }
                return ClipRRect(
                  borderRadius: BorderRadius.circular(EnjazRadius.field),
                  child: Image.file(
                    f,
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                );
              },
            ),
            const SizedBox(height: EnjazSpacing.xs),
          ],
          Wrap(
            spacing: EnjazSpacing.xs,
            children: [
              OutlinedButton.icon(
                onPressed: () => _pickPhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: Text(
                  hasNew || hasExisting ? 'استبدال من المعرض' : 'المعرض',
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _pickPhoto(ImageSource.camera),
                icon: const Icon(Icons.camera_alt_outlined, size: 18),
                label: const Text('الكاميرا'),
              ),
              if (hasNew || hasExisting)
                TextButton.icon(
                  onPressed: () => setState(() {
                    _newLocalImagePath = null;
                    _removeExistingPhoto = true;
                    _markDirty();
                  }),
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: colors.danger,
                  ),
                  label: Text('إزالة', style: TextStyle(color: colors.danger)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MultiSelectFieldCard extends StatelessWidget {
  const _MultiSelectFieldCard({
    required this.label,
    required this.emptyHint,
    required this.items,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String emptyHint;
  final List<ReferenceItem> items;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 20, color: colors.primary),
              const SizedBox(width: EnjazSpacing.xs),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.muted),
            ],
          ),
          const SizedBox(height: EnjazSpacing.xs),
          if (items.isEmpty)
            Text(
              emptyHint,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colors.muted),
            )
          else
            Wrap(
              spacing: EnjazSpacing.xs,
              runSpacing: EnjazSpacing.xs,
              children: items
                  .map(
                    (e) => Chip(
                      label: Text(e.isActive ? e.name : '${e.name} (موقوف)'),
                      visualDensity: VisualDensity.compact,
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }
}
