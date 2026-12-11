using GimXSoft.Api.Entities;
using GimXSoft.Api.Services;
using Microsoft.EntityFrameworkCore;

namespace GimXSoft.Api.Data;

public class ApplicationDbContext : DbContext
{
    private readonly ICurrentTenantService? _tenantService;

    public ApplicationDbContext(DbContextOptions<ApplicationDbContext> options, ICurrentTenantService? tenantService = null)
        : base(options)
    {
        _tenantService = tenantService;
    }

    public DbSet<Tenant> Tenants => Set<Tenant>();
    public DbSet<Branch> Branches => Set<Branch>();
    public DbSet<PlatformSaaSInvoice> PlatformSaaSInvoices => Set<PlatformSaaSInvoice>();
    public DbSet<User> Users => Set<User>();
    public DbSet<Member> Members => Set<Member>();
    public DbSet<MembershipPlan> MembershipPlans => Set<MembershipPlan>();
    public DbSet<MemberSubscription> MemberSubscriptions => Set<MemberSubscription>();
    public DbSet<Lead> Leads => Set<Lead>();
    public DbSet<LeadActivity> LeadActivities => Set<LeadActivity>();
    public DbSet<AttendanceRecord> AttendanceRecords => Set<AttendanceRecord>();
    public DbSet<PaymentTransaction> PaymentTransactions => Set<PaymentTransaction>();
    public DbSet<TrainerProfile> TrainerProfiles => Set<TrainerProfile>();
    public DbSet<TrainerSession> TrainerSessions => Set<TrainerSession>();
    public DbSet<WorkoutPlan> WorkoutPlans => Set<WorkoutPlan>();
    public DbSet<AuditLog> AuditLogs => Set<AuditLog>();
    public DbSet<WhatsAppMessage> WhatsAppMessages => Set<WhatsAppMessage>();
    public DbSet<WhatsAppTemplate> WhatsAppTemplates => Set<WhatsAppTemplate>();
    public DbSet<WhatsAppTriggerRule> WhatsAppTriggerRules => Set<WhatsAppTriggerRule>();
    public DbSet<WhatsAppIntegration> WhatsAppIntegrations => Set<WhatsAppIntegration>();
    public DbSet<WhatsAppConsent> WhatsAppConsents => Set<WhatsAppConsent>();
    public DbSet<WhatsAppSuppression> WhatsAppSuppressions => Set<WhatsAppSuppression>();
    public DbSet<ScheduledMessage> ScheduledMessages => Set<ScheduledMessage>();
    public DbSet<WhatsAppCampaign> WhatsAppCampaigns => Set<WhatsAppCampaign>();
    public DbSet<WhatsAppCampaignRecipient> WhatsAppCampaignRecipients => Set<WhatsAppCampaignRecipient>();
    public DbSet<WhatsAppWebhookLog> WhatsAppWebhookLogs => Set<WhatsAppWebhookLog>();
    public DbSet<Exercise> Exercises => Set<Exercise>();
    public DbSet<ExerciseCategory> ExerciseCategories => Set<ExerciseCategory>();
    public DbSet<WorkoutTemplate> WorkoutTemplates => Set<WorkoutTemplate>();
    public DbSet<MemberWorkoutSchedule> MemberWorkoutSchedules => Set<MemberWorkoutSchedule>();
    public DbSet<WorkoutCompletion> WorkoutCompletions => Set<WorkoutCompletion>();
    public DbSet<MemberMeasurement> MemberMeasurements => Set<MemberMeasurement>();
    public DbSet<MemberFitnessBaseline> MemberFitnessBaselines => Set<MemberFitnessBaseline>();
    public DbSet<MemberOnboardingJourney> MemberOnboardingJourneys => Set<MemberOnboardingJourney>();
    public DbSet<MemberProgressReview> MemberProgressReviews => Set<MemberProgressReview>();

