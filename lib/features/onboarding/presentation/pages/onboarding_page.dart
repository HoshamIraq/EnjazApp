import 'package:enjaz_app/app/router/app_routes.dart';
import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/widgets/enjaz_artwork.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_cards.dart';
import 'package:enjaz_app/features/organizations/presentation/providers/organization_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// شاشة 01 — بدء الاستخدام بتصميم عصري مطابق للمرجع البصري (رسم متجه + تدرج لافندر).
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  int _step = 0;
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descController = TextEditingController();
  bool _saving = false;
  String? _errorText;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _saveOrganization() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    final result = await ref
        .read(organizationContextProvider.notifier)
        .createOrganization(
          name: _nameController.text,
          description: _descController.text,
          switchToNew: true,
        );

    if (!mounted) return;
    result.when(
      success: (_) {
        setState(() {
          _saving = false;
          _step = 2;
        });
      },
      failure: (f) {
        setState(() {
          _saving = false;
          _errorText = f.message;
        });
      },
    );
  }

  Future<void> _finishOnboarding() async {
    await ref.read(organizationContextProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go(AppRoutes.dashboard);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isDark
                ? [const Color(0xFF1A1638), colors.bg]
                : [const Color(0xFFEDE7FF), colors.bg, Colors.white],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(EnjazSpacing.lg),
            child: Column(
              children: [
                Expanded(
                  child: switch (_step) {
                    0 => _buildWelcomeStep(context, colors),
                    1 => _buildOrganizationStep(context, colors),
                    _ => _buildNotificationsStep(context, colors),
                  },
                ),
                const SizedBox(height: EnjazSpacing.md),
                // مؤشر الخطوات النقطي (مثل شاشة البداية في المرجع)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(3, (i) {
                    final active = i == _step;
                    return AnimatedContainer(
                      duration: EnjazDurations.effective(
                        context,
                        EnjazDurations.fast,
                      ),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: active ? 22 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: active
                            ? colors.primary
                            : colors.primary.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(EnjazRadius.pill),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeStep(BuildContext context, EnjazColors colors) {
    return Column(
      children: [
        const Spacer(),
        const OnboardingHeroIllustration(size: 240),
        const SizedBox(height: EnjazSpacing.lg),
        Text(
          'إنجاز',
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
            color: colors.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: EnjazSpacing.xs),
        Text(
          'كل إنجاز يستحق التوثيق',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: EnjazSpacing.sm),
        Text(
          'كل ما تحتاجه لتوثيق إنجازاتك اليومية وتنظيم مهامك ومشاريعك وتقاريرك في مكان واحد — محلياً على جهازك دون حساب.',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: colors.muted),
        ),
        const Spacer(),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(EnjazRadius.pill),
            boxShadow: [
              BoxShadow(
                color: colors.primary.withValues(alpha: 0.32),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: PrimaryButton(
            label: 'ابدأ الآن',
            icon: Icons.arrow_back_rounded,
            onPressed: () => setState(() => _step = 1),
          ),
        ),
      ],
    );
  }

  Widget _buildOrganizationStep(BuildContext context, EnjazColors colors) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: EnjazSpacing.md),
          Text(
            'تعريف المؤسسة الأولى',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: EnjazSpacing.xs),
          Text(
            'تفصل المؤسسات بياناتك وجهاتك ومهامك لكل مكان عمل منعاً للخلط. يمكنك إضافة مؤسسات أخرى لاحقاً.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: colors.muted),
          ),
          const SizedBox(height: EnjazSpacing.xl),
          Expanded(
            child: SingleChildScrollView(
              child: AppCard(
                padding: const EdgeInsets.all(EnjazSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextFormField(
                      controller: _nameController,
                      maxLength: 120,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'اسم المؤسسة أو مكان العمل *',
                        hintText: 'مثال: إدارة المشاريع',
                        prefixIcon: Icon(Icons.apartment_rounded),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'يرجى إدخال اسم المؤسسة.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: EnjazSpacing.md),
                    TextFormField(
                      controller: _descController,
                      maxLines: 3,
                      maxLength: 300,
                      decoration: const InputDecoration(
                        labelText: 'وصف مختصر (اختياري)',
                        hintText: 'نبذة قصيرة عن نطاق العمل في هذه المؤسسة',
                        alignLabelWithHint: true,
                      ),
                    ),
                    if (_errorText != null) ...[
                      const SizedBox(height: EnjazSpacing.sm),
                      Text(
                        _errorText!,
                        style: Theme.of(
                          context,
                        ).textTheme.bodyMedium?.copyWith(color: colors.danger),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: EnjazSpacing.md),
          PrimaryButton(
            label: 'حفظ والمتابعة',
            isLoading: _saving,
            onPressed: _saveOrganization,
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationsStep(BuildContext context, EnjazColors colors) {
    return Column(
      children: [
        const Spacer(),
        Container(
          width: 96,
          height: 96,
          decoration: BoxDecoration(
            gradient: colors.heroGradient,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: colors.primary.withValues(alpha: 0.30),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(
            Icons.notifications_active_rounded,
            size: 46,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: EnjazSpacing.xl),
        Text(
          'تفعيل التنبيهات والتذكيرات',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: EnjazSpacing.sm),
        Text(
          'يستخدم إنجاز الإشعارات المحلية لتذكيرك بالمهام المستقبلية والملخصات اليومية في مواعيدها. لن نطلب أذونات الكاميرا أو الميكروفون إلا عند استخدامك لها فعلياً.',
          textAlign: TextAlign.center,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: colors.muted),
        ),
        const Spacer(),
        PrimaryButton(
          label: 'البدء باستخدام إنجاز',
          onPressed: _finishOnboarding,
        ),
        const SizedBox(height: EnjazSpacing.sm),
        SecondaryButton(label: 'ليس الآن', onPressed: _finishOnboarding),
      ],
    );
  }
}
