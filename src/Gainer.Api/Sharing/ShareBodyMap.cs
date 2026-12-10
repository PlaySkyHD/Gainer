using System.Text.Json;

namespace Gainer.Api.Sharing;

/// <summary>
/// The body map of the app as SVG path data, read once from the embedded <c>body-map.json</c> that
/// <c>apps/mobile/tool/export_body_map.dart</c> writes. Layers are listed bottom to top.
/// </summary>
internal sealed record ShareBodyMap(
    int Width,
    int Height,
    IReadOnlyDictionary<string, string> Labels,
    IReadOnlyList<string> Silhouette,
    ShareBodyMapLines AbdominalLines,
    IReadOnlyList<ShareBodyMapView> Views)
{
    private static readonly JsonSerializerOptions JsonOptions = new(JsonSerializerDefaults.Web);
    private static readonly Lazy<ShareBodyMap> Embedded = new(Load);

    public static ShareBodyMap Instance => Embedded.Value;

    /// <summary>The German name of a muscle key; unknown keys stay as they are.</summary>
    public string Label(string muscle) => Labels.GetValueOrDefault(muscle, muscle);

    private static ShareBodyMap Load()
    {
        using Stream stream = typeof(ShareBodyMap).Assembly.GetManifestResourceStream("Gainer.Api.Sharing.body-map.json")
            ?? throw new InvalidOperationException("The embedded body map is missing.");
        return JsonSerializer.Deserialize<ShareBodyMap>(stream, JsonOptions)
            ?? throw new InvalidOperationException("The embedded body map is empty.");
    }
}

/// <summary>Horizontal lines on the belly of the front view, drawn in the body color.</summary>
internal sealed record ShareBodyMapLines(IReadOnlyList<int> Ys, int X1, int X2);

/// <summary>One figure (front or back) shifted by <see cref="OffsetX" />.</summary>
internal sealed record ShareBodyMapView(string View, int OffsetX, IReadOnlyList<ShareBodyMapLayer> Layers);

/// <summary>The SVG path of one muscle in one view.</summary>
internal sealed record ShareBodyMapLayer(string Muscle, string Path);