    // Firebase Cloud Messaging & Notification Engagement Hub Entities
    public DbSet<FirebaseIntegration> FirebaseIntegrations => Set<FirebaseIntegration>();
    public DbSet<MemberDevice> MemberDevices => Set<MemberDevice>();
    public DbSet<NotificationTemplate> NotificationTemplates => Set<NotificationTemplate>();
    public DbSet<NotificationMessage> NotificationMessages => Set<NotificationMessage>();
    public DbSet<NotificationCampaign> NotificationCampaigns => Set<NotificationCampaign>();
    public DbSet<NotificationCampaignRecipient> NotificationCampaignRecipients => Set<NotificationCampaignRecipient>();
    public DbSet<NotificationAutomationRule> NotificationAutomationRules => Set<NotificationAutomationRule>();
    public DbSet<NotificationPreference> NotificationPreferences => Set<NotificationPreference>();
    public DbSet<NotificationConsent> NotificationConsents => Set<NotificationConsent>();
    public DbSet<NotificationSuppression> NotificationSuppressions => Set<NotificationSuppression>();
    public DbSet<NotificationDeliveryAttempt> NotificationDeliveryAttempts => Set<NotificationDeliveryAttempt>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        // Global Query Filters for Strict Multi-Tenant Isolation
        modelBuilder.Entity<Branch>().HasQueryFilter(b => _tenantService == null || !_tenantService.TenantId.HasValue || b.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<User>().HasQueryFilter(u => _tenantService == null || !_tenantService.TenantId.HasValue || u.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<Member>().HasQueryFilter(m => _tenantService == null || !_tenantService.TenantId.HasValue || m.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<MembershipPlan>().HasQueryFilter(p => _tenantService == null || !_tenantService.TenantId.HasValue || p.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<MemberSubscription>().HasQueryFilter(s => _tenantService == null || !_tenantService.TenantId.HasValue || s.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<Lead>().HasQueryFilter(l => _tenantService == null || !_tenantService.TenantId.HasValue || l.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<LeadActivity>().HasQueryFilter(a => _tenantService == null || !_tenantService.TenantId.HasValue || a.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<AttendanceRecord>().HasQueryFilter(ar => _tenantService == null || !_tenantService.TenantId.HasValue || ar.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<PaymentTransaction>().HasQueryFilter(pt => _tenantService == null || !_tenantService.TenantId.HasValue || pt.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<TrainerProfile>().HasQueryFilter(tp => _tenantService == null || !_tenantService.TenantId.HasValue || tp.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<TrainerSession>().HasQueryFilter(ts => _tenantService == null || !_tenantService.TenantId.HasValue || ts.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WorkoutPlan>().HasQueryFilter(wp => _tenantService == null || !_tenantService.TenantId.HasValue || wp.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<AuditLog>().HasQueryFilter(al => _tenantService == null || !_tenantService.TenantId.HasValue || al.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WhatsAppMessage>().HasQueryFilter(wm => _tenantService == null || !_tenantService.TenantId.HasValue || wm.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WhatsAppTemplate>().HasQueryFilter(wt => _tenantService == null || !_tenantService.TenantId.HasValue || wt.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WhatsAppTriggerRule>().HasQueryFilter(wtr => _tenantService == null || !_tenantService.TenantId.HasValue || wtr.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WhatsAppIntegration>().HasQueryFilter(wi => _tenantService == null || !_tenantService.TenantId.HasValue || wi.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WhatsAppConsent>().HasQueryFilter(wc => _tenantService == null || !_tenantService.TenantId.HasValue || wc.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WhatsAppSuppression>().HasQueryFilter(ws => _tenantService == null || !_tenantService.TenantId.HasValue || ws.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<ScheduledMessage>().HasQueryFilter(sm => _tenantService == null || !_tenantService.TenantId.HasValue || sm.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WhatsAppCampaign>().HasQueryFilter(wc => _tenantService == null || !_tenantService.TenantId.HasValue || wc.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WhatsAppCampaignRecipient>().HasQueryFilter(wcr => _tenantService == null || !_tenantService.TenantId.HasValue || wcr.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<Exercise>().HasQueryFilter(ex => _tenantService == null || !_tenantService.TenantId.HasValue || ex.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<ExerciseCategory>().HasQueryFilter(ec => _tenantService == null || !_tenantService.TenantId.HasValue || ec.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WorkoutTemplate>().HasQueryFilter(wt => _tenantService == null || !_tenantService.TenantId.HasValue || wt.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<MemberWorkoutSchedule>().HasQueryFilter(mws => _tenantService == null || !_tenantService.TenantId.HasValue || mws.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<WorkoutCompletion>().HasQueryFilter(wc => _tenantService == null || !_tenantService.TenantId.HasValue || wc.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<MemberMeasurement>().HasQueryFilter(mm => _tenantService == null || !_tenantService.TenantId.HasValue || mm.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<MemberFitnessBaseline>().HasQueryFilter(mfb => _tenantService == null || !_tenantService.TenantId.HasValue || mfb.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<MemberOnboardingJourney>().HasQueryFilter(moj => _tenantService == null || !_tenantService.TenantId.HasValue || moj.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<MemberProgressReview>().HasQueryFilter(mpr => _tenantService == null || !_tenantService.TenantId.HasValue || mpr.TenantId == _tenantService.TenantId);

        // Tenant Query Filters for Notification Engagement Hub
        modelBuilder.Entity<FirebaseIntegration>().HasQueryFilter(fi => _tenantService == null || !_tenantService.TenantId.HasValue || fi.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<MemberDevice>().HasQueryFilter(md => _tenantService == null || !_tenantService.TenantId.HasValue || md.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<NotificationTemplate>().HasQueryFilter(nt => _tenantService == null || !_tenantService.TenantId.HasValue || nt.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<NotificationMessage>().HasQueryFilter(nm => _tenantService == null || !_tenantService.TenantId.HasValue || nm.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<NotificationCampaign>().HasQueryFilter(nc => _tenantService == null || !_tenantService.TenantId.HasValue || nc.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<NotificationCampaignRecipient>().HasQueryFilter(ncr => _tenantService == null || !_tenantService.TenantId.HasValue || ncr.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<NotificationAutomationRule>().HasQueryFilter(nar => _tenantService == null || !_tenantService.TenantId.HasValue || nar.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<NotificationPreference>().HasQueryFilter(np => _tenantService == null || !_tenantService.TenantId.HasValue || np.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<NotificationConsent>().HasQueryFilter(nc => _tenantService == null || !_tenantService.TenantId.HasValue || nc.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<NotificationSuppression>().HasQueryFilter(ns => _tenantService == null || !_tenantService.TenantId.HasValue || ns.TenantId == _tenantService.TenantId);
        modelBuilder.Entity<NotificationDeliveryAttempt>().HasQueryFilter(nda => _tenantService == null || !_tenantService.TenantId.HasValue || nda.TenantId == _tenantService.TenantId);

        // Relationships & Constraints
        modelBuilder.Entity<Tenant>()
            .HasIndex(t => t.Slug)
            .IsUnique();

        modelBuilder.Entity<Member>()
            .HasIndex(m => new { m.TenantId, m.MemberCode })
            .IsUnique();

        modelBuilder.Entity<PaymentTransaction>()
            .HasIndex(p => new { p.TenantId, p.InvoiceNumber })
            .IsUnique();

        modelBuilder.Entity<User>()
            .HasIndex(u => new { u.TenantId, u.Email })
            .IsUnique();

        modelBuilder.Entity<Member>()
            .HasOne(m => m.AssignedTrainer)
            .WithMany()
            .HasForeignKey(m => m.AssignedTrainerId)
            .OnDelete(DeleteBehavior.SetNull);

        modelBuilder.Entity<User>()
            .HasOne(u => u.Member)
            .WithMany()
            .HasForeignKey(u => u.MemberId)
            .OnDelete(DeleteBehavior.SetNull);

        modelBuilder.Entity<WhatsAppWebhookLog>()
            .HasIndex(w => w.EventId)
            .IsUnique();

        // High Precision Financial Decimals
        modelBuilder.Entity<MembershipPlan>()
            .Property(p => p.Price)
            .HasPrecision(18, 2);

        modelBuilder.Entity<MembershipPlan>()
            .Property(p => p.RegistrationFee)
            .HasPrecision(18, 2);

        modelBuilder.Entity<MemberSubscription>()
            .Property(s => s.PricePaid)
            .HasPrecision(18, 2);

        modelBuilder.Entity<MemberSubscription>()
            .Property(s => s.DiscountAmount)
            .HasPrecision(18, 2);

        modelBuilder.Entity<PaymentTransaction>()
            .Property(p => p.Amount)
            .HasPrecision(18, 2);

        modelBuilder.Entity<Lead>()
            .Property(l => l.EstimatedValue)
            .HasPrecision(18, 2);

        modelBuilder.Entity<TrainerProfile>()
            .Property(t => t.HourlyRate)
            .HasPrecision(18, 2);

        // FCM Notification Constraints, Foreign Keys & Indexes
        modelBuilder.Entity<FirebaseIntegration>()
            .HasIndex(f => f.TenantId)
            .IsUnique();

        modelBuilder.Entity<MemberDevice>()
            .HasIndex(d => new { d.TenantId, d.MemberId, d.DeviceIdentifier })
            .IsUnique();

        modelBuilder.Entity<MemberDevice>()
            .HasIndex(d => new { d.TenantId, d.FcmToken });

        modelBuilder.Entity<MemberDevice>()
            .HasIndex(d => new { d.TenantId, d.MemberId, d.IsActive });

        modelBuilder.Entity<NotificationTemplate>()
            .HasIndex(t => new { t.TenantId, t.TemplateCode })
            .IsUnique();

        modelBuilder.Entity<NotificationMessage>()
            .HasIndex(m => new { m.TenantId, m.IdempotencyKey })
            .IsUnique();

        modelBuilder.Entity<NotificationMessage>()
            .HasIndex(m => new { m.TenantId, m.Status, m.NextRetryAtUtc });

        modelBuilder.Entity<NotificationMessage>()
            .HasIndex(m => new { m.TenantId, m.MemberId, m.CreatedAtUtc });

        modelBuilder.Entity<NotificationCampaign>()
            .HasIndex(c => new { c.TenantId, c.IdempotencyKey })
            .IsUnique();

        modelBuilder.Entity<NotificationCampaignRecipient>()
            .HasIndex(r => new { r.TenantId, r.CampaignId, r.MemberId, r.MemberDeviceId });

        modelBuilder.Entity<NotificationAutomationRule>()
            .HasIndex(r => new { r.TenantId, r.WorkflowType, r.BranchId });

        modelBuilder.Entity<NotificationPreference>()
            .HasIndex(p => new { p.TenantId, p.MemberId })
            .IsUnique();

        modelBuilder.Entity<NotificationConsent>()
            .HasIndex(c => new { c.TenantId, c.MemberId })
            .IsUnique();

        modelBuilder.Entity<NotificationSuppression>()
            .HasIndex(s => new { s.TenantId, s.MemberId, s.IsActive });

        modelBuilder.Entity<NotificationDeliveryAttempt>()
            .HasIndex(a => new { a.TenantId, a.NotificationMessageId, a.AttemptNumber });

        modelBuilder.Entity<PlatformSaaSInvoice>()
            .HasIndex(i => i.InvoiceNumber)
            .IsUnique();

        modelBuilder.Entity<PlatformSaaSInvoice>()
            .Property(i => i.Amount)
            .HasPrecision(18, 2);
    }
}

