using System.Globalization;
using System.Security.Cryptography;
using System.Text;
using Gainer.Core.Sharing;

namespace Gainer.Api.Sharing;

/// <summary>
/// HTML of the public share pages. Server-rendered from the stored snapshot with raw-string templates; every value goes
/// through <see cref="E" /> (markup characters and quotes). One style and one script, both allowed by their SHA-256 in the CSP; the
/// script only makes the muscle map interactive, without it every value stays in lists and tables. The page loads
/// nothing from other hosts and holds no account data or ids.
/// </summary>
public static partial class SharePage
{
    public const string NotFoundText = "Dieser Link ist nicht mehr gültig.";
    public const string TooManyText = "Zu viele Aufrufe. Bitte gleich noch einmal versuchen.";
    public const string ImagePath = "/s/og.png";

    internal const string Style = """
        :root{color-scheme:light dark;--t0:#2D4A66;--t1:#243C54;--t2:#1C2D41;--t3:#131F2F;--t4:#0A101C;--bg:#EDF0F5;--card:#F4F6FA;--raised:#E4E9F1;--line:#D3DAE5;--text:#0A101C;--muted:#4D586B;--accent:#08705D;--warn:#A33A08;--p:#2F6BDB;--c:#A86A00;--f:#C8336B;--body:#DCE2EA;--outline:#C9D1DD;--idle:#C3CCD8;--l1:#97A6BB;--l2:#56677F;--l3:#0A101C;--l4:#A33A08;--col:rgba(10,16,28,.07)}
        @media (prefers-color-scheme:dark){:root{--t0:#A6BED6;--t1:#B9CCDF;--t2:#CCDAE8;--t3:#DFE7F1;--t4:#F2F5FA;--bg:#06080F;--card:#0E1422;--raised:#172034;--line:#243049;--text:#F2F5FA;--muted:#A3AEC2;--accent:#3DF2A0;--warn:#FF7A3D;--p:#6EA0FF;--c:#FFC247;--f:#E879D9;--body:#1E2A40;--outline:#283247;--idle:#2A3650;--l1:#4F6A86;--l2:#8FA6C2;--l3:#F2F5FA;--l4:#FF7A3D;--col:rgba(242,245,250,.07)}}
        *{box-sizing:border-box}
        html{-webkit-text-size-adjust:100%}
        body{margin:0;background:var(--bg);color:var(--text);font:16px/1.45 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,system-ui,sans-serif;overflow-wrap:anywhere}
        main{max-width:1040px;margin:0 auto;padding:24px 16px 40px}
        .kicker{margin:0;color:var(--accent);font-weight:700;font-size:.8rem;letter-spacing:.06em;text-transform:uppercase}
        h1{margin:.25em 0 .3em;font-size:1.7rem;line-height:1.2}
        h2{margin:0 0 .6em;font-size:1.15rem}
        h3{margin:0 0 .5em;font-size:1rem}
        .sub,.note,small{color:var(--muted)}
        .note{font-size:.9rem;margin:.6em 0 0}
        .findings{margin:.8em 0 0;padding:0;list-style:none;display:flex;flex-wrap:wrap;gap:8px}
        .findings li{background:var(--raised);border-radius:999px;padding:4px 12px;font-size:.9rem}
        .stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin:20px 0;padding:0;list-style:none}
        .stats li{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:12px 14px}
        .stats b{display:block;font-size:1.25rem}
        .stats span{color:var(--muted);font-size:.85rem}
        .grid{display:grid;grid-template-columns:minmax(0,1fr);gap:16px;margin:16px 0}
        @media (min-width:641px){.grid{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}.wide{grid-column:1/-1}}
        .card{background:var(--card);border:1px solid var(--line);border-radius:18px;padding:16px;min-width:0}
        .part{margin-top:28px}
        .scroll{overflow-x:auto}
        table{border-collapse:collapse;width:100%;font-size:.92rem;font-variant-numeric:tabular-nums}
        th,td{text-align:left;padding:6px 8px;border-bottom:1px solid var(--line);white-space:nowrap}
        th{color:var(--muted);font-weight:600}
        tr.w td{color:var(--muted)}
        .rec{color:var(--accent);font-weight:700}
        .map{width:100%;max-width:420px;height:auto;display:block;margin:0 auto}
        .o{fill:none;stroke:var(--outline);stroke-width:3;stroke-linejoin:round}
        .b{fill:var(--body)}
        .ab{stroke:var(--body);stroke-width:2}
        .m{fill:var(--idle);cursor:pointer;transition:fill .15s}
        .l1{fill:var(--l1)}.l2{fill:var(--l2)}.l3{fill:var(--l3)}.l4{fill:var(--l4)}
        .m.on{stroke:var(--accent);stroke-width:3}
        .legend{display:flex;flex-wrap:wrap;gap:12px;margin:12px 0;padding:0;list-style:none;font-size:.85rem;color:var(--muted)}
        .legend svg{width:12px;height:12px;margin-right:6px;vertical-align:-1px}
        .k0{fill:var(--idle)}.k1{fill:var(--l1)}.k2{fill:var(--l2)}.k3{fill:var(--l3)}.k4{fill:var(--l4)}
        .muscles{margin:0;padding:0;list-style:none}
        .muscles li{padding:8px 10px;border-radius:10px;cursor:pointer;transition:background .15s}
        .muscles li.on{background:var(--raised)}
        .muscles li:focus-visible{outline:2px solid var(--accent);outline-offset:-2px}
        .pick{min-height:1.4em;font-weight:600;margin:.4em 0}
        .chart{width:100%;height:auto;display:block}
        .curve{fill:none;stroke:var(--accent);stroke-width:2.5;stroke-linejoin:round}
        .goal{stroke:var(--muted);stroke-dasharray:6 5;stroke-width:1.5}
        .axis{fill:var(--muted);font-size:11px}
        .gl{stroke:var(--line)}
        .train{fill:var(--col)}
        .dot{fill:var(--accent)}
        .bg{fill:var(--raised)}
        .bk{fill:var(--accent)}.bp{fill:var(--p)}.bc{fill:var(--c)}.bf{fill:var(--f)}
        .mark{stroke:var(--text);stroke-width:2}
        .s1{fill:var(--l1)}.s2{fill:var(--l2)}.s3{fill:var(--p)}.s4{fill:var(--c)}.s5{fill:var(--f)}
        .rows{margin:0;padding:0;list-style:none}
        .rows li{display:flex;justify-content:space-between;gap:12px;padding:6px 0;border-bottom:1px solid var(--line)}
        .rows li:last-child{border-bottom:0}
        .rows span:last-child{white-space:nowrap;font-variant-numeric:tabular-nums}
        .barrow{margin:10px 0}
        .barrow svg{width:100%;height:10px;display:block;margin-top:4px}
        .bl{display:flex;justify-content:space-between;gap:12px;font-size:.92rem}
        .sw{width:12px;height:12px;margin-right:6px;vertical-align:-1px}
        h4{margin:1em 0 .3em;font-size:.95rem}
        footer{margin-top:32px;color:var(--muted);font-size:.9rem}
        footer p{margin:.35em 0}
        .notice{max-width:520px;margin:20vh auto 0;padding:0 16px;text-align:center}
        .cal{max-width:420px;margin:0 auto}
        .cn{fill:var(--text);font-size:11px;font-weight:600;paint-order:stroke;stroke:var(--card);stroke-width:3px}
        .band{fill:var(--raised)}
        .pt{fill:var(--l2)}
        polyline.curve{stroke-linecap:round}
        .hl{fill:none;stroke:var(--f);stroke-width:2;stroke-linejoin:round;stroke-linecap:round}
        .hs{fill:var(--col)}
        .hs.r{fill:var(--accent);fill-opacity:.28}
        .ol{fill:none;stroke:var(--l1);stroke-width:1.5;stroke-linejoin:round}
        .ol.hi{stroke:var(--f);stroke-width:3}
        .mini{width:72px;height:24px;vertical-align:middle;margin-right:6px}
        .mini .hl{stroke-width:1.5}
        .hrc{font-size:.85rem}
        .wrap li{flex-wrap:wrap;column-gap:12px;row-gap:2px}
        .wrap span:first-child{min-width:0}
        .rows.wrap span:last-child{white-space:normal}
        .rt{fill:none;stroke-width:4;stroke-linecap:round;stroke-linejoin:round}
        .t0{stroke:var(--t0)}.t1{stroke:var(--t1)}.t2{stroke:var(--t2)}.t3{stroke:var(--t3)}.t4{stroke:var(--t4)}
        .tf0{fill:var(--t0)}.tf1{fill:var(--t1)}.tf2{fill:var(--t2)}.tf3{fill:var(--t3)}.tf4{fill:var(--t4)}
        .tbar{display:block;width:100%;max-width:240px;height:6px;margin:4px 0 0;border-radius:3px}
        .km{fill:var(--card);stroke:var(--text);stroke-width:1.5}
        .kt{fill:var(--text);font-size:10px;font-weight:700}
        .elev{fill:var(--raised);stroke:var(--l2);stroke-width:2;stroke-linejoin:round}
        tr.best td{color:var(--accent);font-weight:700}
        @media (prefers-reduced-motion:reduce){*{transition:none!important;animation:none!important}}
        """;

