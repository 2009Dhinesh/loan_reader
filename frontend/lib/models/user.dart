import 'parsing.dart';

class User {
  final int id;
  final String fullName;
  final String email;
  final String? phone;
  final String? address;
  final String? city;
  final String? state;
  final String role;
  final String themePreference;
  final bool pushNotifications;
  final bool emailNotifications;
  final DateTime? createdAt;

  const User({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    this.address,
    this.city,
    this.state,
    this.role = 'user',
    this.themePreference = 'dark',
    this.pushNotifications = true,
    this.emailNotifications = true,
    this.createdAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: parseInt(json['id']),
      fullName: parseString(json['full_name'], 'ClaimShield User'),
      email: parseString(json['email']),
      phone: json['phone']?.toString(),
      address: json['address']?.toString(),
      city: json['city']?.toString(),
      state: json['state']?.toString(),
      role: parseString(json['role'], 'user'),
      themePreference: parseString(json['theme_preference'], 'dark'),
      pushNotifications: json['push_notifications'] as bool? ?? true,
      emailNotifications: json['email_notifications'] as bool? ?? true,
      createdAt: parseDateTime(json['created_at']),
    );
  }

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String get location {
    final values = [city, state].where((value) => value != null && value.isNotEmpty).toList();
    return values.isEmpty ? 'India' : values.join(', ');
  }

  User copyWith({
    String? fullName,
    String? phone,
    String? address,
    String? city,
    String? state,
    String? themePreference,
    bool? pushNotifications,
    bool? emailNotifications,
  }) {
    return User(
      id: id,
      fullName: fullName ?? this.fullName,
      email: email,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      city: city ?? this.city,
      state: state ?? this.state,
      role: role,
      themePreference: themePreference ?? this.themePreference,
      pushNotifications: pushNotifications ?? this.pushNotifications,
      emailNotifications: emailNotifications ?? this.emailNotifications,
      createdAt: createdAt,
    );
  }
}
