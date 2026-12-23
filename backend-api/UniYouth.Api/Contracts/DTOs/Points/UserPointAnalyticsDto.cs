namespace UniYouth.Api.Contracts.DTOs.Points;

public record MonthlyPointTotalDto(int Month, long Points);
public record CategoryPointTotalDto(int CategoryId, string CategoryName, long Points);
public record UserPointAnalyticsDto(
    int Year,
    long TotalPoints,
    IReadOnlyList<MonthlyPointTotalDto> Months,
    IReadOnlyList<CategoryPointTotalDto> Categories);
