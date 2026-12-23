using Microsoft.AspNetCore.Http;

namespace UniYouth.Api.Shared.Helpers
{
    public static class ClientIpHelper
    {
        public static string? GetClientIpAddress(HttpContext httpContext)
        {
            // Only trusted Forwarded Headers middleware can replace the transport address.
            var address = httpContext.Connection.RemoteIpAddress;
            return address?.IsIPv4MappedToIPv6 == true ? address.MapToIPv4().ToString() : address?.ToString();
        }
    }
}
