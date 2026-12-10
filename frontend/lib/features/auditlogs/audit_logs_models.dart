class AuditLogModel {
  final String id;
  final String tenantId;
  final String? userId;
  final String? userEmail;
  final String? userName;
  final String action;
  final String entityName;
  final String entityId;
  final String details;
  final DateTime timestamp;

  AuditLogModel({
    required this.id,
    required this.tenantId,
    this.userId,
    this.userEmail,
    this.userName,
    required this.action,
    required this.entityName,
    required this.entityId,
    required this.details,
    required this.timestamp,
  });

  factory AuditLogModel.fromJson(Map<String, dynamic> json) {
    return AuditLogModel(
      id: json['id'] as String? ?? '',
      tenantId: json['tenantId'] as String? ?? '',
      userId: json['userId'] as String?,
      userEmail: json['userEmail'] as String?,
      userName: json['userName'] as String?,
      action: json['action'] as String? ?? '',
      entityName: json['entityName'] as String? ?? '',
      entityId: json['entityId'] as String? ?? '',
      details: json['details'] as String? ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.tryParse(json['timestamp']) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
