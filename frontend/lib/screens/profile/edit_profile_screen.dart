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

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _state;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AppSession>().user;
    _name = TextEditingController(text: user?.fullName ?? '');
    _phone = TextEditingController(text: user?.phone ?? '');
    _address = TextEditingController(text: user?.address ?? '');
    _city = TextEditingController(text: user?.city ?? '');
    _state = TextEditingController(text: user?.state ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _city.dispose();
    _state.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<AppSession>().updateProfile({
        'full_name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'address': _address.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
      });
      if (!mounted) return;
      showAppSnack(context, 'Profile updated successfully.', isSuccess: true);
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.fieldErrors.isEmpty
            ? error.message
            : '${error.message} ${error.fieldErrors.join(' ')}');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not update your profile. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AppSession>().user;
    return PremiumScaffold(
      title: 'Edit Profile',
      subtitle: 'Keep your contact details current',
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
          children: [
            GlassCard(
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppColors.premiumGradient,
                    ),
                    child: Center(
                      child: Text(
                        user?.initials ?? 'CS',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.email ?? '—',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        const Text(
                          'Email is your sign-in ID and cannot be changed here.',
                          style: TextStyle(fontSize: 10.5, color: AppColors.textMuted, height: 1.35),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.lock_rounded, size: 17, color: AppColors.textMuted),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (_error != null) ...[
              InfoBanner(message: _error!, icon: Icons.error_outline_rounded, color: AppColors.danger),
              const SizedBox(height: 14),
            ],
            AppTextField(
              controller: _name,
              label: 'Full name',
              icon: Icons.person_outline_rounded,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: (value) => AppValidators.required(value, 'Full name'),
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _phone,
              label: 'Phone number',
              hint: '+91 98765 43210',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              validator: AppValidators.phone,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _address,
              label: 'Address',
              icon: Icons.home_outlined,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _city,
                    label: 'City',
                    icon: Icons.location_city_rounded,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    controller: _state,
                    label: 'State',
                    icon: Icons.map_outlined,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            GradientButton(
              label: 'Save changes',
              icon: Icons.save_rounded,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
            const SizedBox(height: 12),
            const AdvisoryText(
              text: 'Your contact details are used only to reach you about claims you submit.',
            ),
          ],
        ),
      ),
    );
  }
}
