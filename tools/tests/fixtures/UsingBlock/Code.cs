namespace UsingBlock;

// STY-007: a simple using declaration where a using block adds nothing (IDE0063).
internal static class Reader
{
    internal static int FirstByte(string path)
    {
        using (FileStream stream = File.OpenRead(path))
        {
            return stream.ReadByte();
        }
    }
}
