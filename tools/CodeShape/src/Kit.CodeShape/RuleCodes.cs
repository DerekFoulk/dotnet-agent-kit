namespace Kit.CodeShape;

/// <summary>The error code each rule's findings print with, as the command line reports them.</summary>
internal static class RuleCodes
{
    /// <summary>CRF-011's limits.</summary>
    public const string Shape = "CRF011";

    /// <summary>STY-013's end state of a nullable migration: no #nullable directive.</summary>
    public const string NullableDirective = "STY013";

    /// <summary>STY-024, a kit default: each null-forgiving operator outside a test project carries a label (STY-005 exempts tests).</summary>
    public const string NullableLabel = "STY024";

    /// <summary>STY-025, an agent rule (ADR-0103): no generated marker on a file a tool didn't write into source.</summary>
    public const string GeneratedMarker = "STY025";
}
