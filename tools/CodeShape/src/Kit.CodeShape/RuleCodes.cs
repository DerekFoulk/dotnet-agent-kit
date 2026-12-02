namespace Kit.CodeShape;

/// <summary>The error code each rule's findings print with, as the command line reports them.</summary>
internal static class RuleCodes
{
    /// <summary>CRF-011's limits.</summary>
    public const string Shape = "CRF011";

    /// <summary>STY-013's end state of a nullable migration: no #nullable directive.</summary>
    public const string NullableDirective = "STY013";

    /// <summary>STY-005, agent rules the owner adopted (2026-11-30): a labelled null-forgiving operator, and no hand-made generated marker.</summary>
    public const string NullableLabel = "STY005";
}
