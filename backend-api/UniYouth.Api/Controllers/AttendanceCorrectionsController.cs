using System.ComponentModel.DataAnnotations;
using System.Data;
using System.Text.Json;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;
using UniYouth.Api.Domain.Entities;
using UniYouth.Api.Infrastructure.Data;
using UniYouth.Api.Shared.Enums;
using UniYouth.Api.Shared.Exceptions;
using UniYouth.Api.Shared.Extensions;

namespace UniYouth.Api.Controllers;

[ApiController]
[Route("api/attendance/corrections")]
public sealed class AttendanceCorrectionsController(UniYouthDbContext db) : ControllerBase
{
    private const byte Pending = 0;
    private const byte Approved = 1;
    private const byte Rejected = 2;
    private const string MemberRoles = "DoanVien,HoiVien";
    private const string ReviewerRoles = "CanBo,Admin";

    public record Submission([Range(1, int.MaxValue)] int AttendanceId,
        [Required] bool? RequestedValidity,
        [Required, StringLength(500)] string Reason);

    public record Decision([Required] bool? Approve,
        [Required, StringLength(500)] string Response);

    [HttpGet("mine")]
    [Authorize(Roles = MemberRoles)]
    public Task<IActionResult> Mine(int? beforeId, CancellationToken cancellationToken) =>
        ListAsync(db.AttendanceCorrections.Where(row => row.RequesterId == User.GetUserId()),
            beforeId, cancellationToken);

    [HttpGet]
    [Authorize(Roles = ReviewerRoles)]
    public async Task<IActionResult> Queue(byte? status = Pending, int? beforeId = null, bool all = false,
        CancellationToken cancellationToken = default)
    {
        if (!TryReviewerScope(out var instituteId))
        {
            return Forbid();
        }
        if (status is > Rejected)
        {
            return BadRequest(new { message = "Trạng thái yêu cầu không hợp lệ." });
        }
        var query = ReviewerRows(instituteId);
        return await ListAsync(!all && status.HasValue ? query.Where(row => row.Status == status) : query,
            beforeId, cancellationToken);
    }

    [HttpPost]
    [Authorize(Roles = MemberRoles)]
    public async Task<IActionResult> Submit(Submission request, CancellationToken cancellationToken)
    {
        var userId = User.GetUserId();
        var attendance = await db.Attendances.AsNoTracking().FirstOrDefaultAsync(
            row => row.AttendanceID == request.AttendanceId && row.UserID == userId, cancellationToken);
        if (attendance is null)
        {
            return NotFound();
        }
        if (attendance.IsValid == request.RequestedValidity)
        {
            throw new ConflictException("Lượt điểm danh đã có trạng thái được yêu cầu.");
        }
        var correction = new AttendanceCorrection
        {
            AttendanceId = attendance.AttendanceID,
            RequesterId = userId,
            RequestedValidity = request.RequestedValidity!.Value,
            OriginalValidity = attendance.IsValid,
            OriginalInvalidReason = attendance.InvalidReason,
            Reason = request.Reason.Trim(),
            Status = Pending,
            CreatedAt = DateTime.UtcNow
        };
        db.AttendanceCorrections.Add(correction);
        try
        {
            await db.SaveChangesAsync(cancellationToken);
        }
        catch (DbUpdateException ex) when (ex.InnerException is SqlException { Number: 2601 or 2627 })
        {
            throw new ConflictException("Lượt điểm danh đang có yêu cầu chờ xử lý.");
        }
        return StatusCode(StatusCodes.Status201Created, new { success = true, data = new { correction.Id } });
    }

    [HttpPost("{id:int}/decision")]
    [Authorize(Roles = ReviewerRoles)]
    public async Task<IActionResult> Review(int id, Decision decision, CancellationToken cancellationToken)
    {
        if (!TryReviewerScope(out var instituteId))
        {
            return Forbid();
        }
        var reviewerId = User.GetUserId();
        return await db.Database.CreateExecutionStrategy().ExecuteAsync<IActionResult>(async () =>
        {
            db.ChangeTracker.Clear();
            await using var transaction = await db.Database.BeginTransactionAsync(
                IsolationLevel.Serializable, cancellationToken);

            var row = await ReviewerRows(instituteId).Include(r => r.Attendance).ThenInclude(a => a.Event)
                .FirstOrDefaultAsync(r => r.Id == id, cancellationToken);
            if (row is null)
            {
                return NotFound();
            }
            if (row.RequesterId == reviewerId)
            {
                return Forbid();
            }
            if (row.Status != Pending)
            {
                throw new ConflictException("Yêu cầu này đã được xử lý.");
            }

            row.ReviewerId = reviewerId;
            row.ReviewedAt = DateTime.UtcNow;
            row.Response = decision.Response.Trim();
            row.Status = decision.Approve == true ? Approved : Rejected;

            if (row.Status == Approved)
            {
                await ApproveAsync(row, reviewerId, cancellationToken);
            }
            else
            {
                WriteAudit(row, null);
            }

            await db.SaveChangesAsync(cancellationToken);
            await transaction.CommitAsync(cancellationToken);
            return Ok(new { success = true, data = new { row.Id, row.Status, row.UpdatedPoints } });
        });
    }

