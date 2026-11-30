namespace UsesVar;

public static class Counter
{
    public static int HostLength(string text)
    {
        var address = Parse(text);
        return address.Host.Length;
    }

    private static Uri Parse(string text) => new(text);
}
