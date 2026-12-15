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

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.initialToken});

  final String? initialToken;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _token;
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _token = TextEditingController(text: widget.initialToken ?? '');
  }

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await context.read<AppSession>().api.resetPassword(
            token: _token.text.trim(),
            newPassword: _password.text,
          );
      if (!mounted) return;
      showAppSnack(context, 'Password reset successfully. Please sign in.', isSuccess: true);
      Navigator.of(context).popUntil((route) => route.isFirst);
    } on ApiException catch (error) {
      if (mounted) showAppSnack(context, error.message, isError: true);
    } catch (_) {
      if (mounted) showAppSnack(context, 'Password reset failed. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'Reset Password',
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 8),
              const Icon(Icons.password_rounded, size: 48, color: AppColors.primary),
              const SizedBox(height: 18),
              const Text(
                'Choose a new password',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 22),
              GlassCard(
                child: Column(
                  children: [
                    AppTextField(
                      controller: _token,
                      label: 'Reset token',
                      hint: 'Paste the token you received',
                      icon: Icons.key_rounded,
                      maxLines: 3,
                      minLines: 1,
                      validator: (value) => AppValidators.required(value, 'Reset token'),
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _password,
                      label: 'New password',
                      hint: 'Min 8 chars, upper, lower & number',
                      icon: Icons.lock_outline_rounded,
                      obscure: true,
                      textInputAction: TextInputAction.next,
                      validator: AppValidators.password,
                    ),
                    const SizedBox(height: 14),
                    AppTextField(
                      controller: _confirm,
                      label: 'Confirm new password',
                      icon: Icons.lock_reset_rounded,
                      obscure: true,
                      textInputAction: TextInputAction.done,
                      validator: (value) => AppValidators.confirmPassword(value, _password.text),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 18),
                    GradientButton(
                      label: 'Reset Password',
                      icon: Icons.check_rounded,
                      loading: _loading,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
