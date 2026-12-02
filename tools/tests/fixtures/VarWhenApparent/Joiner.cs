using System.Text;

namespace VarWhenApparent;

// STY-002, Microsoft's C# coding conventions: a variable type is considered clear if it's a new operator, an explicit
// cast, or assignment to a literal value, and var is allowed there, a built-in type included.
/// <summary>A public member of this fixture (STY-008).</summary>
public static class Joiner
{
    /// <summary>A public member of this fixture (STY-008).</summary>
    public static string Join(object first, object second)
    {
        ArgumentNullException.ThrowIfNull(first);
        var address = (Uri)first;
        var separator = (string)second;
        var currentTemperature = 27;
        var builder = new StringBuilder();
        builder.Append(address.Host).Append(separator).Append(currentTemperature);
        return builder.ToString();
    }
}
