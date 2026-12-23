namespace UniYouth.Api.Domain.Entities;

public sealed class AttendanceCorrection
{
    public int Id { get; set; }
    public int AttendanceId { get; set; }
    public int RequesterId { get; set; }
    public bool RequestedValidity { get; set; }
    public bool? OriginalValidity { get; set; }
    public string? OriginalInvalidReason { get; set; }
    public string Reason { get; set; } = null!;
    public byte Status { get; set; }
    public DateTime CreatedAt { get; set; }
    public int? ReviewerId { get; set; }
    public DateTime? ReviewedAt { get; set; }
    public string? Response { get; set; }
    public int? PreviousPoints { get; set; }
    public int? UpdatedPoints { get; set; }
    public Attendance Attendance { get; set; } = null!;
}
