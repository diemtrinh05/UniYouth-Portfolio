using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using UniYouth.Api.Application.Services;
using UniYouth.Api.Shared.Constants;
using UniYouth.Api.Shared.Extensions;

namespace UniYouth.Api.Application.Hubs
{
    [Authorize]
    public class SupportChatHub : Hub
    {
        private readonly ILogger<SupportChatHub> _logger;
        private readonly ISupportChatService _supportChatService;

        public SupportChatHub(ILogger<SupportChatHub> logger, ISupportChatService supportChatService)
        {
            _logger = logger;
            _supportChatService = supportChatService;
        }

        public override async Task OnConnectedAsync()
        {
            var userId = Context.User?.GetUserId();
            if (userId.HasValue)
            {
                await Groups.AddToGroupAsync(Context.ConnectionId, SupportChatHubGroups.User(userId.Value));
            }

            _logger.LogInformation(
                "Support chat connected: ConnectionId={ConnectionId}, UserID={UserId}",
                Context.ConnectionId,
                userId);

            await base.OnConnectedAsync();
        }

        public async Task JoinConversation(int conversationId)
        {
            var user = Context.User;
            if (user?.GetUserId() is not int userId)
            {
                throw new HubException("Không thể truy cập cuộc trò chuyện.");
            }

            var isStaff = user.IsInRole(RoleNames.Admin) || user.IsInRole(RoleNames.CanBo);
            try
            {
                await _supportChatService.EnsureConversationAccessAsync(
                    conversationId, userId, isStaff, Context.ConnectionAborted);
            }
            catch (Exception exception) when (exception is UnauthorizedAccessException or KeyNotFoundException)
            {
                throw new HubException("Không thể truy cập cuộc trò chuyện.");
            }

            await Groups.AddToGroupAsync(Context.ConnectionId, SupportChatHubGroups.Conversation(conversationId));
        }

        public async Task LeaveConversation(int conversationId)
        {
            await Groups.RemoveFromGroupAsync(Context.ConnectionId, SupportChatHubGroups.Conversation(conversationId));
        }
    }

    public static class SupportChatHubGroups
    {
        public static string User(int userId) => $"user:{userId}";

        public static string Conversation(int conversationId) => $"support:conversation:{conversationId}";
    }
}

