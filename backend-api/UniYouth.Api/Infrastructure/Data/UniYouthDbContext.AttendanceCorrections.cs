using Microsoft.EntityFrameworkCore;
using UniYouth.Api.Domain.Entities;

namespace UniYouth.Api.Infrastructure.Data;

public partial class UniYouthDbContext
{
    public DbSet<AttendanceCorrection> AttendanceCorrections => Set<AttendanceCorrection>();

    private static void ConfigureAttendanceCorrections(ModelBuilder modelBuilder)
    {
        var entity = modelBuilder.Entity<AttendanceCorrection>();
        entity.ToTable("AttendanceCorrections");
        entity.HasOne(row => row.Attendance).WithMany().HasForeignKey(row => row.AttendanceId);
        entity.HasIndex(row => row.AttendanceId).IsUnique().HasFilter("[Status] = 0");
        entity.Property(row => row.Reason).HasMaxLength(500);
        entity.Property(row => row.Response).HasMaxLength(500);
        entity.Property(row => row.OriginalInvalidReason).HasMaxLength(255);
    }
}
