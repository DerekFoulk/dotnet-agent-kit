namespace ArrayInitializer;

// STY-007: a collection expression instead of an array creation (IDE0300).
internal static class Numbers
{
    internal static int Sum()
    {
        int[] values = new int[] { 1, 2, 3 };
        return values.Sum();
    }
}
