using System.Text.Json;
using UniYouth.Api.Contracts.DTOs.Attendance;

namespace UniYouth.Api.Tests.Attendance;

public class CheckInRequestContractTests
{
    [Theory]
    [InlineData("""{"qrToken":"synthetic","longitude":106}""")]
    [InlineData("""{"qrToken":"synthetic","latitude":10}""")]
    [InlineData("""{"qrToken":"synthetic","latitude":null,"longitude":106}""")]
    public void CoordinatesMustBePresentAndNumeric(string body)
    {
        var options = new JsonSerializerOptions(JsonSerializerDefaults.Web);

        Assert.Throws<JsonException>(() => JsonSerializer.Deserialize<CheckInRequestDto>(body, options));
    }

    [Fact]
    public void ExplicitZeroIsAnActualCoordinate()
    {
        const string body = """{"qrToken":"synthetic","latitude":0,"longitude":0}""";
        var result = JsonSerializer.Deserialize<CheckInRequestDto>(
            body, new JsonSerializerOptions(JsonSerializerDefaults.Web));

        Assert.NotNull(result);
        Assert.Equal(0m, result.Latitude);
        Assert.Equal(0m, result.Longitude);
    }
}
