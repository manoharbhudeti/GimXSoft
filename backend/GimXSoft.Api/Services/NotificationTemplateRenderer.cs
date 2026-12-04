using System.Net;
using System.Text.RegularExpressions;

namespace GimXSoft.Api.Services;

public record TemplateValidationResult(
    bool IsValid,
    string? ErrorMessage,
    string? SanitizedDeepLink,
    List<string> DetectedVariables,
    List<string> UnsupportedVariables
);

/// <summary>
/// Validates and renders application-managed FCM notification templates.
/// Blocks embedded HTML/scripts, unsafe javascript:/data: links, and unknown syntax.
/// </summary>
public static partial class NotificationTemplateRenderer
{
    public static readonly HashSet<string> SupportedVariables = new(StringComparer.OrdinalIgnoreCase)
    {
        "MemberName",
        "GymName",
        "WorkoutName",
        "TrainerName",
        "MembershipPlan",
        "ExpiryDate",
        "Amount",
        "DaysRemaining"
    };

    private static readonly Regex PlaceholderRegex = PlaceholderPattern();
    private static readonly Regex HtmlOrScriptRegex = HtmlOrScriptPattern();

    public static TemplateValidationResult Validate(string title, string body, string? deepLink, string? imageUrl)
    {
        if (string.IsNullOrWhiteSpace(title) || string.IsNullOrWhiteSpace(body))
        {
            return new TemplateValidationResult(false, "Notification title and body are required.", null, new(), new());
        }

        if (HtmlOrScriptRegex.IsMatch(title) || HtmlOrScriptRegex.IsMatch(body))
        {
            return new TemplateValidationResult(false, "HTML markup, scripts, and event handlers are not permitted in notifications.", null, new(), new());
        }

        string? safeDeepLink = null;
        if (!string.IsNullOrWhiteSpace(deepLink))
        {
            var trimmedLink = deepLink.Trim();
            if (!trimmedLink.StartsWith('/') || trimmedLink.StartsWith("//") || trimmedLink.Contains("javascript:", StringComparison.OrdinalIgnoreCase))
            {
                return new TemplateValidationResult(false, "Deep link must be an internal relative app route starting with '/'.", null, new(), new());
            }
            safeDeepLink = trimmedLink;
        }

        if (!string.IsNullOrWhiteSpace(imageUrl))
        {
            if (!Uri.TryCreate(imageUrl.Trim(), UriKind.Absolute, out var uri) ||
                (uri.Scheme != Uri.UriSchemeHttps && uri.Scheme != Uri.UriSchemeHttp))
            {
                return new TemplateValidationResult(false, "Image URL must be a valid http(s) URL.", null, new(), new());
            }
        }

        var detected = ExtractVariables(title, body);
        var unsupported = detected.Where(v => !SupportedVariables.Contains(v)).ToList();
        if (unsupported.Count > 0)
        {
            return new TemplateValidationResult(
                false,
                $"Unsupported template placeholder(s): {string.Join(", ", unsupported.Select(u => $"{{{{{u}}}}}"))}",
                safeDeepLink,
                detected,
                unsupported
            );
        }

        return new TemplateValidationResult(true, null, safeDeepLink, detected, unsupported);
    }

    public static List<string> ExtractVariables(string title, string body)
    {
        var found = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (Match m in PlaceholderRegex.Matches(title))
        {
            found.Add(m.Groups[1].Value.Trim());
        }
        foreach (Match m in PlaceholderRegex.Matches(body))
        {
            found.Add(m.Groups[1].Value.Trim());
        }
        return found.OrderBy(v => v).ToList();
    }

    public static string RenderText(string templateText, IReadOnlyDictionary<string, string> variables)
    {
        if (string.IsNullOrEmpty(templateText)) return string.Empty;

        return PlaceholderRegex.Replace(templateText, match =>
        {
            var key = match.Groups[1].Value.Trim();
            if (variables.TryGetValue(key, out var val) && !string.IsNullOrWhiteSpace(val))
            {
                // Strip any angle brackets so user data never introduces HTML fragments
                return val.Replace("<", "").Replace(">", "").Trim();
            }
            return match.Value;
        });
    }

    public static string? SanitizeDeepLink(string? deepLink)
    {
        if (string.IsNullOrWhiteSpace(deepLink)) return null;
        var trimmed = WebUtility.HtmlDecode(deepLink.Trim());
        if (!trimmed.StartsWith('/') || trimmed.StartsWith("//") || trimmed.Contains("javascript:", StringComparison.OrdinalIgnoreCase))
        {
            return null;
        }
        return trimmed;
    }

    [GeneratedRegex(@"\{\{\s*([A-Za-z0-9_]+)\s*\}\}")]
    private static partial Regex PlaceholderPattern();

    [GeneratedRegex(@"<\s*/?\s*[a-zA-Z][^>]*>|javascript\s*:|on\w+\s*=", RegexOptions.IgnoreCase)]
    private static partial Regex HtmlOrScriptPattern();
}
