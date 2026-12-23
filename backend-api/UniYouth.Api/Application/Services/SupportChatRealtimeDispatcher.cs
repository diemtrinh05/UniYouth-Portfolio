using Microsoft.AspNetCore.SignalR;
using Microsoft.EntityFrameworkCore;
using UniYouth.Api.Application.Hubs;
using UniYouth.Api.Contracts.DTOs.SupportChat;
using UniYouth.Api.Infrastructure.Data;
using UniYouth.Api.Shared.Constants;

namespace UniYouth.Api.Application.Services
{
    public interface ISupportChatRealtimeDispatcher
    {
        Task DispatchConversationCreatedAsync(SupportConversationDto conversation, CancellationToken cancellationToken = default);
        Task DispatchConversationUpdatedAsync(SupportConversationDto conversation, CancellationToken cancellationToken = default);
        Task DispatchMessageCreatedAsync(SupportMessageDto message, CancellationToken cancellationToken = default);
        Task DispatchMessagesReadAsync(int conversationId, int userId, int readCount, CancellationToken cancellationToken = default);
    }

    public class SupportChatRealtimeDispatcher(
        IHubContext<SupportChatHub> hubContext,
        UniYouthDbContext context) : ISupportChatRealtimeDispatcher
    {
        public Task DispatchConversationCreatedAsync(SupportConversationDto conversation, CancellationToken cancellationToken = default) =>
            SendAsync("support_conversation_created", conversation, null, cancellationToken);

        public Task DispatchConversationUpdatedAsync(SupportConversationDto conversation, CancellationToken cancellationToken = default) =>
            SendAsync("support_conversation_updated", conversation, conversation.ConversationId, cancellationToken);

        public Task DispatchMessageCreatedAsync(SupportMessageDto message, CancellationToken cancellationToken = default) =>
            SendAsync("support_message_created", message, message.ConversationId, cancellationToken);

        public Task DispatchMessagesReadAsync(int conversationId, int userId, int readCount, CancellationToken cancellationToken = default) =>
            SendAsync("support_messages_read",
                new { conversationId, userId, readCount, readAt = DateTime.Now },
                conversationId, cancellationToken);

        private async Task SendAsync(string eventName, object data, int? conversationId, CancellationToken cancellationToken)
        {
            // Check recipients for each event, even for connections created
            // before a staff role was removed or an account was locked.
            var userIds = await context.Users.AsNoTracking()
                .Where(user => user.Status == 1 &&
                    (user.UserRoles.Any(role => role.Role.RoleName == RoleNames.Admin || role.Role.RoleName == RoleNames.CanBo) ||
                     context.SupportConversations.Any(item =>
                         item.ConversationID == conversationId && item.StudentUserID == user.UserID)))
                .Select(user => user.UserID)
                .ToListAsync(cancellationToken);

            if (userIds.Count > 0)
            {
                await hubContext.Clients.Groups(userIds.Select(SupportChatHubGroups.User).ToArray())
                    .SendAsync(eventName, data, cancellationToken);
            }
        }
    }
}
