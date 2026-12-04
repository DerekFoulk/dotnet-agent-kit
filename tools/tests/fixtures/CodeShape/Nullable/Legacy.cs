namespace Nullable;

#nullable disable
internal sealed class Legacy
{
    private string? _text;

    public int Length() => _text!.Length;
}
