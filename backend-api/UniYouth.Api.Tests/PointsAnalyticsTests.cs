using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging.Abstractions;
using UniYouth.Api.Application.Services;
using UniYouth.Api.Domain.Entities;
using UniYouth.Api.Infrastructure.Data;

namespace UniYouth.Api.Tests;

public class PointsAnalyticsTests
{
    [Fact]
    public async Task AnalyticsGroupsNetPointsByEventDateAndCategoryForCurrentUser()
    {
        var options = new DbContextOptionsBuilder<UniYouthDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString()).Options;
        await using var db = new UniYouthDbContext(options);
        db.Users.AddRange(
            new User { UserID = 1, Code = "A", FullName = "A", Email = "a@example.test", PasswordHash = "test" },
            new User { UserID = 2, Code = "B", FullName = "B", Email = "b@example.test", PasswordHash = "test" });
        db.EventTypes.AddRange(
            new EventType { TypeID = 1, TypeName = "Volunteer" },
            new EventType { TypeID = 2, TypeName = "Workshop" });
        db.Events.AddRange(
            new Event { EventID = 1, EventName = "January", EventTypeID = 1, CreatedBy = 1, StartTime = new DateTime(2026, 1, 1) },
            new Event { EventID = 2, EventName = "December", EventTypeID = 2, CreatedBy = 1, StartTime = new DateTime(2026, 12, 31) },
            new Event { EventID = 3, EventName = "Next year", EventTypeID = 1, CreatedBy = 1, StartTime = new DateTime(2027, 1, 1) });
        db.ActivityPoints.AddRange(
            new ActivityPoint { PointID = 1, UserID = 1, EventID = 1, Points = 10 },
            new ActivityPoint { PointID = 2, UserID = 1, EventID = 2, Points = -3 },
            new ActivityPoint { PointID = 3, UserID = 1, EventID = 3, Points = 100 },
            new ActivityPoint { PointID = 4, UserID = 2, EventID = 1, Points = 99 });
        await db.SaveChangesAsync();

        var service = new ActivityPointService(db, NullLogger<ActivityPointService>.Instance);
        var analytics = await service.GetUserPointAnalyticsAsync(1, 2026, CancellationToken.None);
        Assert.Equal(7L, analytics.TotalPoints);
        Assert.Equal(12, analytics.Months.Count);
        Assert.Equal(10L, analytics.Months[0].Points);
        Assert.Equal(0L, analytics.Months[1].Points);
        Assert.Equal(-3L, analytics.Months[11].Points);
        Assert.Equal(new long[] { 10, -3 }, analytics.Categories.Select(category => category.Points));
        var empty = await service.GetUserPointAnalyticsAsync(1, 2025, CancellationToken.None);
        Assert.Empty(empty.Categories);
        Assert.All(empty.Months, month => Assert.Equal(0L, month.Points));
    }
}
