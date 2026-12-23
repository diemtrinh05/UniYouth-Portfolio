using System.ComponentModel.DataAnnotations;
using System.Net.Http.Headers;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.WebUtilities;
using UniYouth.Admin.Filters;

namespace UniYouth.Admin.Controllers;

[ServiceFilter(typeof(AdminAuthorizeFilter))]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class AttendanceCorrectionsController(IHttpClientFactory clients) : Controller
{
    public record Correction(int Id, int AttendanceId, string EventName, string MemberName,
        DateTime? OriginalTime, bool? OriginalValidity, string? OriginalInvalidReason,
        bool RequestedValidity, string Reason, byte Status, DateTime CreatedAt,
        DateTime? ReviewedAt, string? Response, int? PreviousPoints, int? UpdatedPoints, byte? EventStatus);
    public record Queue(Correction[] Data, int? NextBeforeId);
    public record QueuePage(Queue? Queue, byte? Status);

    [HttpGet]
    public async Task<IActionResult> Index(byte? status = 0, int? beforeId = null,
        CancellationToken cancellationToken = default)
    {
        var query = new Dictionary<string, string?> { ["status"] = status?.ToString(), ["all"] = status is null ? "true" : null };
        if (beforeId.HasValue)
        {
            query["beforeId"] = beforeId.ToString();
        }
        using var request = CreateRequest(HttpMethod.Get, QueryHelpers.AddQueryString("api/attendance/corrections", query));
        using var response = await clients.CreateClient("AttendanceCorrections").SendAsync(request, cancellationToken);
        if (!response.IsSuccessStatusCode)
        {
            ViewData["QueueError"] = "Không thể tải yêu cầu điều chỉnh. Hãy kiểm tra quyền hoặc thử lại.";
            Response.StatusCode = (int)response.StatusCode;
            return View(new QueuePage(null, status));
        }
        var queue = await response.Content.ReadFromJsonAsync<Queue>(cancellationToken: cancellationToken);
        return View(new QueuePage(queue, status));
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Review(int id, bool approve,
        [Required, StringLength(500)] string responseText, CancellationToken cancellationToken)
    {
        if (!ModelState.IsValid || id <= 0 || string.IsNullOrWhiteSpace(responseText))
        {
            TempData["CorrectionMessage"] = "Nhập phản hồi từ 1 đến 500 ký tự.";
            return RedirectToAction(nameof(Index));
        }
        using var request = CreateRequest(HttpMethod.Post, $"api/attendance/corrections/{id}/decision");
        request.Content = JsonContent.Create(new { approve, response = responseText });
        using var response = await clients.CreateClient("AttendanceCorrections").SendAsync(request, cancellationToken);
        TempData["CorrectionMessage"] = response.IsSuccessStatusCode ? "Đã lưu quyết định xét duyệt." :
            response.StatusCode == System.Net.HttpStatusCode.Conflict
                ? "Yêu cầu hoặc lượt điểm danh đã thay đổi, hoặc sự kiện chưa đóng. Hãy tải lại và đối chiếu."
                : "Không thể lưu quyết định. Kiểm tra quyền hoặc thử lại.";
        return RedirectToAction(nameof(Index));
    }

    private HttpRequestMessage CreateRequest(HttpMethod method, string path)
    {
        var request = new HttpRequestMessage(method, path);
        if (Request.Cookies.TryGetValue("UniYouthAuth", out var token))
        {
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        }
        return request;
    }
}
