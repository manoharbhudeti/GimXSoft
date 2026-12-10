class LeadModel {
  final String id;
  final String tenantId;
  final String branchId;
  final String? branchName;
  final String fullName;
  final String email;
  final String phone;
  final String source;
  final String stage;
  final String? assignedStaffId;
  final String? assignedStaffName;
  final String? notes;
  final DateTime? nextFollowUpDate;
  final double estimatedValue;
  final DateTime createdAt;
  final DateTime? updatedAt;

  LeadModel({
    required this.id,
    required this.tenantId,
    required this.branchId,
    this.branchName,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.source,
    required this.stage,
    this.assignedStaffId,
    this.assignedStaffName,
    this.notes,
    this.nextFollowUpDate,
    required this.estimatedValue,
    required this.createdAt,
    this.updatedAt,
  });

  factory LeadModel.fromJson(Map<String, dynamic> json) {
    return LeadModel(
      id: json['id'] as String? ?? '',
      tenantId: json['tenantId'] as String? ?? '',
      branchId: json['branchId'] as String? ?? '',
      branchName: json['branchName'] as String?,
      fullName: json['fullName'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      source: json['source'] as String? ?? 'WalkIn',
      stage: json['stage'] as String? ?? 'New',
      assignedStaffId: json['assignedStaffId'] as String?,
      assignedStaffName: json['assignedStaffName'] as String?,
      notes: json['notes'] as String?,
      nextFollowUpDate: json['nextFollowUpDate'] != null ? DateTime.tryParse(json['nextFollowUpDate']) : null,
      estimatedValue: (json['estimatedValue'] as num?)?.toDouble() ?? 0.0,
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt']) ?? DateTime.now() : DateTime.now(),
      updatedAt: json['updatedAt'] != null ? DateTime.tryParse(json['updatedAt']) : null,
    );
  }
}

class LeadActivityModel {
  final String id;
  final String leadId;
  final String? staffId;
  final String? staffName;
  final String activityType;
  final String description;
  final DateTime createdAt;

  LeadActivityModel({
    required this.id,
    required this.leadId,
    this.staffId,
    this.staffName,
    required this.activityType,
    required this.description,
    required this.createdAt,
  });

  factory LeadActivityModel.fromJson(Map<String, dynamic> json) {
    return LeadActivityModel(
      id: json['id'] as String? ?? '',
      leadId: json['leadId'] as String? ?? '',
      staffId: json['staffId'] as String?,
      staffName: json['staffName'] as String?,
      activityType: json['activityType'] as String? ?? 'Note',
      description: json['description'] as String? ?? '',
      createdAt: json['createdAt'] != null ? DateTime.tryParse(json['createdAt']) ?? DateTime.now() : DateTime.now(),
    );
  }
}
