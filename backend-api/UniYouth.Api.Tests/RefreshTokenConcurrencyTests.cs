using Microsoft.EntityFrameworkCore;
using UniYouth.Api.Domain.Entities;
using UniYouth.Api.Infrastructure.Data;

namespace UniYouth.Api.Tests;

public class RefreshTokenConcurrencyTests
{
    [Fact]
    public void RefreshTokenRevocationIsAnOptimisticConcurrencyGuard()
    {
        var options = new DbContextOptionsBuilder<UniYouthDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options;
        using var db = new UniYouthDbContext(options);
        var revokedAt = db.Model.FindEntityType(typeof(RefreshToken))!
            .FindProperty(nameof(RefreshToken.RevokedAt))!;
        Assert.True(revokedAt.IsConcurrencyToken);
    }
}
