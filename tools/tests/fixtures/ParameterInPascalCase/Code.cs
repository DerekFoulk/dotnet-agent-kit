namespace ParameterInPascalCase;

// STY-007: parameters are camelCase (IDE1006). Internal, so nothing but IDE1006 fires (no CS1591 for a public member
// without XML comments).
internal static class Greeter
{
    internal static string Greet(string Name)
    {
        ArgumentNullException.ThrowIfNull(Name);
        return "Hello, " + Name;
    }
}
