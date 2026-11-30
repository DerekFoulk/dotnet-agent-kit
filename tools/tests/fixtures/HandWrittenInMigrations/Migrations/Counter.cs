namespace HandWrittenInMigrations.Migrations;

/// <summary>A file of the app's own in a Migrations folder, which dotnet ef didn't write.</summary>
public static class Counter
{
    /// <summary>Counts the characters in a URI's host.</summary>
    /// <param name="text">The URI.</param>
    /// <returns>The length of its host.</returns>
    public static int HostLength(string text)
    {
        var address = Parse(text);
        return address.Host.Length;
    }

    private static Uri Parse(string text) => new(text);
}
