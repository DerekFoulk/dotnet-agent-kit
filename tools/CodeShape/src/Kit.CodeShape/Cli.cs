using System.Text.Json;

namespace Kit.CodeShape;

/// <summary>The command line: Kit.CodeShape [--files] &lt;manifest.json&gt;, where the manifest is a JSON array of
/// <see cref="ProjectFiles"/>. With --files it lists the hand-written files instead of checking them.</summary>
internal static class Cli
{
    private static readonly JsonSerializerOptions s_json = new(JsonSerializerDefaults.Web);

    /// <summary>Checks every project the manifest lists and prints each finding; returns 1 if there are any.</summary>
    public static int Run(IReadOnlyList<string> args, TextWriter output)
    {
        ArgumentNullException.ThrowIfNull(args);
        ArgumentNullException.ThrowIfNull(output);

        bool listFiles = args.Count == 2 && args[0] == "--files";
        if (args.Count != 1 && !listFiles)
        {
            output.WriteLine("Usage: Kit.CodeShape [--files] <manifest.json>");
            return 2;
        }

        ProjectFiles[] projects = JsonSerializer.Deserialize<ProjectFiles[]>(File.ReadAllText(args[^1]), s_json) ?? [];
        if (listFiles)
        {
            // Once each: a file linked into two projects would otherwise look to the duplicate finder like a copy.
            foreach (string path in projects.SelectMany(ProjectCheck.HandWritten).Select(file => file.Path).Distinct(StringComparer.Ordinal))
            {
                output.WriteLine(path);
            }

            return 0;
        }

        int findings = 0;
        foreach (ProjectFiles project in projects)
        {
            foreach (Finding finding in ProjectCheck.Check(project))
            {
                // MSBuild's canonical error format, with the project in brackets as setup-dotnet's matcher expects.
                output.WriteLine($"{finding.Path}({finding.Line},{finding.Column}): error {finding.Rule}: {finding.Message} [{project.Name}]");
                findings++;
            }
        }

        if (findings > 0)
        {
            return 1;
        }

        int files = projects.Sum(project => project.Files.Count);
        output.WriteLine($"Code shape (CRF-011, STY-013, STY-024, STY-025): {Count(projects.Length, "project")}, {Count(files, "file")}, no findings.");
        return 0;
    }

    private static string Count(int count, string noun) => count == 1 ? $"1 {noun}" : $"{count} {noun}s";
}
