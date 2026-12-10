using System.Globalization;

namespace Gainer.Api.Sharing;

/// <summary>
/// German formatting of the share page without culture data: comma as decimal separator, dot between thousands, no
/// needless decimals, German month and weekday names.
/// </summary>
internal static class ShareFormat
{
    private static readonly string[] Months =
    [
        "Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November",
        "Dezember",
    ];

    private static readonly string[] ShortMonths =
        ["Jan.", "Feb.", "März", "Apr.", "Mai", "Juni", "Juli", "Aug.", "Sept.", "Okt.", "Nov.", "Dez."];

    private static readonly string[] Weekdays = ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"];

    /// <summary>The value rounded half away from zero to at most <paramref name="decimals" /> places.</summary>
    public static string Number(decimal value, int decimals = 1)
    {
        decimal rounded = decimal.Round(value, decimals, MidpointRounding.AwayFromZero);
        string pattern = decimals == 0 ? "#,##0" : "#,##0." + new string('#', decimals);
        string invariant = rounded.ToString(pattern, CultureInfo.InvariantCulture);
        return invariant.Replace(',', '\u0001').Replace('.', ',').Replace('\u0001', '.');
    }

    public static string Signed(decimal value, int decimals = 1) => Sign(value) + Number(Math.Abs(value), decimals);

    public static string Kg(decimal value) => Number(value) + " kg";

    public static string Kcal(decimal value) => Number(value, 0) + " kcal";

    public static string Grams(decimal value) => Number(value, 0) + " g";

    /// <summary>"9. Januar 2027".</summary>
    public static string Date(DateOnly date) =>
        $"{date.Day}. {Months[date.Month - 1]} {date.Year}";

    /// <summary>"Dienstag, 8. Dezember 2026".</summary>
    public static string LongDate(DateOnly date) => $"{Weekdays[(int)date.DayOfWeek]}, {Date(date)}";

    /// <summary>"8. Dez.".</summary>
    public static string ShortDate(DateOnly date) => $"{date.Day}. {ShortMonths[date.Month - 1]}";

    public static string Time(DateTime local) => local.ToString("HH:mm", CultureInfo.InvariantCulture);

    public static string Minutes(int minutes) => minutes >= 60
        ? $"{minutes / 60} h {minutes % 60:00} min"
        : $"{minutes} min";

    public static string Percent(int value) => Sign(value) + Math.Abs(value) + " %";

    private static string Sign(decimal value) => value switch
    {
        > 0 => "+",
        < 0 => "−",
        _ => string.Empty,
    };
}
