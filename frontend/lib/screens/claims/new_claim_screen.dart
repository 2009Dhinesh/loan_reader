import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../models/claim.dart';
import '../../models/vehicle.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/snackbar.dart';
import '../../utils/validators.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class NewClaimScreen extends StatefulWidget {
  const NewClaimScreen({super.key});

  @override
  State<NewClaimScreen> createState() => _NewClaimScreenState();
}

class _NewClaimScreenState extends State<NewClaimScreen> {
  final _vehicleForm = GlobalKey<FormState>();
  final _accidentForm = GlobalKey<FormState>();

  final _policy = TextEditingController();
  final _registration = TextEditingController();
  final _model = TextEditingController();
  final _location = TextEditingController();
  final _description = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();

  String _vehicleType = 'car';
  String _accidentType = 'collision';
  DateTime _accidentDate = DateTime.now();
  TimeOfDay _accidentTime = TimeOfDay.now();

  int _step = 0;
  bool _submitting = false;

  List<Vehicle> _vehicles = [];
  List<InsurancePolicy> _policies = [];
  bool _loadingAssets = true;

  @override
  void initState() {
    super.initState();
    _loadAssets();
  }

  Future<void> _loadAssets() async {
    final api = context.read<AppSession>().api;
    try {
      final results = await Future.wait([api.vehicles(), api.policies()]);
      if (!mounted) return;
      setState(() {
        _vehicles = results[0] as List<Vehicle>;
        _policies = results[1] as List<InsurancePolicy>;
        _loadingAssets = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingAssets = false);
    }
  }

  @override
  void dispose() {
    _policy.dispose();
    _registration.dispose();
    _model.dispose();
    _location.dispose();
    _description.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  void _applyVehicle(Vehicle vehicle) {
    setState(() => _fillVehicle(vehicle));
  }

  void _fillVehicle(Vehicle vehicle) {
    _registration.text = vehicle.registrationNumber;
    _model.text = vehicle.title;
    _vehicleType = AppConfig.vehicleTypes.contains(vehicle.vehicleType)
        ? vehicle.vehicleType
        : 'car';
    final linked = _policies
        .where((policy) => policy.vehicleId == vehicle.id)
        .toList();
    if (linked.isEmpty) return;
    final current = _policies
        .where((policy) => policy.policyNumber == _policy.text.trim())
        .toList();
    final active = linked
        .where((policy) => policy.status.toLowerCase() == 'active')
        .toList();
    if (current.isEmpty || current.first.vehicleId != vehicle.id) {
      _policy.text =
          (active.isNotEmpty ? active.first : linked.first).policyNumber;
    }
  }

  void _applyPolicy(InsurancePolicy policy) {
    setState(() {
      _policy.text = policy.policyNumber;
      if (policy.vehicleId != null) {
        final match = _vehicles.where((v) => v.id == policy.vehicleId);
        if (match.isNotEmpty) _fillVehicle(match.first);
      }
    });
  }

  bool _validateStep() {
    if (_step == 0) return _vehicleForm.currentState?.validate() ?? false;
    if (_step == 1) return _accidentForm.currentState?.validate() ?? false;
    return true;
  }

  void _next() {
    if (!_validateStep()) return;
    if (_step < 2) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  String _dateString(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  String _timeString(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _accidentDate,
      firstDate: DateTime(now.year - 6),
      lastDate: now,
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme
              .copyWith(primary: AppColors.electric),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _accidentDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _accidentTime,
    );
    if (picked != null) setState(() => _accidentTime = picked);
  }

  Future<void> _submit() async {
    if (!_validateStep()) return;
    FocusScope.of(context).unfocus();
    setState(() => _submitting = true);
    final payload = {
      'policy_number': _policy.text.trim(),
      'vehicle_registration': _registration.text.trim().toUpperCase(),
      'vehicle_model': _model.text.trim(),
      'vehicle_type': _vehicleType,
      'accident_date': _dateString(_accidentDate),
      'accident_time': _timeString(_accidentTime),
      'accident_location': _location.text.trim(),
      'accident_description': _description.text.trim(),
      'accident_type': _accidentType,
      'contact_phone': _phone.text.trim(),
      'contact_email': _email.text.trim(),
    };
    try {
      final claim = await context.read<AppSession>().api.createClaim(payload);
      if (!mounted) return;
      showAppSnack(
        context,
        'Claim ${claim.claimReference} submitted.',
        isSuccess: true,
      );
      Navigator.of(context).pop<Claim>(claim);
    } on ApiException catch (error) {
      if (!mounted) return;
      showAppSnack(context, error.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      showAppSnack(
        context,
        'Could not submit the claim. Please try again.',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: 'New Claim',
      subtitle: 'Step ${_step + 1} of 3 · ${_stepTitles[_step]}',
      body: Column(
        children: [
          _StepIndicator(current: _step, total: 3),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                child: _step == 0
                    ? _buildVehicleStep()
                    : _step == 1
                    ? _buildAccidentStep()
                    : _buildReviewStep(),
              ),
            ),
          ),
          _buildFooter(),
        ],
      ),
    );
  }

  static const _stepTitles = [
    'Vehicle & Policy',
    'Accident Details',
    'Review & Submit',
  ];

  Widget _buildVehicleStep() {
    return Form(
      key: _vehicleForm,
      child: Column(
        key: const ValueKey('vehicle'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_loadingAssets &&
              (_vehicles.isNotEmpty || _policies.isNotEmpty)) ...[
            GlassCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Quick fill from your garage',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  if (_vehicles.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _vehicles
                          .map(
                            (vehicle) => ActionChip(
                              avatar: const Icon(
                                Icons.directions_car_rounded,
                                size: 16,
                                color: AppColors.cyan,
                              ),
                              label: Text(vehicle.registrationNumber),
                              onPressed: () => _applyVehicle(vehicle),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  if (_policies.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Saved policies',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _policies
                          .map(
                            (policy) => ActionChip(
                              avatar: const Icon(
                                Icons.policy_rounded,
                                size: 16,
                                color: AppColors.purple,
                              ),
                              label: Text(policy.policyNumber),
                              onPressed: () => _applyPolicy(policy),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          GlassCard(
            child: Column(
              children: [
                AppTextField(
                  controller: _policy,
                  label: 'Policy number',
                  hint: 'e.g. POL-2026-MH-77881',
                  icon: Icons.policy_outlined,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next,
                  validator: AppValidators.policyNumber,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _registration,
                  label: 'Vehicle registration',
                  hint: 'e.g. MH12AB1234',
                  icon: Icons.pin_outlined,
                  textCapitalization: TextCapitalization.characters,
                  textInputAction: TextInputAction.next,
                  validator: AppValidators.registration,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _model,
                  label: 'Vehicle model',
                  hint: 'e.g. Hyundai Creta SX',
                  icon: Icons.directions_car_outlined,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.done,
                  validator: (value) =>
                      AppValidators.required(value, 'Vehicle model'),
                ),
                const SizedBox(height: 14),
                AppDropdown<String>(
                  label: 'Vehicle type',
                  value: _vehicleType,
                  icon: Icons.category_outlined,
                  items: AppConfig.vehicleTypes
                      .map(
                        (type) => DropdownMenuItem(
                          value: type,
                          child: Text(AppFormat.labelize(type)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _vehicleType = value ?? 'car'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const InfoBanner(
            message: 'If the policy number is not in our records, the claim can still be submitted and will be marked for manual verification.',
            icon: Icons.shield_outlined,
            color: AppColors.info,
          ),
        ],
      ),
    );
  }

  Widget _buildAccidentStep() {
    return Form(
      key: _accidentForm,
      child: Column(
        key: const ValueKey('accident'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GlassCard(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(16),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Accident date',
                            prefixIcon: Icon(
                              Icons.calendar_month_rounded,
                              size: 20,
                            ),
                          ),
                          child: Text(AppFormat.date(_accidentDate)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: _pickTime,
                        borderRadius: BorderRadius.circular(16),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Time',
                            prefixIcon: Icon(Icons.schedule_rounded, size: 20),
                          ),
                          child: Text(_accidentTime.format(context)),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AppDropdown<String>(
                  label: 'Accident type',
                  value: _accidentType,
                  icon: Icons.report_gmailerrorred_rounded,
                  items: AppConfig.accidentTypes
                      .map(
                        (type) => DropdownMenuItem(
                          value: type,
                          child: Text(AppFormat.labelize(type)),
                        ),
                      )
                      .toList(),
                  onChanged: (value) =>
                      setState(() => _accidentType = value ?? 'collision'),
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _location,
                  label: 'Accident location',
                  hint: 'Road, area, city',
                  icon: Icons.location_on_outlined,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  validator: (value) =>
                      AppValidators.required(value, 'Accident location'),
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _description,
                  label: 'What happened?',
                  hint: 'Describe the damage and circumstances in detail',
                  icon: Icons.notes_rounded,
                  maxLines: 5,
                  minLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  validator: AppValidators.description,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          GlassCard(
            child: Column(
              children: [
                AppTextField(
                  controller: _phone,
                  label: 'Contact phone',
                  hint: '+91 90000 00000',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  validator: AppValidators.phone,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _email,
                  label: 'Contact email',
                  hint: 'you@example.com',
                  icon: Icons.alternate_email_rounded,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.done,
                  validator: AppValidators.email,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewStep() {
    return Column(
      key: const ValueKey('review'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.fact_check_rounded,
                    color: AppColors.cyan,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Review your claim',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ],
              ),
              const Divider(height: 24),
              KvRow(label: 'Policy', value: _policy.text),
              KvRow(
                label: 'Registration',
                value: _registration.text.toUpperCase(),
              ),
              KvRow(
                label: 'Vehicle',
                value: '${_model.text} (${AppFormat.labelize(_vehicleType)})',
              ),
              KvRow(
                label: 'Accident date',
                value:
                    '${AppFormat.date(_accidentDate)} · ${_accidentTime.format(context)}',
              ),
              KvRow(label: 'Type', value: AppFormat.labelize(_accidentType)),
              KvRow(label: 'Location', value: _location.text),
              KvRow(
                label: 'Phone',
                value: _phone.text.isEmpty ? '—' : _phone.text,
              ),
              KvRow(
                label: 'Email',
                value: _email.text.isEmpty ? '—' : _email.text,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Description',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Text(
                _description.text,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const InfoBanner(
          message: 'After submitting you can upload documents and run the AI checks. AI outputs are decision support and are reviewed by a human officer.',
          icon: Icons.info_outline_rounded,
          color: AppColors.warning,
        ),
      ],
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: const BoxDecoration(
        color: Color(0xE6FFFFFF),
        border: Border(top: BorderSide(color: AppColors.outlineSoft)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_step > 0)
              Expanded(
                child: OutlinedButton(
                  onPressed: _submitting ? null : () => setState(() => _step--),
                  child: const Text('Back'),
                ),
              ),
            if (_step > 0) const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: GradientButton(
                label: _step == 2 ? 'Submit Claim' : 'Continue',
                icon: _step == 2
                    ? Icons.check_circle_rounded
                    : Icons.arrow_forward_rounded,
                loading: _submitting,
                onPressed: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.current, required this.total});

  final int current;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Row(
        children: List.generate(total, (index) {
          final active = index <= current;
          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: index == total - 1 ? 0 : 8),
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                gradient: active ? AppColors.primaryGradient : null,
                color: active ? null : AppColors.outlineSoft,
              ),
            ),
          );
        }),
      ),
    );
  }
}
