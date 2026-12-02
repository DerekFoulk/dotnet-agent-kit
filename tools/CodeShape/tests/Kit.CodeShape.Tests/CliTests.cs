using System.Text.Json;

namespace Kit.CodeShape.Tests;

// The command line reads a manifest of each project's source files, as Test-CodeShape.ps1 writes it, and prints
// each finding in MSBuild's error format, which setup-dotnet's problem matcher turns into a PR annotation.
public sealed class CliTests : IDisposable
{
    private readonly DirectoryInfo _folder = Directory.CreateTempSubdirectory("codeshape-");

    public void Dispose() => _folder.Delete(recursive: true);

    [Fact]
    public void EachFindingIsPrintedInMSBuildsErrorFormatAndTheRunFails()
    {
        string deep = Write("Deep.cs", """
            class Deep
            {
                void Run(int a)
                {
                    if (a > 0) { if (a > 1) { if (a > 2) { if (a > 3) { if (a > 4) { a++; } } } } }
                }
            }
            """);
        string project = Path.Join(_folder.FullName, "App.csproj");

        (int exitCode, string output) = Run(new { name = project, defines = Array.Empty<string>(), files = new[] { deep } });

        exitCode.Should().Be(1);
        output.Should().Be(
            $"{deep}(5,74): error CRF011: Run nests 5 levels deep; the limit is 3 (CRF-011). [{project}]{Environment.NewLine}");
    }

    // A finding names the rule it breaks in the error code, so STY-013's, STY-024's and STY-025's findings aren't reported as CRF-011's.
    [Fact]
    public void AFindingCarriesItsOwnRulesCode()
    {
        string legacy = Write("Legacy.cs", "#nullable disable\nclass Legacy { }\n");
        string project = Path.Join(_folder.FullName, "App.csproj");

        (int exitCode, string output) = Run(new { name = project, defines = Array.Empty<string>(), files = new[] { legacy } });

        exitCode.Should().Be(1);
        output.Should().StartWith($"{legacy}(1,1): error STY013: #nullable changes");
    }

    [Fact]
    public void ARunWithNoFindingsSaysSoAndPasses()
    {
        string tidy = Write("Tidy.cs", "class Tidy { void Run() { } }");

        (int exitCode, string output) = Run(new { name = "App.csproj", defines = Array.Empty<string>(), files = new[] { tidy } });

        exitCode.Should().Be(0);
        output.Should().Be($"Code shape (CRF-011, STY-013, STY-024, STY-025): 1 project, 1 file, no findings.{Environment.NewLine}");
    }

    // Test-Duplication.ps1 hands the duplicate finder the same hand-written files, so generated code is skipped by
    // one rule in one place (CRF-003).
    [Fact]
    public void WithFilesItListsEachHandWrittenFileAndChecksNothing()
    {
        string tidy = Write("Tidy.cs", "class Tidy { }");
        string generated = Write("Tidy.g.cs", "class Generated { }");
        string manifest = Path.Join(_folder.FullName, "manifest.json");
        File.WriteAllText(manifest, JsonSerializer.Serialize(new[] { new { name = "App.csproj", defines = Array.Empty<string>(), files = new[] { tidy, generated } } }));
        using StringWriter output = new();

        int exitCode = Cli.Run(["--files", manifest], output);

        exitCode.Should().Be(0);
        output.ToString().Should().Be($"{tidy}{Environment.NewLine}");
    }

    // GAP-025: the sample compiles one test source file into two test projects. Listed twice, the duplicate finder
    // would read it twice and report the file as a copy of itself.
    [Fact]
    public void WithFilesItListsAFileTwoProjectsCompileOnce()
    {
        string shared = Write("Shared.cs", "class Shared { }");
        string manifest = Path.Join(_folder.FullName, "manifest.json");
        File.WriteAllText(manifest, JsonSerializer.Serialize(new[]
        {
            new { name = "A.csproj", defines = Array.Empty<string>(), files = new[] { shared } },
            new { name = "B.csproj", defines = Array.Empty<string>(), files = new[] { shared } },
        }));
        using StringWriter output = new();

        int exitCode = Cli.Run(["--files", manifest], output);

        exitCode.Should().Be(0);
        output.ToString().Should().Be($"{shared}{Environment.NewLine}");
    }

    [Fact]
    public void WithoutAManifestItSaysHowToRunIt()
    {
        using StringWriter output = new();

        int exitCode = Cli.Run([], output);

        exitCode.Should().Be(2);
        output.ToString().Should().Be($"Usage: Kit.CodeShape [--files] <manifest.json>{Environment.NewLine}");
    }

    [Fact]
    public void TwoArgumentsWithoutFilesFirstAreAMistake()
    {
        using StringWriter output = new();

        int exitCode = Cli.Run(["--list", "manifest.json"], output);

        exitCode.Should().Be(2);
        output.ToString().Should().StartWith("Usage:");
    }

    [Fact]
    public void ItCountsEveryProjectAndFile()
    {
        string one = Write("One.cs", "class One { }");
        string two = Write("Two.cs", "class Two { }");

        (int exitCode, string output) = Run(
            new { name = "A.csproj", defines = Array.Empty<string>(), files = new[] { one } },
            new { name = "B.csproj", defines = Array.Empty<string>(), files = new[] { two } });

        exitCode.Should().Be(0);
        output.Should().Be($"Code shape (CRF-011, STY-013, STY-024, STY-025): 2 projects, 2 files, no findings.{Environment.NewLine}");
    }

    [Fact]
    public void AnEmptyManifestChecksNothing()
    {
        string manifest = Path.Join(_folder.FullName, "manifest.json");
        File.WriteAllText(manifest, "null");
        using StringWriter output = new();

        int exitCode = Cli.Run([manifest], output);

        exitCode.Should().Be(0);
        output.ToString().Should().Be($"Code shape (CRF-011, STY-013, STY-024, STY-025): 0 projects, 0 files, no findings.{Environment.NewLine}");
    }

    private string Write(string name, string text)
    {
        string path = Path.Join(_folder.FullName, name);
        File.WriteAllText(path, text);
        return path;
    }

    private (int ExitCode, string Output) Run(params object[] projects)
    {
        string manifest = Path.Join(_folder.FullName, "manifest.json");
        File.WriteAllText(manifest, JsonSerializer.Serialize(projects));
        using StringWriter output = new();
        int exitCode = Cli.Run([manifest], output);
        return (exitCode, output.ToString());
    }
}
