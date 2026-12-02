using System.Text;

namespace ExplicitNew;

// STY-007: a target-typed new where the type is apparent (IDE0090).
internal static class Builder
{
    internal static string Build(string text)
    {
        StringBuilder builder = new StringBuilder();
        builder.Append(text);
        return builder.ToString();
    }
}
