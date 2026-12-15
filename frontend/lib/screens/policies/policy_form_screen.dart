import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/vehicle.dart';
import '../../providers/app_session.dart';
import '../../services/api_exception.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../utils/snackbar.dart';
import '../../utils/validators.dart';
import '../../widgets/ai_notes.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/layout.dart';
import '../../widgets/premium_scaffold.dart';

class PolicyFormScreen extends StatefulWidget {
  const PolicyFormScreen({super.key, this.policy});

  final InsurancePolicy? policy;

  bool get isEditing => policy != null;

  @override
  State<PolicyFormScreen> createState() => _PolicyFormScreenState();
}

class _PolicyFormScreenState extends State<PolicyFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _number;
  late final TextEditingController _insurer;
  late final TextEditingController _coverage;

  DateTime? _start;
  DateTime? _end;
  int? _vehicleId;
  String _type = 'comprehensive';
  String _status = 'active';
  List<Vehicle> _vehicles = [];
  bool _loadingVehicles = true;
  bool _saving = false;
  String? _error;

  static const _types = {
    'comprehensive': 'Comprehensive',
    'third_party': 'Third party',
    'own_damage': 'Own damage',
  };

  static const _statuses = {
    'active': 'Active',
    'expired': 'Expired',
    'cancelled': 'Cancelled',
  };

  @override
  void initState() {
    super.initState();
    final policy = widget.policy;
    _number = TextEditingController(text: policy?.policyNumber ?? '');
    _insurer = TextEditingController(text: policy?.insurerName ?? '');
    _coverage = TextEditingController(
      text: policy?.coverageAmount == null ? '' : policy!.coverageAmount!.toStringAsFixed(0),
    );
    _start = policy?.startDate ?? DateTime.now();
    _end = policy?.endDate ?? DateTime.now().add(const Duration(days: 365));
    _vehicleId = policy?.vehicleId;
    _type = _types.containsKey(policy?.policyType) ? policy!.policyType! : 'comprehensive';
    _status = _statuses.containsKey(policy?.status) ? policy!.status : 'active';
    _loadVehicles();
  }

  Future<void> _loadVehicles() async {
    try {
      final vehicles = await context.read<AppSession>().api.vehicles();
      if (mounted) {
        setState(() {
          _vehicles = vehicles;
          _loadingVehicles = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingVehicles = false);
    }
  }

  @override
  void dispose() {
    _number.dispose();
    _insurer.dispose();
    _coverage.dispose();
    super.dispose();
  }

  String? _validatePolicyNumber(String? value) {
    final required = AppValidators.required(value, 'Policy number');
    if (required != null) return required;
    if (!RegExp(r'^[A-Za-z0-9\-/]{3,80}$').hasMatch(value!.trim())) {
      return 'Use letters, numbers, hyphens or slashes only';
    }
    return null;
  }

  String? _validateCoverage(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final amount = double.tryParse(value.trim());
    if (amount == null || amount <= 0) return 'Enter a valid coverage amount';
    return null;
  }

  String _dateString(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = (isStart ? _start : _end) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: isStart ? 'Select policy start date' : 'Select policy end date',
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end == null || !_end!.isAfter(picked)) {
          _end = picked.add(const Duration(days: 365));
        }
      } else {
        _end = picked;
      }
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_start == null || _end == null) {
      setState(() => _error = 'Please select both policy start and end dates.');
      return;
    }
    if (!_end!.isAfter(_start!)) {
      setState(() => _error = 'The policy end date must be after the start date.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = {
      'policy_number': _number.text.trim().toUpperCase(),
      'insurer_name': _insurer.text.trim(),
      'policy_type': _type,
      'status': _status,
      'start_date': _dateString(_start!),
      'end_date': _dateString(_end!),
      'coverage_amount': _coverage.text.trim().isEmpty ? null : double.parse(_coverage.text.trim()),
      if (_vehicleId != null) 'vehicle_id': _vehicleId,
    };
    try {
      final api = context.read<AppSession>().api;
      if (widget.isEditing) {
        await api.updatePolicy(widget.policy!.id, payload);
      } else {
        await api.addPolicy(payload);
      }
      if (!mounted) return;
      showAppSnack(
        context,
        widget.isEditing ? 'Policy updated.' : 'Policy added.',
        isSuccess: true,
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _error = error.fieldErrors.isEmpty
            ? error.message
            : '${error.message} ${error.fieldErrors.join(' ')}');
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save this policy. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: widget.isEditing ? 'Edit Policy' : 'Add Policy',
      subtitle: widget.isEditing ? widget.policy!.policyNumber : 'Link coverage to your vehicle',
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 34),
          children: [
            GlassCard(
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: AppColors.purpleGradient,
                    ),
                    child: const Icon(Icons.policy_rounded, color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Policy details',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'The policy validation module uses these details when assessing a claim.',
                          style: TextStyle(fontSize: 11.5, color: AppColors.textMuted, height: 1.4),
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
              controller: _number,
              label: 'Policy number',
              hint: 'POL-2025-001234',
              icon: Icons.tag_rounded,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              validator: _validatePolicyNumber,
            ),
            const SizedBox(height: 14),
            AppTextField(
              controller: _insurer,
              label: 'Insurer name',
              hint: 'SecureDrive Insurance',
              icon: Icons.business_rounded,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            AppDropdown<String>(
              label: 'Policy type',
              value: _type,
              icon: Icons.category_outlined,
              items: [
                for (final entry in _types.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _type = value);
              },
            ),
            const SizedBox(height: 14),
            AppDropdown<int?>(
              label: _loadingVehicles ? 'Loading vehicles…' : 'Linked vehicle (optional)',
              value: _vehicleId,
              icon: Icons.directions_car_outlined,
              items: [
                const DropdownMenuItem<int?>(value: null, child: Text('Not linked')),
                for (final vehicle in _vehicles)
                  DropdownMenuItem<int?>(
                    value: vehicle.id,
                    child: Text('${vehicle.registrationNumber}${vehicle.title.isEmpty ? '' : ' · ${vehicle.title}'}'),
                  ),
              ],
              onChanged: (value) => setState(() => _vehicleId = value),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _DateField(
                    label: 'Start date',
                    value: _start,
                    onTap: () => _pickDate(isStart: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _DateField(
                    label: 'End date',
                    value: _end,
                    onTap: () => _pickDate(isStart: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: AppTextField(
                    controller: _coverage,
                    label: 'Coverage amount',
                    hint: '500000',
                    icon: Icons.payments_outlined,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    prefixText: '₹ ',
                    validator: _validateCoverage,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: AppDropdown<String>(
                    label: 'Status',
                    value: _status,
                    items: [
                      for (final entry in _statuses.entries)
                        DropdownMenuItem(value: entry.key, child: Text(entry.value)),
                    ],
                    onChanged: (value) {
                      if (value != null) setState(() => _status = value);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            GradientButton(
              label: widget.isEditing ? 'Save changes' : 'Add policy',
              icon: Icons.save_rounded,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
            const SizedBox(height: 12),
            const AdvisoryText(
              text: 'Policy data is used for coverage checks in this academic demo. Verify policy numbers against your insurer documents.',
            ),
          ],
        ),
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onTap});

  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_rounded, size: 19),
        ),
        child: Text(
          value == null ? 'Select date' : AppFormat.date(value),
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: value == null ? AppColors.textMuted : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
