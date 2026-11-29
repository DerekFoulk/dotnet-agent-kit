namespace NullableViolation;

internal static class Lookup
{
    internal static int Length()
    {
        string name = null;
        return name.Length;
    }
}