    internal const string Script = """
        document.querySelectorAll('.mm').forEach(function(c){var p=c.querySelector('.pick');function s(e){var t=e.target.closest?e.target.closest('[data-m]'):null;if(!t||!c.contains(t))return;var m=t.getAttribute('data-m');c.querySelectorAll('[data-m]').forEach(function(x){x.classList.toggle('on',x.getAttribute('data-m')===m)});if(p)p.textContent=t.getAttribute('data-t')}['pointerover','click','focusin'].forEach(function(n){c.addEventListener(n,s)})});
        """;

    internal static readonly string StyleHash = Hash(Style);
    internal static readonly string ScriptHash = Hash(Script);

    /// <summary>The policy of every response under <c>/s/</c>.</summary>
    public static readonly string ContentSecurityPolicy =
        $"default-src 'none'; style-src 'sha256-{StyleHash}'; script-src 'sha256-{ScriptHash}'; " +
        "img-src 'self' data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'";

    /// <summary>The fixed page of every invalid link: unknown, malformed, expired, revoked or of an inactive account.</summary>
    public static string NotFound { get; } = Notice("Link nicht gültig", NotFoundText);

    /// <summary>The fixed page above the page rate limit.</summary>
    public static string TooMany { get; } = Notice("Zu viele Aufrufe", TooManyText);

