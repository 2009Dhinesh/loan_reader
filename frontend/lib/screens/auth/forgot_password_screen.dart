import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/snackbar.dart';
import '../../utils/validators.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/premium_scaffold.dart';
import 'reset_password_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _loading = false;
  String? _resetToken;
  String? _note;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final data = await context.read<AppSession>().api.forgotPassword(_email.text.trim());
      setState(() {
        _resetToken = data['reset_token']?.toString();
        _note = data['demo_note']?.toString();
      });
      if (mounted) {
        showAppSnack(
          context,
          _resetToken == null
              ? 'If this email exists, reset instructions have been generated.'
              : 'Reset token generated. Continue to reset your password.',
          isSuccess: true,
        );
      }
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not start password reset.', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _goToReset() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ResetPasswordScreen(initialToken: _resetToken),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'Forgot Password',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.primarySoft,
                  ),
                  child: const Icon(Icons.lock_reset_rounded, size: 46, color: AppColors.primary),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Recover your account',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text(
                'Enter the email linked to your account. We will generate a verification token to reset your password.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 26),
              GlassCard(
                child: Column(
                  children: [
                    AppTextField(
                      controller: _email,
                      label: 'Email address',
                      hint: 'you@example.com',
                      icon: Icons.alternate_email_rounded,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      validator: AppValidators.email,
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 18),
                    GradientButton(
                      label: 'Generate Reset Token',
                      icon: Icons.email_outlined,
                      loading: _loading,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
              if (_resetToken != null) ...[
                const SizedBox(height: 20),
                GlassCard(
                  borderColor: AppColors.success.withValues(alpha: 0.4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.check_circle_rounded, color: AppColors.success, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Reset token generated',
                            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.success),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SelectableText(
                        _resetToken!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (_note != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          _note!,
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted, height: 1.4),
                        ),
                      ],
                      const SizedBox(height: 16),
                      GradientButton(
                        label: 'Continue to Reset',
                        icon: Icons.arrow_forward_rounded,
                        onPressed: _goToReset,
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
