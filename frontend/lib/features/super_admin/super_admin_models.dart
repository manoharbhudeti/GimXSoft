class SuperAdminKpis {
  final int onboardedAdmins;
  final int newThisMonth;
  final int paidCount;
  final int trialCount;
  final int totalActiveUsers;
  final int onFloorNow;
  final int totalBranches;
  final double platformMrr;
  final double mrrGrowthPct;
  final double trialConversionPct;
  final double uptimePct;
  final int messages24h;
  final int liveFloorSessions;
  final int dailyActiveCoaches;
  final int workoutSplitsUpdatedToday;
  final int checkIns24h;
  final double autoPayCollectionPct;

  const SuperAdminKpis({
    required this.onboardedAdmins,
    required this.newThisMonth,
    required this.paidCount,
    required this.trialCount,
    required this.totalActiveUsers,
    required this.onFloorNow,
    required this.totalBranches,
    required this.platformMrr,
    required this.mrrGrowthPct,
    required this.trialConversionPct,
    required this.uptimePct,
    required this.messages24h,
    required this.liveFloorSessions,
    required this.dailyActiveCoaches,
    required this.workoutSplitsUpdatedToday,
    required this.checkIns24h,
    required this.autoPayCollectionPct,
  });

  factory SuperAdminKpis.fromJson(Map<String, dynamic> json) {
    return SuperAdminKpis(
      onboardedAdmins: (json['onboardedAdmins'] as num?)?.toInt() ?? 0,
      newThisMonth: (json['newThisMonth'] as num?)?.toInt() ?? 0,
      paidCount: (json['paidCount'] as num?)?.toInt() ?? 0,
      trialCount: (json['trialCount'] as num?)?.toInt() ?? 0,
      totalActiveUsers: (json['totalActiveUsers'] as num?)?.toInt() ?? 0,
      onFloorNow: (json['onFloorNow'] as num?)?.toInt() ?? 0,
      totalBranches: (json['totalBranches'] as num?)?.toInt() ?? 0,
      platformMrr: (json['platformMrr'] as num?)?.toDouble() ?? 0,
      mrrGrowthPct: (json['mrrGrowthPct'] as num?)?.toDouble() ?? 0,
      trialConversionPct: (json['trialConversionPct'] as num?)?.toDouble() ?? 0,
      uptimePct: (json['uptimePct'] as num?)?.toDouble() ?? 99.98,
      messages24h: (json['messages24h'] as num?)?.toInt() ?? 0,
      liveFloorSessions: (json['liveFloorSessions'] as num?)?.toInt() ?? 0,
      dailyActiveCoaches: (json['dailyActiveCoaches'] as num?)?.toInt() ?? 0,
      workoutSplitsUpdatedToday: (json['workoutSplitsUpdatedToday'] as num?)?.toInt() ?? 0,
      checkIns24h: (json['checkIns24h'] as num?)?.toInt() ?? 0,
      autoPayCollectionPct: (json['autoPayCollectionPct'] as num?)?.toDouble() ?? 100.0,
    );
  }
}

class SuperAdminTenantItem {
  final String id;
  final String adminCode;
  final String initials;
  final String adminName;
  final String gymName;
  final String slug;
  final String planTier;
  final int activeUsers;
  final int branchesUsed;
  final int maxBranches;
  final double mrr;
  final String status;
  final bool isActive;
  final String email;
  final String phone;
  final String onboardedDate;
  final String pushGatewayStatus;
  final String gatewaysOnline;

  const SuperAdminTenantItem({
    required this.id,
    required this.adminCode,
    required this.initials,
    required this.adminName,
    required this.gymName,
    required this.slug,
    required this.planTier,
    required this.activeUsers,
    required this.branchesUsed,
    required this.maxBranches,
    required this.mrr,
    required this.status,
    required this.isActive,
    required this.email,
    required this.phone,
    required this.onboardedDate,
    required this.pushGatewayStatus,
    required this.gatewaysOnline,
  });