    /// <summary>The page of a stored snapshot. <paramref name="origin" /> is the configured server address.</summary>
    public static string Render(ShareSnapshot snapshot, SharedPage page, string origin)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        ArgumentNullException.ThrowIfNull(page);
        var body = new StringBuilder();
        if (snapshot.Week is not null)
        {
            SharePageWeek.Write(body, snapshot);
        }
        else if (snapshot.Month is not null)
        {
            SharePageMonth.Write(body, snapshot);
        }
        else if (snapshot.Day is not null)
        {
            SharePageDay.Write(body, snapshot);
        }
        else if (snapshot.Cardio is not null)
        {
            SharePageCardio.WritePage(body, snapshot);
        }
        else
        {
            SharePageWorkout.WritePage(body, snapshot);
        }

        Footer(body, snapshot, page);
        string description = Description(snapshot);
        return $$"""
            <!doctype html>
            <html lang="de">
            <head>
            <meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <meta name="robots" content="noindex, nofollow, noarchive">
            <meta name="referrer" content="no-referrer">
            <meta name="color-scheme" content="light dark">
            <title>{{E(snapshot.Headline)}} · Gainer</title>
            <meta name="description" content="{{E(description)}}">
            <meta property="og:type" content="website">
            <meta property="og:site_name" content="Gainer">
            <meta property="og:title" content="{{E(snapshot.Headline)}}">
            <meta property="og:description" content="{{E(description)}}">
            <meta property="og:image" content="{{E(origin.TrimEnd('/') + ImagePath)}}">
            <meta property="og:image:width" content="1200">
            <meta property="og:image:height" content="630">
            <meta name="twitter:card" content="summary_large_image">
            <style>{{Style}}</style>
            </head>
            <body>
            <main>
            {{body}}
            </main>
            <script>{{Script}}</script>
            </body>
            </html>
            """;
    }

    /// <summary>The value encoded for HTML text and attributes; markup characters are always escaped.</summary>
    internal static string E(string? value) => string.IsNullOrEmpty(value)
        ? string.Empty
        : value
            .Replace("&", "&amp;", StringComparison.Ordinal)
            .Replace("<", "&lt;", StringComparison.Ordinal)
            .Replace(">", "&gt;", StringComparison.Ordinal)
            .Replace("\"", "&quot;", StringComparison.Ordinal)
            .Replace("'", "&#39;", StringComparison.Ordinal);

    /// <summary>The local day the page is about; a week's Monday or a month's first day.</summary>
    internal static DateOnly PageDate(ShareSnapshot snapshot) => snapshot.Day?.Date
        ?? snapshot.Week?.Start
        ?? snapshot.Month?.Start
        ?? DateOnly.FromDateTime(snapshot.Cardio?.StartLocal ?? snapshot.Workouts[0].StartLocal);

    /// <summary>
    /// "Krafttraining · 8. Dezember 2026", "Laufen · 8. Dezember 2026", "Woche · 30. November – 6. Dezember 2026",
    /// "Monat · November 2026".
    /// </summary>
    internal static string Description(ShareSnapshot snapshot)
    {
        if (snapshot.Week is { } week) return "Woche · " + ShareFormat.Range(week.Start, week.Start.AddDays(6));
        if (snapshot.Month is { } month) return "Monat · " + ShareFormat.Month(month.Start);
        if (snapshot.Cardio is { } cardio) return cardio.Activity + " · " + ShareFormat.Date(PageDate(snapshot));
        return (snapshot.Day is not null ? "Tag" : "Krafttraining") + " · " + ShareFormat.Date(PageDate(snapshot));
    }

    private static void Footer(StringBuilder html, ShareSnapshot snapshot, SharedPage page)
    {
        string created = ShareFormat.Date(DateOnly.FromDateTime(Local(page.CreatedAtUtc))) + ", " +
            ShareFormat.Time(Local(page.CreatedAtUtc));
        string until = page.ExpiresAtUtc is { } expires
            ? "bis " + ShareFormat.Date(DateOnly.FromDateTime(Local(expires)))
            : "bis du ihn beendest";
        bool energyHidden = EstimatedEnergyHidden(snapshot);
        (string included, string hidden) = snapshot.Cardio is { } cardio
            ? CardioContents(snapshot.Include, CardioParts(cardio), estimatedEnergyHidden: energyHidden)
            : Contents(snapshot.Include, KindOf(snapshot), estimatedEnergyHidden: energyHidden,
                macroTargetsHidden: MacroTargetsHidden(snapshot));
        string sharedBy = page.DisplayName is { } name ? "Geteilt von " + name : "Geteilt über Gainer";
        html.Append(CultureInfo.InvariantCulture, $$"""
            <footer>
            <p>Momentaufnahme vom {{E(created)}}. Spätere Änderungen erscheinen hier nicht.</p>
            <p>Enthalten: {{E(included)}}</p>
            <p>Ausgeblendet: {{E(hidden)}}</p>
            <p>Sichtbar für alle mit diesem Link, {{E(until)}}. Nicht in Suchmaschinen.</p>
            <p>{{E(sharedBy)}}</p>
            </footer>
            """);
    }

    /// <summary>The snapshot leaves out an estimated energy because body weight is hidden (#930).</summary>
    internal static bool EstimatedEnergyHidden(ShareSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        return snapshot.Workouts.Any(workout => workout.EnergyHidden)
            || snapshot.Week?.Units.Any(unit => unit.EnergyHidden) == true
            || snapshot.Cardio?.EnergyHidden == true;
    }

    /// <summary>The snapshot leaves out the macro targets of a day or period because body weight is hidden (#931).</summary>
    internal static bool MacroTargetsHidden(ShareSnapshot snapshot)
    {
        ArgumentNullException.ThrowIfNull(snapshot);
        return snapshot.Day?.TargetMacrosHidden == true
            || snapshot.Week?.Nutrition?.TargetMacrosHidden == true
            || snapshot.Month?.Nutrition?.TargetMacrosHidden == true;
    }

    /// <summary>The kind of a stored snapshot by its parts.</summary>
    internal static ShareLinkKind KindOf(ShareSnapshot snapshot)
    {
        if (snapshot.Week is not null) return ShareLinkKind.Week;
        if (snapshot.Month is not null) return ShareLinkKind.Month;
        if (snapshot.Cardio is not null) return ShareLinkKind.Cardio;
        return snapshot.Day is not null ? ShareLinkKind.Day : ShareLinkKind.Workout;
    }

    /// <summary>The German name of a kind: "Krafttraining", "Tag", "Woche", "Monat", "Cardio".</summary>
    internal static string KindName(ShareLinkKind kind) => kind switch
    {
        ShareLinkKind.Workout => "Krafttraining",
        ShareLinkKind.Day => "Tag",
        ShareLinkKind.Week => "Woche",
        ShareLinkKind.Month => "Monat",
        _ => "Cardio",
    };

    /// <summary>
    /// The fixed parts of a cardio page that the snapshot holds: the route (without one distance and tempo), splits,
    /// elevation, best efforts and energy.
    /// </summary>
    internal static IReadOnlyList<string> CardioParts(SharedCardioSession cardio)
    {
        ArgumentNullException.ThrowIfNull(cardio);
        List<string> parts = cardio.Route is not null ? ["Strecke"] : ["Distanz", "Tempo"];
        if (cardio.Splits.Count > 0) parts.Add("Splits");
        if (cardio.Elevation is not null) parts.Add("Höhe");
        if (cardio.BestEfforts.Count > 0) parts.Add("Bestzeiten");
        if (cardio.Energy is not null) parts.Add("Energie");
        return parts;
    }

    /// <summary>
    /// The contents of a cardio link: the fixed <paramref name="parts" />, then notes and heart rate. Heart rate is
    /// listed as hidden only when <paramref name="heartRateHidden" /> says so, as for workouts; a left-out estimate
    /// (<paramref name="estimatedEnergyHidden" />) follows the notes.
    /// </summary>
    internal static (string Included, string Hidden) CardioContents(
        ShareLinkInclude include,
        IReadOnlyList<string> parts,
        bool heartRateHidden = false,
        bool estimatedEnergyHidden = false)
    {
        ArgumentNullException.ThrowIfNull(include);
        var included = new List<string>(parts);
        var hidden = new List<string>();
        (include.Notes ? included : hidden).Add("Notizen");
        if (estimatedEnergyHidden) hidden.Add(EstimatedEnergy);
        if (include.HeartRate)
        {
            included.Add("Puls");
        }
        else if (heartRateHidden)
        {
            hidden.Add("Puls");
        }

        return (string.Join(", ", included), hidden.Count == 0 ? "nichts" : string.Join(", ", hidden));
    }

    /// <summary>
    /// The fixed and the chosen content, and what the owner hid. „Puls“ is included when the page shows heart rate. It
    /// is listed as hidden only when <paramref name="heartRateHidden" /> says so: the owner's summary before publishing
    /// names it, the page does not, because the switch exists only with a series and would reveal a heart rate monitor.
    /// A left-out estimate (<paramref name="estimatedEnergyHidden" />) follows body weight, the reason for it (#930), and
    /// left-out macro targets (<paramref name="macroTargetsHidden" />) follow it (#931).
    /// </summary>
    internal static (string Included, string Hidden) Contents(
        ShareLinkInclude include,
        ShareLinkKind kind,
        bool heartRateHidden = false,
        bool estimatedEnergyHidden = false,
        bool macroTargetsHidden = false)
    {
        if (kind is ShareLinkKind.Week or ShareLinkKind.Month)
        {
            return PeriodContents(include, kind == ShareLinkKind.Week, estimatedEnergyHidden, macroTargetsHidden);
        }

        bool isDay = kind == ShareLinkKind.Day;
        var included = new List<string> { "Sätze", "Gewichte", "Muskelübersicht", "Vergleich", "Energie" };
        if (isDay) included.AddRange(["Kalorien", "Makros", "Wasser", "Koffein", "Schritte"]);
        var hidden = new List<string>();
        (include.Notes ? included : hidden).Add("Notizen");
        (include.BodyWeight ? included : hidden).Add("Körpergewicht");
        if (estimatedEnergyHidden) hidden.Add(EstimatedEnergy);
        if (macroTargetsHidden) hidden.Add(MacroTargets);
        if (isDay) (include.Meals ? included : hidden).Add("Mahlzeiten");
        if (include.HeartRate)
        {
            included.Add("Puls");
        }
        else if (heartRateHidden)
        {
            hidden.Add("Puls");
        }

        return (string.Join(", ", included), hidden.Count == 0 ? "nichts" : string.Join(", ", hidden));
    }

    /// <summary>Weeks and months have no notes; the meals switch stands for the protein sources.</summary>
    private static (string Included, string Hidden) PeriodContents(
        ShareLinkInclude include,
        bool isWeek,
        bool estimatedEnergyHidden,
        bool macroTargetsHidden)
    {
        List<string> included = isWeek
            ? ["Training", "Kalorien", "Makros", "Muskelübersicht", "Einheiten"]
            : ["Kalender", "Volumen", "Grundübungen", "Ernährung"];
        var hidden = new List<string>();
        (include.Meals ? included : hidden).Add("Eiweißquellen");
        (include.BodyWeight ? included : hidden).Add("Körpergewicht");
        if (estimatedEnergyHidden) hidden.Add(EstimatedEnergy);
        if (macroTargetsHidden) hidden.Add(MacroTargets);
        return (string.Join(", ", included), hidden.Count == 0 ? "nichts" : string.Join(", ", hidden));
    }

    /// <summary>Listed as hidden when an estimated energy is left out because body weight is hidden (#930).</summary>
    internal const string EstimatedEnergy = "geschätzte Energie";

    /// <summary>Listed as hidden when macro targets are left out because body weight is hidden (#931).</summary>
    internal const string MacroTargets = "Makroziele";

    internal static DateTime Local(DateTime utc) => TimeZoneInfo.ConvertTimeFromUtc(
        DateTime.SpecifyKind(utc, DateTimeKind.Utc), Gainer.Core.Insights.LocalDays.Default);

    private static string Notice(string title, string text) => $$"""
        <!doctype html>
        <html lang="de">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <meta name="robots" content="noindex, nofollow, noarchive">
        <meta name="referrer" content="no-referrer">
        <meta name="color-scheme" content="light dark">
        <title>{{title}} · Gainer</title>
        <style>{{Style}}</style>
        </head>
        <body>
        <main class="notice">
        <p class="kicker">Gainer</p>
        <h1>{{text}}</h1>
        </main>
        </body>
        </html>
        """;

    private static string Hash(string value) => Convert.ToBase64String(SHA256.HashData(Encoding.UTF8.GetBytes(value)));
}
