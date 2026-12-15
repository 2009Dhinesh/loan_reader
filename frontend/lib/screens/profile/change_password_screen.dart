import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/snackbar.dart';
import '../../utils/validators.dart';
import '../../widgets/ai_notes.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_next.text != _confirm.text) {
      setState(() => _error = 'The new passwords do not match.');
      return;
    }
    if (_next.text == _current.text) {
      setState(() => _error = 'Your new password must be different from the current one.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AppSession>().api.changePassword(
            current: _current.text,
            next: _next.text,
          );
      if (!mounted) return;
      showAppSnack(context, 'Password changed successfully.', isSuccess: true);
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.fieldErrors.isEmpty
            ? error.message
            : '${error.message} ${error.fieldErrors.join(' ')}');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not change your password. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'Change Password',
      subtitle: 'Protect your claim data',
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
          children: [
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.security_rounded, size: 19, color: AppColors.cyan),
                      SizedBox(width: 8),
                      Text(
                        'Password requirements',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final rule in const [
                    'At least 8 characters',
                    'One uppercase and one lowercase letter',
                    'At least one number',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline_rounded, size: 14, color: AppColors.success),
                          const SizedBox(width: 7),
                          Text(
                            rule,
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_error != null) ...[
              InfoBanner(message: _error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
              const SizedBox(height: 14),
            ],
            AppTextField(
              controller: _current,
              label: 'Current password',
              icon: Icons.lock_outline_rounded,
              obscure: true,
              textInputAction: TextInputAction.next,
              validator: (value) => AppValidators.required(value, 'Current password'),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _next,
              label: 'New password',
              icon: Icons.lock_reset_rounded,
              obscure: true,
              textInputAction: TextInputAction.next,
              validator: AppValidators.password,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _confirm,
              label: 'Confirm new password',
              icon: Icons.verified_user_outlined,
              obscure: true,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              validator: (value) {
                if (value == null || value.isEmpty) return 'Please confirm your new password';
                if (value != _next.text) return 'Passwords do not match';
                return null;
              },
            ),
            const SizedBox(height: 24),
            GradientButton(
              label: 'Update password',
              icon: Icons.lock_rounded,
              loading: _saving,
              onPressed: _saving ? null : _submit,
            ),
            const SizedBox(height: 12),
            const AdvisoryText(
              text: 'Changing your password does not sign out other sessions immediately in this demo.',
            ),
          ],
        ),
      ),
    );
  }
}
