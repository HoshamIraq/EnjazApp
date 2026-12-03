import 'package:enjaz_app/app/theme/enjaz_tokens.dart';
import 'package:enjaz_app/core/security/app_lock_service.dart';
import 'package:enjaz_app/core/widgets/enjaz_buttons.dart';
import 'package:enjaz_app/core/widgets/enjaz_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// شاشة 19 — شاشة القفل بـ PIN (تحمي الواجهة والروابط العميقة قبل إظهار أي محتوى — Q20/Q21).
class AppLockPage extends ConsumerStatefulWidget {
  const AppLockPage({super.key, required this.onUnlocked});

  final VoidCallback onUnlocked;

  @override
  ConsumerState<AppLockPage> createState() => _AppLockPageState();
}

class _AppLockPageState extends ConsumerState<AppLockPage> {
  final _pinCtrl = TextEditingController();
  String? _error;
  bool _verifying = false;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _verifying = true;
      _error = null;
    });
    final res = await ref.read(appLockServiceProvider).verifyPin(_pinCtrl.text);
    if (!mounted) return;
    res.when(
      success: (ok) {
        if (ok) {
          widget.onUnlocked();
        } else {
          _pinCtrl.clear();
          setState(() {
            _verifying = false;
            _error = 'رمز القفل غير صحيح. حاول مرة أخرى.';
          });
        }
      },
      failure: (f) {
        setState(() {
          _verifying = false;
          _error = f.message;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.enjazColors;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(EnjazSpacing.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const EnjazLogo(size: 72),
              const SizedBox(height: EnjazSpacing.lg),
              Text(
                'التطبيق مقفل',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: EnjazSpacing.xs),
              Text(
                'أدخل رمز القفل للمتابعة إلى بياناتك.',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: colors.muted),
              ),
              const SizedBox(height: EnjazSpacing.xl),
              TextField(
                controller: _pinCtrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(labelText: 'رمز القفل (PIN)'),
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: EnjazSpacing.xs),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: colors.danger),
                ),
              ],
              const SizedBox(height: EnjazSpacing.md),
              PrimaryButton(
                label: 'فتح القفل',
                isLoading: _verifying,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
