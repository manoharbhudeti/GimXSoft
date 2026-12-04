using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;

namespace GimXSoft.Api.Hubs;

public interface INotificationHubClient
{
    Task NotificationDispatched(object notification);
    Task NotificationStatusUpdated(Guid notificationId, string status, string? fcmMessageId);
    Task CampaignProgressUpdated(Guid campaignId, int acceptedByFcm, int failed, int invalidTokens, int queued, string status);
    Task DeviceRegistryChanged(Guid memberId, string platform, bool isActive);
}

/// <summary>
/// Authenticated real-time SignalR hub for GIMXSOFT Notification &amp; Engagement Hub.
/// Groups are derived strictly from validated JWT claims — never from client arguments.
/// </summary>
[Authorize]
public class NotificationHub : Hub<INotificationHubClient>
{
    public override async Task OnConnectedAsync()
    {
        var tenantClaim = Context.User?.FindFirst("tenant_id")?.Value;
        var memberClaim = Context.User?.FindFirst("member_id")?.Value;

        if (!string.IsNullOrWhiteSpace(tenantClaim))
        {
            await Groups.AddToGroupAsync(Context.ConnectionId, $"Tenant_{tenantClaim}");
            if (!string.IsNullOrWhiteSpace(memberClaim))
            {
                await Groups.AddToGroupAsync(Context.ConnectionId, $"Member_{tenantClaim}_{memberClaim}");
            }
        }

        await base.OnConnectedAsync();
    }
}
