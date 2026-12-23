using System.Net;
using Microsoft.AspNetCore.Http;
using UniYouth.Api.Shared.Helpers;

namespace UniYouth.Api.Tests;

public class ClientIpHelperTests
{
    [Fact]
    public void UsesTheConnectionAddress()
    {
        var http = new DefaultHttpContext();
        http.Connection.RemoteIpAddress = IPAddress.Parse("::ffff:192.0.2.10");
        Assert.Equal("192.0.2.10", ClientIpHelper.GetClientIpAddress(http));
    }

    [Fact]
    public void AnAbsentConnectionAddressStaysUnknown()
    {
        Assert.Null(ClientIpHelper.GetClientIpAddress(new DefaultHttpContext()));
    }
}
