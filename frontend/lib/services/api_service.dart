import 'dart:typed_data';

import '../models/assistant.dart';
import '../models/claim.dart';
import '../models/notification.dart';
import '../models/user.dart';
import '../models/vehicle.dart';
import 'api_client.dart';

class AuthResult {
  const AuthResult({required this.token, required this.user});

  final String token;
  final User user;
}

/// Typed façade over every ClaimShield REST endpoint.
class ApiService {
  ApiService(this._client);

  final ApiClient _client;

  ApiClient get client => _client;

  // ---------------------------------------------------------------- auth
  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String password,
    String? phone,
    String? city,
    String? state,
  }) async {
    final data = await _client.post('/register', body: {
      'full_name': fullName,
      'email': email,
      'password': password,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (city != null && city.isNotEmpty) 'city': city,
      if (state != null && state.isNotEmpty) 'state': state,
    });
    return AuthResult(
      token: data['token'] as String,
      user: User.fromJson(Map<String, dynamic>.from(data['user'] as Map)),
    );
  }

  Future<AuthResult> login({required String email, required String password}) async {
    final data = await _client.post('/login', body: {'email': email, 'password': password});
    return AuthResult(
      token: data['token'] as String,
      user: User.fromJson(Map<String, dynamic>.from(data['user'] as Map)),
    );
  }

  Future<User> me() async {
    final data = await _client.get('/me');
    return User.fromJson(Map<String, dynamic>.from(data['user'] as Map));
  }

  Future<User> updateProfile(Map<String, dynamic> payload) async {
    final data = await _client.put('/profile', body: payload);
    return User.fromJson(Map<String, dynamic>.from(data['user'] as Map));
  }

  Future<void> changePassword({required String current, required String next}) async {
    await _client.post('/change-password', body: {
      'current_password': current,
      'new_password': next,
    });
  }

  Future<Map<String, dynamic>> forgotPassword(String email) async {
    final data = await _client.post('/forgot-password', body: {'email': email});
    return Map<String, dynamic>.from(data as Map? ?? {});
  }

  Future<void> resetPassword({required String token, required String newPassword}) async {
    await _client.post('/reset-password', body: {
      'reset_token': token,
      'new_password': newPassword,
    });
  }

  Future<void> logout() async {
    try {
      await _client.post('/logout');
    } catch (_) {
      // Stateless token: ignore network issues on sign-out.
    }
  }

  // ------------------------------------------------------------ vehicles
  Future<List<Vehicle>> vehicles() async {
    final data = await _client.get('/vehicles');
    return (data['vehicles'] as List? ?? [])
        .map((item) => Vehicle.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<Vehicle> addVehicle(Map<String, dynamic> payload) async {
    final data = await _client.post('/vehicles', body: payload);
    return Vehicle.fromJson(Map<String, dynamic>.from(data['vehicle'] as Map));
  }

  Future<Vehicle> updateVehicle(int id, Map<String, dynamic> payload) async {
    final data = await _client.put('/vehicles/$id', body: payload);
    return Vehicle.fromJson(Map<String, dynamic>.from(data['vehicle'] as Map));
  }

  Future<void> deleteVehicle(int id) async {
    await _client.delete('/vehicles/$id');
  }

  Future<List<InsurancePolicy>> policies() async {
    final data = await _client.get('/policies');
    return (data['policies'] as List? ?? [])
        .map((item) => InsurancePolicy.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<InsurancePolicy> addPolicy(Map<String, dynamic> payload) async {
    final data = await _client.post('/policies', body: payload);
    return InsurancePolicy.fromJson(Map<String, dynamic>.from(data['policy'] as Map));
  }

  Future<InsurancePolicy> updatePolicy(int id, Map<String, dynamic> payload) async {
    final data = await _client.put('/policies/$id', body: payload);
    return InsurancePolicy.fromJson(Map<String, dynamic>.from(data['policy'] as Map));
  }

  Future<void> deletePolicy(int id) async {
    await _client.delete('/policies/$id');
  }

  // -------------------------------------------------------------- claims
  Future<PaginatedClaims> claims({
    int page = 1,
    int perPage = 20,
    String? status,
    String? risk,
    String? search,
    String sort = 'newest',
  }) async {
    final data = await _client.get('/claims', query: {
      'page': page,
      'per_page': perPage,
      'status': ?status,
      'risk': ?risk,
      'search': ?search,
      'sort': sort,
    });
    return PaginatedClaims.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<List<Claim>> allClaims() async {
    final data = await _client.get('/claims/all');
    return (data['claims'] as List? ?? [])
        .map((item) => Claim.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<Claim> claim(int id) async {
    final data = await _client.get('/claims/$id');
    return Claim.fromJson(Map<String, dynamic>.from(data['claim'] as Map));
  }

  Future<Claim> createClaim(Map<String, dynamic> payload) async {
    final data = await _client.post('/claims', body: payload);
    return Claim.fromJson(Map<String, dynamic>.from(data['claim'] as Map));
  }

  Future<Claim> updateClaim(int id, Map<String, dynamic> payload) async {
    final data = await _client.put('/claims/$id', body: payload);
    return Claim.fromJson(Map<String, dynamic>.from(data['claim'] as Map));
  }

  Future<void> deleteClaim(int id) async {
    await _client.delete('/claims/$id');
  }

  Future<Claim> demoDecision(int id, String decision) async {
    final data = await _client.post('/claims/$id/demo-decision', body: {'decision': decision});
    return Claim.fromJson(Map<String, dynamic>.from(data['claim'] as Map));
  }

  Future<ClaimMeta> claimMeta() async {
    final data = await _client.get('/claims/meta');
    return ClaimMeta.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // ----------------------------------------------------------- documents
  Future<List<ClaimDocument>> documents(int claimId) async {
    final data = await _client.get('/claims/$claimId/documents');
    return (data['documents'] as List? ?? [])
        .map((item) => ClaimDocument.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<List<ClaimDocument>> uploadDocuments({
    required int claimId,
    required Uint8List bytes,
    required String filename,
    required String docType,
    bool runOcr = true,
  }) async {
    final data = await _client.upload(
      '/claims/$claimId/documents',
      fields: {'doc_type': docType, 'run_ocr': runOcr ? 'true' : 'false'},
      files: [UploadFile(bytes: bytes, filename: filename, field: 'files')],
    );
    return (data['documents'] as List? ?? [])
        .map((item) => ClaimDocument.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<ClaimDocument> runOcr(int documentId) async {
    final data = await _client.post('/documents/$documentId/ocr');
    return ClaimDocument.fromJson(Map<String, dynamic>.from(data['document'] as Map));
  }

  Future<List<ClaimDocument>> runAllOcr(int claimId) async {
    final data = await _client.post('/claims/$claimId/documents/ocr-all');
    return (data['documents'] as List? ?? [])
        .map((item) => ClaimDocument.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<void> deleteDocument(int documentId) async {
    await _client.delete('/documents/$documentId');
  }

  Future<Uint8List> documentBytes(int documentId) {
    return _client.fetchBytes('/documents/$documentId/file');
  }

  Future<Uint8List> damageImageBytes(int assessmentId) {
    return _client.fetchBytes('/damage-assessments/$assessmentId/image');
  }

  // ------------------------------------------------------------ AI modules
  Future<AiStatus> aiStatus() async {
    final data = await _client.get('/ai/status');
    return AiStatus.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<BackendConfig> config() async {
    final data = await _client.get('/config');
    return BackendConfig.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<DamageResult> analyseDamage({
    required int claimId,
    required Uint8List bytes,
    required String filename,
  }) async {
    final data = await _client.upload(
      '/claims/$claimId/damage-analysis',
      files: [UploadFile(bytes: bytes, filename: filename, field: 'images')],
    );
    return DamageResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<EvidenceCheck> evidenceCheck(int claimId) async {
    final data = await _client.post('/claims/$claimId/evidence-check');
    return EvidenceCheck.fromJson(Map<String, dynamic>.from(data['evidence'] as Map));
  }

  Future<FraudAssessment> fraudCheck(int claimId) async {
    final data = await _client.post('/claims/$claimId/fraud-check');
    return FraudAssessment.fromJson(Map<String, dynamic>.from(data['fraud'] as Map));
  }

  Future<PolicyValidation> policyValidation(int claimId) async {
    final data = await _client.post('/claims/$claimId/policy-validation');
    return PolicyValidation.fromJson(Map<String, dynamic>.from(data['policy'] as Map));
  }

  Future<RepairEstimate> repairEstimate(int claimId) async {
    final data = await _client.post('/claims/$claimId/repair-estimate');
    return RepairEstimate.fromJson(Map<String, dynamic>.from(data['repair'] as Map));
  }

  Future<PipelineResult> runPipeline(int claimId) async {
    final data = await _client.post('/claims/$claimId/pipeline');
    return PipelineResult.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<AssistantReply> chat(String message, {int? claimId}) async {
    final data = await _client.post('/assistant/chat', body: {
      'message': message,
      'claim_id': ?claimId,
    });
    return AssistantReply.fromJson(Map<String, dynamic>.from(data as Map));
  }

  // ------------------------------------------------------- notifications
  Future<NotificationPage> notifications({int page = 1, int perPage = 30, bool unreadOnly = false}) async {
    final data = await _client.get('/notifications', query: {
      'page': page,
      'per_page': perPage,
      if (unreadOnly) 'unread': 'true',
    });
    return NotificationPage.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<int> unreadCount() async {
    final data = await _client.get('/notifications/unread-count');
    return (data['unread_count'] as num?)?.toInt() ?? 0;
  }

  Future<void> markRead(int id) async {
    await _client.patch('/notifications/$id/read');
  }

  Future<void> markAllRead() async {
    await _client.patch('/notifications/read-all');
  }

  Future<void> deleteNotification(int id) async {
    await _client.delete('/notifications/$id');
  }

  Future<void> clearNotifications() async {
    await _client.delete('/notifications');
  }

  // ----------------------------------------------------------- dashboard
  Future<ClaimStats> dashboardStats() async {
    final data = await _client.get('/dashboard/stats');
    return ClaimStats.fromJson(Map<String, dynamic>.from(data['stats'] as Map));
  }

  Future<ClaimStats> dashboard() async {
    final data = await _client.get('/dashboard');
    return ClaimStats.fromJson(Map<String, dynamic>.from(data['stats'] as Map));
  }

  Future<HealthInfo> health() async {
    final data = await _client.get('/health');
    return HealthInfo.fromJson(Map<String, dynamic>.from(data as Map));
  }
}

class PaginatedClaims {
  const PaginatedClaims({
    required this.items,
    required this.page,
    required this.perPage,
    required this.total,
    required this.pages,
  });

  final List<Claim> items;
  final int page;
  final int perPage;
  final int total;
  final int pages;

  factory PaginatedClaims.fromJson(Map<String, dynamic> json) {
    return PaginatedClaims(
      items: (json['items'] as List? ?? [])
          .map((item) => Claim.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      perPage: (json['per_page'] as num?)?.toInt() ?? 20,
      total: (json['total'] as num?)?.toInt() ?? 0,
      pages: (json['pages'] as num?)?.toInt() ?? 1,
    );
  }
}

class NotificationPage {
  const NotificationPage({
    required this.items,
    required this.total,
    required this.unreadCount,
  });

  final List<AppNotification> items;
  final int total;
  final int unreadCount;

  factory NotificationPage.fromJson(Map<String, dynamic> json) {
    return NotificationPage(
      items: (json['items'] as List? ?? [])
          .map((item) => AppNotification.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
      total: (json['total'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class ClaimMeta {
  const ClaimMeta({required this.statuses, required this.accidentTypes, this.today});

  final List<StatusOption> statuses;
  final List<String> accidentTypes;
  final String? today;

  factory ClaimMeta.fromJson(Map<String, dynamic> json) {
    return ClaimMeta(
      statuses: (json['statuses'] as List? ?? [])
          .map((item) => StatusOption.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
      accidentTypes: (json['accident_types'] as List? ?? []).map((e) => e.toString()).toList(),
      today: json['today']?.toString(),
    );
  }
}

class DamageResult {
  const DamageResult({required this.assessments, this.primary, this.disclaimer = ''});

  final List<DamageAssessment> assessments;
  final DamageAssessment? primary;
  final String disclaimer;

  factory DamageResult.fromJson(Map<String, dynamic> json) {
    return DamageResult(
      assessments: (json['assessments'] as List? ?? [])
          .map((item) => DamageAssessment.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList(),
      primary: json['primary'] == null
          ? null
          : DamageAssessment.fromJson(Map<String, dynamic>.from(json['primary'] as Map)),
      disclaimer: json['disclaimer']?.toString() ?? '',
    );
  }
}

class PipelineResult {
  const PipelineResult({
    required this.policy,
    required this.evidence,
    required this.fraud,
    this.repair,
    required this.claim,
    this.disclaimer = '',
  });

  final PolicyValidation policy;
  final EvidenceCheck evidence;
  final FraudAssessment fraud;
  final RepairEstimate? repair;
  final Claim claim;
  final String disclaimer;

  factory PipelineResult.fromJson(Map<String, dynamic> json) {
    return PipelineResult(
      policy: PolicyValidation.fromJson(Map<String, dynamic>.from(json['policy'] as Map)),
      evidence: EvidenceCheck.fromJson(Map<String, dynamic>.from(json['evidence'] as Map)),
      fraud: FraudAssessment.fromJson(Map<String, dynamic>.from(json['fraud'] as Map)),
      repair: json['repair'] == null
          ? null
          : RepairEstimate.fromJson(Map<String, dynamic>.from(json['repair'] as Map)),
      claim: Claim.fromJson(Map<String, dynamic>.from(json['claim'] as Map)),
      disclaimer: json['disclaimer']?.toString() ?? '',
    );
  }
}

class HealthInfo {
  const HealthInfo({
    required this.status,
    required this.service,
    required this.version,
    required this.databaseEngine,
    required this.databaseConnected,
    required this.fallbackActive,
  });

  final String status;
  final String service;
  final String version;
  final String databaseEngine;
  final bool databaseConnected;
  final bool fallbackActive;

  factory HealthInfo.fromJson(Map<String, dynamic> json) {
    final database = Map<String, dynamic>.from((json['database'] as Map?) ?? {});
    return HealthInfo(
      status: json['status']?.toString() ?? 'unknown',
      service: json['service']?.toString() ?? 'ClaimShield AI',
      version: json['version']?.toString() ?? '1.0.0',
      databaseEngine: database['engine']?.toString() ?? 'unknown',
      databaseConnected: database['connected'] as bool? ?? false,
      fallbackActive: database['fallback_active'] as bool? ?? false,
    );
  }
}
