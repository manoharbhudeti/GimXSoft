using FirebaseAdmin;
using FirebaseAdmin.Messaging;
using GimXSoft.Api.Entities;
using Google.Apis.Auth.OAuth2;

namespace GimXSoft.Api.Services;

public record FcmSendPayload(
    string Title,
    string Body,
    string? ImageUrl = null,
    string? DeepLink = null,
    Dictionary<string, string>? Data = null
);

public record FcmTokenSendResult(
    string Token,
    NotificationDeliveryStatus Status,
    string? FcmMessageId,
    string? ErrorCode,
    string? FailureReason,
    int? HttpStatusCode
);

public interface IFcmSender
{
    bool IsConfigured { get; }
    string ProjectId { get; }
    Task<FcmTokenSendResult> SendSingleAsync(string token, FcmSendPayload payload, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<FcmTokenSendResult>> SendMulticastAsync(IReadOnlyList<string> tokens, FcmSendPayload payload, CancellationToken cancellationToken = default);
}

public class FirebaseAdminFcmSender : IFcmSender
{
    private const int MaxFcmMulticastBatchSize = 500;
    private readonly IConfiguration _configuration;
    private readonly ILogger<FirebaseAdminFcmSender> _logger;
    private readonly object _initLock = new();
    private FirebaseApp? _firebaseApp;
    private bool _initAttempted;
    private string? _initError;

    public FirebaseAdminFcmSender(IConfiguration configuration, ILogger<FirebaseAdminFcmSender> logger)
    {
        _configuration = configuration;
        _logger = logger;
        TryInitializeFirebaseApp();
    }

    public bool IsConfigured => _firebaseApp != null;

    public string ProjectId => _configuration["Firebase:ProjectId"]
        ?? Environment.GetEnvironmentVariable("FIREBASE_PROJECT_ID")
        ?? string.Empty;

    public static string MaskToken(string? token)
    {
        if (string.IsNullOrWhiteSpace(token)) return "[empty]";
        var trimmed = token.Trim();
        if (trimmed.Length <= 12) return "***";
        return $"{trimmed[..6]}...{trimmed[^6..]}";
    }

    private void TryInitializeFirebaseApp()
    {
        if (_initAttempted) return;
        lock (_initLock)
        {
            if (_initAttempted) return;
            _initAttempted = true;

            try
            {
                var existingApp = FirebaseApp.DefaultInstance;
                if (existingApp != null)
                {
                    _firebaseApp = existingApp;
                    return;
                }

                var rawCredentials = _configuration["Firebase:ServiceAccountCredentials"]
                    ?? Environment.GetEnvironmentVariable("FIREBASE_SERVICE_ACCOUNT_CREDENTIALS")
                    ?? Environment.GetEnvironmentVariable("GOOGLE_APPLICATION_CREDENTIALS");

                if (string.IsNullOrWhiteSpace(rawCredentials))
                {
                    _initError = "Firebase Admin credentials not configured. Set Firebase:ServiceAccountCredentials or GOOGLE_APPLICATION_CREDENTIALS.";
                    return;
                }

                GoogleCredential credential;
                var trimmed = rawCredentials.Trim();
                if (trimmed.StartsWith('{'))
                {
                    credential = CredentialFactory.FromJson<ServiceAccountCredential>(trimmed).ToGoogleCredential();
                }
                else if (File.Exists(trimmed))
                {
                    credential = CredentialFactory.FromFile<ServiceAccountCredential>(trimmed).ToGoogleCredential();
                }
                else
                {
                    _initError = "Configured Firebase:ServiceAccountCredentials value is neither valid JSON nor an existing file path.";
                    return;
                }

                var options = new AppOptions
                {
                    Credential = credential,
                    ProjectId = string.IsNullOrWhiteSpace(ProjectId) ? null : ProjectId
                };

                _firebaseApp = FirebaseApp.Create(options);
                _logger.LogInformation("Firebase Admin SDK initialized cleanly for project {ProjectId}.", string.IsNullOrWhiteSpace(ProjectId) ? "(from credential)" : ProjectId);
            }
            catch (Exception ex)
            {
                _initError = $"Firebase Admin SDK initialization failed: {ex.Message}";
                _logger.LogWarning(ex, "Firebase Admin SDK initialization deferred.");
            }
        }
    }

    public async Task<FcmTokenSendResult> SendSingleAsync(
        string token,
        FcmSendPayload payload,
        CancellationToken cancellationToken = default)
    {
        var results = await SendMulticastAsync(new[] { token }, payload, cancellationToken);
        return results[0];
    }

