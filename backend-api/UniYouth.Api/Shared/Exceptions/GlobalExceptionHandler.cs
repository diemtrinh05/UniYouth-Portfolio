using System.Diagnostics;
using Microsoft.AspNetCore.Diagnostics;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using UniYouth.Api.Contracts.DTOs.Common;

namespace UniYouth.Api.Shared.Exceptions
{
    public sealed class GlobalExceptionHandler : IExceptionHandler
    {
        private readonly ILogger<GlobalExceptionHandler> _logger;
        public GlobalExceptionHandler(ILogger<GlobalExceptionHandler> logger)
        {
            _logger = logger;
        }

        public async ValueTask<bool> TryHandleAsync(
            HttpContext httpContext,
            Exception exception,
            CancellationToken cancellationToken)
        {
            var acceptHeader = httpContext.Request.Headers.Accept.ToString();
            var wantsProblemDetails =
                acceptHeader.Contains("application/problem+json", StringComparison.OrdinalIgnoreCase);

            var (statusCode, title) = exception switch
            {
                ConflictException => (StatusCodes.Status409Conflict, "Conflict"),
                KeyNotFoundException => (StatusCodes.Status404NotFound, "Not Found"),
                UnauthorizedAccessException => (StatusCodes.Status403Forbidden, "Forbidden"),
                ArgumentException => (StatusCodes.Status400BadRequest, "Bad Request"),
                InvalidOperationException => (StatusCodes.Status400BadRequest, "Bad Request"),
                DbUpdateException => (StatusCodes.Status409Conflict, "Conflict"),
                _ => (StatusCodes.Status500InternalServerError, "Internal Server Error")
            };

            if (statusCode >= 500)
            {
                _logger.LogError(exception, "Unhandled exception. TraceId={TraceId}", httpContext.TraceIdentifier);
            }
            else
            {
                _logger.LogWarning(exception, "Handled exception ({StatusCode}). TraceId={TraceId}", statusCode, httpContext.TraceIdentifier);
            }

            var traceId = Activity.Current?.Id ?? httpContext.TraceIdentifier;
            var message = exception switch
            {
                DbUpdateException => "Không thể lưu thay đổi do xung đột dữ liệu.",
                _ when statusCode >= 500 => "Đã xảy ra lỗi hệ thống. Vui lòng thử lại sau.",
                _ => exception.Message
            };

            if (!wantsProblemDetails)
            {
                httpContext.Response.StatusCode = statusCode;
                httpContext.Response.ContentType = "application/json";
                httpContext.Response.Headers["X-Trace-Id"] = traceId;

                await httpContext.Response.WriteAsJsonAsync(
                    new ApiResponseDto<object>
                    {
                        Success = false,
                        Message = message,
                        Data = new { traceId }
                    },
                    cancellationToken);

                return true;
            }

            var problemDetails = new ProblemDetails
            {
                Status = statusCode,
                Title = title,
                Instance = httpContext.Request.Path,
                Detail = message
            };

            problemDetails.Extensions["traceId"] = traceId;

            httpContext.Response.StatusCode = statusCode;
            httpContext.Response.ContentType = "application/problem+json";
            await httpContext.Response.WriteAsJsonAsync(problemDetails, cancellationToken);

            return true;
        }
    }
}

