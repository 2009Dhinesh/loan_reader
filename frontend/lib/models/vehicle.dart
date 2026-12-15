import 'parsing.dart';

class Vehicle {
  final int id;
  final String registrationNumber;
  final String? make;
  final String? model;
  final String vehicleType;
  final int? manufactureYear;
  final String? color;
  final String displayName;

  const Vehicle({
    required this.id,
    required this.registrationNumber,
    this.make,
    this.model,
    this.vehicleType = 'car',
    this.manufactureYear,
    this.color,
    this.displayName = '',
  });

  factory Vehicle.fromJson(Map<String, dynamic> json) {
    return Vehicle(
      id: parseInt(json['id']),
      registrationNumber: parseString(json['registration_number']),
      make: json['make']?.toString(),
      model: json['model']?.toString(),
      vehicleType: parseString(json['vehicle_type'], 'car'),
      manufactureYear: json['manufacture_year'] == null ? null : parseInt(json['manufacture_year']),
      color: json['color']?.toString(),
      displayName: parseString(json['display_name']),
    );
  }

  String get title => displayName.isNotEmpty ? displayName : '${make ?? ''} ${model ?? ''}'.trim();

  Map<String, dynamic> toJson() => {
        'registration_number': registrationNumber,
        'make': make,
        'model': model,
        'vehicle_type': vehicleType,
        'manufacture_year': manufactureYear,
        'color': color,
      };
}

class InsurancePolicy {
  final int id;
  final int? vehicleId;
  final String policyNumber;
  final String? insurerName;
  final String? policyType;
  final DateTime? startDate;
  final DateTime? endDate;
  final double? coverageAmount;
  final double? deductible;
  final String status;
  final String? vehicleRegistration;

  const InsurancePolicy({
    required this.id,
    this.vehicleId,
    required this.policyNumber,
    this.insurerName,
    this.policyType,
    this.startDate,
    this.endDate,
    this.coverageAmount,
    this.deductible,
    this.status = 'active',
    this.vehicleRegistration,
  });

  factory InsurancePolicy.fromJson(Map<String, dynamic> json) {
    return InsurancePolicy(
      id: parseInt(json['id']),
      vehicleId: json['vehicle_id'] == null ? null : parseInt(json['vehicle_id']),
      policyNumber: parseString(json['policy_number']),
      insurerName: json['insurer_name']?.toString(),
      policyType: json['policy_type']?.toString(),
      startDate: parseDateOnly(json['start_date']),
      endDate: parseDateOnly(json['end_date']),
      coverageAmount: parseDouble(json['coverage_amount']),
      deductible: parseDouble(json['deductible']),
      status: parseString(json['status'], 'active'),
      vehicleRegistration: json['vehicle_registration']?.toString(),
    );
  }

  bool get isActive {
    final now = DateTime.now();
    if (status.toLowerCase() != 'active') return false;
    if (startDate == null || endDate == null) return false;
    return !now.isBefore(startDate!) && !now.isAfter(endDate!);
  }
}