    public async Task<IReadOnlyList<FcmTokenSendResult>> SendMulticastAsync(
        IReadOnlyList<string> tokens,
        FcmSendPayload payload,
        CancellationToken cancellationToken = default)
    {
        if (tokens.Count == 0)
        {
            return Array.Empty<FcmTokenSendResult>();
        }

        TryInitializeFirebaseApp();

        if (_firebaseApp == null)
        {
            var reason = _initError ?? "Firebase Admin SDK is not configured in this environment.";
            return tokens.Select(t => new FcmTokenSendResult(
                t,
                NotificationDeliveryStatus.Failed,
                null,
                "FIREBASE_NOT_CONFIGURED",
                reason,
                null
            )).ToList();
        }

        var messaging = FirebaseMessaging.GetMessaging(_firebaseApp);
        var aggregated = new List<FcmTokenSendResult>(tokens.Count);

        var dataDict = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        if (payload.Data != null)
        {
            foreach (var kv in payload.Data)
            {
                dataDict[kv.Key] = kv.Value;
            }
        }
        if (!string.IsNullOrWhiteSpace(payload.DeepLink))
        {
            dataDict["deepLink"] = payload.DeepLink;
        }
        dataDict["title"] = payload.Title;
        dataDict["body"] = payload.Body;

        foreach (var chunk in tokens.Chunk(MaxFcmMulticastBatchSize))
        {
            var messages = chunk.Select(tok => new Message
            {
                Token = tok,
                Notification = new Notification
                {
                    Title = payload.Title,
                    Body = payload.Body,
                    ImageUrl = string.IsNullOrWhiteSpace(payload.ImageUrl) ? null : payload.ImageUrl
                },
                Data = dataDict,
                Android = new AndroidConfig
                {
                    Priority = Priority.High,
                    Notification = new AndroidNotification
                    {
                        ChannelId = "gimxsoft_alerts",
                        ClickAction = "FLUTTER_NOTIFICATION_CLICK"
                    }
                },
                Apns = new ApnsConfig
                {
                    Aps = new Aps
                    {
                        Sound = "default",
                        MutableContent = true
                    }
                },
                Webpush = !string.IsNullOrWhiteSpace(payload.DeepLink)
                    ? new WebpushConfig
                    {
                        FcmOptions = new WebpushFcmOptions
                        {
                            Link = payload.DeepLink
                        }
                    }
                    : null
            }).ToList();

            try
            {
                var batchResponse = await messaging.SendEachAsync(messages, cancellationToken);
                for (var i = 0; i < chunk.Length; i++)
                {
                    var resp = batchResponse.Responses[i];
                    var tok = chunk[i];
                    if (resp.IsSuccess)
                    {
                        aggregated.Add(new FcmTokenSendResult(
                            tok,
                            NotificationDeliveryStatus.AcceptedByFCM,
                            resp.MessageId,
                            null,
                            null,
                            200
                        ));
                    }
                    else
                    {
                        var mapped = MapFcmException(resp.Exception);
                        _logger.LogWarning(
                            "FCM dispatch failure for token {MaskedToken}: Status={Status}, Code={ErrorCode}",
                            MaskToken(tok),
                            mapped.status,
                            mapped.errorCode
                        );
                        aggregated.Add(new FcmTokenSendResult(
                            tok,
                            mapped.status,
                            null,
                            mapped.errorCode,
                            mapped.reason,
                            mapped.httpStatus
                        ));
                    }
                }
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "FCM multicast batch call failed for {Count} devices.", chunk.Length);
                foreach (var tok in chunk)
                {
                    aggregated.Add(new FcmTokenSendResult(
                        tok,
                        NotificationDeliveryStatus.RetryScheduled,
                        null,
                        "FCM_BATCH_EXCEPTION",
                        ex.Message,
                        503
                    ));
                }
            }
        }

        return aggregated;
    }

    private static (NotificationDeliveryStatus status, string errorCode, string reason, int? httpStatus) MapFcmException(FirebaseMessagingException? ex)
    {
        if (ex == null)
        {
            return (NotificationDeliveryStatus.Failed, "UNKNOWN_ERROR", "Unknown FCM dispatch error.", null);
        }

        var httpStatus = ex.HttpResponse != null ? (int)ex.HttpResponse.StatusCode : (int?)null;
        return ex.MessagingErrorCode switch
        {
            MessagingErrorCode.Unregistered => (NotificationDeliveryStatus.InvalidToken, "UNREGISTERED", "Device FCM token is unregistered or expired.", httpStatus ?? 404),
            MessagingErrorCode.SenderIdMismatch => (NotificationDeliveryStatus.InvalidToken, "SENDER_ID_MISMATCH", "Device token belongs to a different Firebase sender ID.", httpStatus ?? 403),
            MessagingErrorCode.InvalidArgument => (NotificationDeliveryStatus.InvalidToken, "INVALID_ARGUMENT", ex.Message, httpStatus ?? 400),
            MessagingErrorCode.Unavailable => (NotificationDeliveryStatus.RetryScheduled, "UNAVAILABLE", "FCM backend temporarily unavailable.", httpStatus ?? 503),
            MessagingErrorCode.Internal => (NotificationDeliveryStatus.RetryScheduled, "INTERNAL", "FCM internal server error.", httpStatus ?? 500),
            MessagingErrorCode.QuotaExceeded => (NotificationDeliveryStatus.RetryScheduled, "QUOTA_EXCEEDED", "FCM project quota temporarily exceeded.", httpStatus ?? 429),
            MessagingErrorCode.ThirdPartyAuthError => (NotificationDeliveryStatus.Failed, "THIRD_PARTY_AUTH_ERROR", "APNs or WebPush credential rejected by FCM.", httpStatus ?? 401),
            _ => (NotificationDeliveryStatus.Failed, ex.MessagingErrorCode.ToString() ?? "FCM_ERROR", ex.Message, httpStatus)
        };
    }
}