    private async Task ApproveAsync(AttendanceCorrection row, int reviewerId, CancellationToken cancellationToken)
    {
        var attendance = row.Attendance;
        if (attendance.Event.Status != (byte)EventStatus.Closed)
        {
            throw new ConflictException("Đóng sự kiện trước khi áp dụng điều chỉnh, để không còn lượt quét và thử lại đang diễn ra.");
        }
        if (attendance.IsValid != row.OriginalValidity || attendance.InvalidReason != row.OriginalInvalidReason)
        {
            throw new ConflictException("Lượt điểm danh đã thay đổi từ khi gửi yêu cầu. Hãy đối chiếu lại trước khi xử lý.");
        }

        var type = PointTypeEnum.Attendance.ToString();
        var point = await db.ActivityPoints.SingleOrDefaultAsync(ap => ap.EventID == attendance.EventID &&
            ap.UserID == attendance.UserID && ap.PointType == type, cancellationToken);
        var participant = EventRoleTypeEnum.Participant.ToString();
        var configuration = row.RequestedValidity
            ? await db.EventPoints.AsNoTracking().SingleOrDefaultAsync(ep => ep.EventID == attendance.EventID &&
                ep.RoleType == participant, cancellationToken)
            : null;
        row.PreviousPoints = point?.Points ?? 0;
        row.UpdatedPoints = configuration?.Points ?? 0;
        if (point is null && configuration is not null)
        {
            point = new ActivityPoint
            {
                EventID = attendance.EventID,
                UserID = attendance.UserID,
                PointType = type,
                AwardedBy = reviewerId,
                CreatedDate = DateTime.Now
            };
            db.ActivityPoints.Add(point);
        }
        if (point is not null)
        {
            point.EventPointID = configuration?.EventPointID;
            point.Points = row.UpdatedPoints.Value;
        }

        attendance.IsValid = row.RequestedValidity;
        attendance.InvalidReason = row.RequestedValidity ? null : "Điều chỉnh theo quyết định xét duyệt.";
        WriteAudit(row, attendance);
    }

    private void WriteAudit(AttendanceCorrection row, Attendance? changed)
    {
        db.AuditLogs.Add(new AuditLog
        {
            UserID = row.ReviewerId,
            Action = row.Status == Approved ? "ATTENDANCE_CORRECTION_APPROVED" : "ATTENDANCE_CORRECTION_REJECTED",
            TableName = "Attendances",
            RecordID = row.AttendanceId,
            OldValue = changed == null ? null : JsonSerializer.Serialize(new
            {
                IsValid = row.OriginalValidity, InvalidReason = row.OriginalInvalidReason, Points = row.PreviousPoints
            }),
            NewValue = JsonSerializer.Serialize(new
            {
                CorrectionId = row.Id, row.Status, IsValid = changed?.IsValid,
                InvalidReason = changed?.InvalidReason, Points = row.UpdatedPoints
            }),
            CreatedDate = DateTime.Now
        });
    }

    private bool TryReviewerScope(out int? instituteId)
    {
        instituteId = User.IsInRole("Admin") ? null : User.GetInstituteIdOrNull();
        return User.IsInRole("Admin") || instituteId.HasValue;
    }

    private IQueryable<AttendanceCorrection> ReviewerRows(int? instituteId) =>
        db.AttendanceCorrections.Where(row => !instituteId.HasValue || row.Attendance.Event.InstituteID == instituteId);

    private async Task<IActionResult> ListAsync(IQueryable<AttendanceCorrection> query, int? beforeId,
        CancellationToken cancellationToken)
    {
        if (beforeId.HasValue)
        {
            query = query.Where(row => row.Id < beforeId);
        }
        var items = await query.AsNoTracking().OrderByDescending(row => row.Id).Take(21).Select(row => new
        {
            row.Id, row.AttendanceId, row.Attendance.Event.EventName,
            MemberName = row.Attendance.User.FullName, OriginalTime = row.Attendance.CheckInTime,
            row.OriginalValidity, row.OriginalInvalidReason, row.RequestedValidity,
            row.Reason, row.Status,
            CreatedAt = DateTime.SpecifyKind(row.CreatedAt, DateTimeKind.Utc),
            ReviewedAt = row.ReviewedAt.HasValue
                ? DateTime.SpecifyKind(row.ReviewedAt.Value, DateTimeKind.Utc)
                : (DateTime?)null,
            row.Response,
            row.PreviousPoints, row.UpdatedPoints, EventStatus = row.Attendance.Event.Status
        }).ToListAsync(cancellationToken);
        return Ok(new
        {
            success = true,
            data = items.Take(20),
            nextBeforeId = items.Count == 21 ? (int?)items[19].Id : null
        });
    }
}
