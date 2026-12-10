import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/leads/leads_models.dart';
import 'package:frontend/features/auditlogs/audit_logs_models.dart';

void main() {
  group('Full Integration & Newly Added Modules Tests', () {
    test('LeadModel correctly parses JSON payload and computes estimated value', () {
      final json = {
        'id': 'lead-001',
        'tenantId': 'tenant-001',
        'branchId': 'branch-001',
        'branchName': 'Downtown Apex',
        'fullName': 'Arjun Mehta',
        'email': 'arjun@apex.com',
        'phone': '+91 99887 66554',
        'source': 'WalkIn',
        'stage': 'TrialScheduled',
        'estimatedValue': 2400.0,
        'notes': 'Interested in annual powerlifting coaching',
        'createdAt': '2026-11-01T10:00:00.000Z',
      };

      final lead = LeadModel.fromJson(json);
      expect(lead.id, 'lead-001');
      expect(lead.fullName, 'Arjun Mehta');
      expect(lead.stage, 'TrialScheduled');
      expect(lead.source, 'WalkIn');
      expect(lead.estimatedValue, 2400.0);
    });

    test('LeadActivityModel parses activity history note', () {
      final json = {
        'id': 'act-001',
        'leadId': 'lead-001',
        'staffName': 'Coach David',
        'activityType': 'Call',
        'description': 'Scheduled trial walkthrough Saturday 10am',
        'createdAt': '2026-11-02T12:00:00.000Z',
      };

      final act = LeadActivityModel.fromJson(json);
      expect(act.activityType, 'Call');
      expect(act.staffName, 'Coach David');
      expect(act.description, contains('Saturday 10am'));
    });

    test('AuditLogModel parses operational audit entry', () {
      final json = {
        'id': 'log-001',
        'tenantId': 'tenant-001',
        'action': 'ManualAdjustment',
        'entityName': 'Member',
        'entityId': 'mem-102',
        'details': 'Waived registration fee per owner approval',
        'timestamp': '2026-11-03T14:30:00.000Z',
      };

      final log = AuditLogModel.fromJson(json);
      expect(log.action, 'ManualAdjustment');
      expect(log.entityName, 'Member');
      expect(log.details, contains('Waived registration fee'));
    });
  });
}