  factory SuperAdminTenantItem.fromJson(Map<String, dynamic> json) {
    return SuperAdminTenantItem(
      id: json['id']?.toString() ?? '',
      adminCode: json['adminCode']?.toString() ?? '',
      initials: json['initials']?.toString() ?? 'GA',
      adminName: json['adminName']?.toString() ?? '',
      gymName: json['gymName']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      planTier: json['planTier']?.toString() ?? '',
      activeUsers: (json['activeUsers'] as num?)?.toInt() ?? 0,
      branchesUsed: (json['branchesUsed'] as num?)?.toInt() ?? 1,
      maxBranches: (json['maxBranches'] as num?)?.toInt() ?? 1,
      mrr: (json['mrr'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'Active',
      isActive: json['isActive'] != false,
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      onboardedDate: json['onboardedDate']?.toString() ?? '',
      pushGatewayStatus: json['pushGatewayStatus']?.toString() ?? 'FCM Sandbox',
      gatewaysOnline: json['gatewaysOnline']?.toString() ?? '1 Gateway Online',
    );
  }
}

class SuperAdminConcurrencyItem {
  final String tenantId;
  final String gymName;
  final int branchesUsed;
  final int activeUsers;
  final double occupancyPercent;

  const SuperAdminConcurrencyItem({
    required this.tenantId,
    required this.gymName,
    required this.branchesUsed,
    required this.activeUsers,
    required this.occupancyPercent,
  });

  factory SuperAdminConcurrencyItem.fromJson(Map<String, dynamic> json) {
    return SuperAdminConcurrencyItem(
      tenantId: json['tenantId']?.toString() ?? '',
      gymName: json['gymName']?.toString() ?? '',
      branchesUsed: (json['branchesUsed'] as num?)?.toInt() ?? 1,
      activeUsers: (json['activeUsers'] as num?)?.toInt() ?? 0,
      occupancyPercent: (json['occupancyPercent'] as num?)?.toDouble() ?? 10.0,
    );
  }
}

class SuperAdminInvoiceItem {
  final String id;
  final String tenantId;
  final String invoiceNumber;
  final String tenantAndAdmin;
  final String channel;
  final double amountInclGst;
  final String status;
  final String createdAtUtc;

  const SuperAdminInvoiceItem({
    required this.id,
    required this.tenantId,
    required this.invoiceNumber,
    required this.tenantAndAdmin,
    required this.channel,
    required this.amountInclGst,
    required this.status,
    required this.createdAtUtc,
  });

  factory SuperAdminInvoiceItem.fromJson(Map<String, dynamic> json) {
    return SuperAdminInvoiceItem(
      id: json['id']?.toString() ?? '',
      tenantId: json['tenantId']?.toString() ?? '',
      invoiceNumber: json['invoiceNumber']?.toString() ?? '',
      tenantAndAdmin: json['tenantAndAdmin']?.toString() ?? '',
      channel: json['channel']?.toString() ?? 'UPI AutoPay',
      amountInclGst: (json['amountInclGst'] as num?)?.toDouble() ?? 0,
      status: json['status']?.toString() ?? 'Settled',
      createdAtUtc: json['createdAtUtc']?.toString() ?? '',
    );
  }
}

class SuperAdminRevenuePoint {
  final String label;
  final double revenue;
  final double barRatio;

  const SuperAdminRevenuePoint({
    required this.label,
    required this.revenue,
    required this.barRatio,
  });

  factory SuperAdminRevenuePoint.fromJson(Map<String, dynamic> json) {
    return SuperAdminRevenuePoint(
      label: json['label']?.toString() ?? '',
      revenue: (json['revenue'] as num?)?.toDouble() ?? 0,
      barRatio: (json['barRatio'] as num?)?.toDouble() ?? 0.5,
    );
  }
}

class SuperAdminHealthItem {
  final String serviceName;
  final String metricText;
  final bool isHealthy;

  const SuperAdminHealthItem({
    required this.serviceName,
    required this.metricText,
    required this.isHealthy,
  });

  factory SuperAdminHealthItem.fromJson(Map<String, dynamic> json) {
    return SuperAdminHealthItem(
      serviceName: json['serviceName']?.toString() ?? '',
      metricText: json['metricText']?.toString() ?? '',
      isHealthy: json['isHealthy'] != false,
    );
  }
}

class SuperAdminOverviewData {
  final SuperAdminKpis kpis;
  final List<SuperAdminTenantItem> tenants;
  final List<SuperAdminConcurrencyItem> topConcurrencyTenants;
  final List<SuperAdminInvoiceItem> invoices;
  final List<SuperAdminRevenuePoint> revenueGrowth;
  final List<SuperAdminHealthItem> healthChecks;

  const SuperAdminOverviewData({
    required this.kpis,
    required this.tenants,
    required this.topConcurrencyTenants,
    required this.invoices,
    required this.revenueGrowth,
    required this.healthChecks,
  });

  factory SuperAdminOverviewData.fromJson(Map<String, dynamic> json) {
    return SuperAdminOverviewData(
      kpis: SuperAdminKpis.fromJson(Map<String, dynamic>.from(json['kpis'] ?? {})),
      tenants: (json['tenants'] as List? ?? [])
          .map((e) => SuperAdminTenantItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      topConcurrencyTenants: (json['topConcurrencyTenants'] as List? ?? [])
          .map((e) => SuperAdminConcurrencyItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      invoices: (json['invoices'] as List? ?? [])
          .map((e) => SuperAdminInvoiceItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      revenueGrowth: (json['revenueGrowth'] as List? ?? [])
          .map((e) => SuperAdminRevenuePoint.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      healthChecks: (json['healthChecks'] as List? ?? [])
          .map((e) => SuperAdminHealthItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}
