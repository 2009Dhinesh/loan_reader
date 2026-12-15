import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../models/vehicle.dart';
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

class VehicleFormScreen extends StatefulWidget {
  const VehicleFormScreen({super.key, this.vehicle});

  final Vehicle? vehicle;

  bool get isEditing => vehicle != null;

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _registration;
  late final TextEditingController _make;
  late final TextEditingController _model;
  late final TextEditingController _year;
  late final TextEditingController _color;

  late String _type;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final vehicle = widget.vehicle;
    _registration = TextEditingController(text: vehicle?.registrationNumber ?? '');
    _make = TextEditingController(text: vehicle?.make ?? '');
    _model = TextEditingController(text: vehicle?.model ?? '');
    _year = TextEditingController(text: vehicle?.manufactureYear?.toString() ?? '');
    _color = TextEditingController(text: vehicle?.color ?? '');
    _type = AppConfig.vehicleTypes.contains(vehicle?.vehicleType)
        ? vehicle!.vehicleType
        : 'car';
  }

  @override
  void dispose() {
    _registration.dispose();
    _make.dispose();
    _model.dispose();
    _year.dispose();
    _color.dispose();
    super.dispose();
  }

  String? _validateRegistration(String? value) {
    final required = AppValidators.required(value, 'Registration number');
    if (required != null) return required;
    final cleaned = value!.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    if (cleaned.length < 4 || cleaned.length > 20) {
      return 'Enter a valid registration (4–20 letters or digits)';
    }
    return null;
  }

  String? _validateYear(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final year = int.tryParse(value.trim());
    if (year == null || year < 1950 || year > 2100) return 'Enter a year between 1950 and 2100';
    return null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final payload = {
      'registration_number': _registration.text.trim(),
      'make': _make.text.trim(),
      'model': _model.text.trim(),
      'vehicle_type': _type,
      'manufacture_year': _year.text.trim().isEmpty ? null : int.parse(_year.text.trim()),
      'color': _color.text.trim(),
    };
    try {
      final api = context.read<AppSession>().api;
      if (widget.isEditing) {
        await api.updateVehicle(widget.vehicle!.id, payload);
      } else {
        await api.addVehicle(payload);
      }
      if (!mounted) return;
      showAppSnack(
        context,
        widget.isEditing ? 'Vehicle updated.' : 'Vehicle added to your garage.',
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
      if (mounted) setState(() => _error = 'Could not save this vehicle. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PremiumScaffold(
      title: widget.isEditing ? 'Edit Vehicle' : 'Add Vehicle',
      subtitle: widget.isEditing ? widget.vehicle!.registrationNumber : 'Save a vehicle for faster claims',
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
                      gradient: AppColors.primaryGradient,
                    ),
                    child: Icon(_iconFor(_type), color: Colors.white, size: 24),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Garage details',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Saved vehicles pre-fill your new claim form.',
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
              controller: _registration,
              label: 'Registration number',
              hint: 'MH12AB1234',
              icon: Icons.confirmation_number_outlined,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.next,
              validator: _validateRegistration,
            ),
            const SizedBox(height: 14),
            AppDropdown<String>(
              label: 'Vehicle type',
              value: _type,
              icon: Icons.directions_car_outlined,
              items: [
                for (final type in AppConfig.vehicleTypes)
                  DropdownMenuItem(
                    value: type,
                    child: Text(AppConfig.vehicleTypes.contains(type) ? _label(type) : type),
                  ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _type = value);
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _make,
                    label: 'Make',
                    hint: 'Maruti',
                    icon: Icons.factory_outlined,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    controller: _model,
                    label: 'Model',
                    hint: 'Baleno',
                    icon: Icons.directions_car_filled_outlined,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    controller: _year,
                    label: 'Manufacture year',
                    hint: '2022',
                    icon: Icons.calendar_month_outlined,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    validator: _validateYear,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppTextField(
                    controller: _color,
                    label: 'Colour',
                    hint: 'White',
                    icon: Icons.palette_outlined,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _save(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            GradientButton(
              label: widget.isEditing ? 'Save changes' : 'Add vehicle',
              icon: Icons.save_rounded,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
            const SizedBox(height: 12),
            const AdvisoryText(
              text: 'Only add vehicles you own or are authorised to claim for.',
            ),
          ],
        ),
      ),
    );
  }

  static String _label(String type) {
    switch (type) {
      case 'suv':
        return 'SUV';
      case 'bike':
        return 'Two-wheeler';
      case 'truck':
        return 'Truck';
      case 'van':
        return 'Van';
      default:
        return 'Car';
    }
  }

  static IconData _iconFor(String type) {
    switch (type) {
      case 'bike':
        return Icons.two_wheeler_rounded;
      case 'truck':
        return Icons.local_shipping_rounded;
      case 'van':
        return Icons.airport_shuttle_rounded;
      default:
        return Icons.directions_car_rounded;
    }
  }
}
