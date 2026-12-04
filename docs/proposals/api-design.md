---
topic: api-design
proposals:
  - id: API-002
    statement: "Every HTTP API error response is Problem Details (RFC 9457), through AddProblemDetails, UseExceptionHandler and UseStatusCodePages; a client error such as malformed input stays a 400 in every environment; and outside Development, Staging included, a 500 never carries the exception's message or stack."
    why: "It proposes one error format for every error, and the kit's reach beyond Microsoft's words. Microsoft's error-handling page only describes Problem Details (\"not the only response format to describe an HTTP API error, however, they are commonly used\"). That custom exception handlers keep a client error's 400 is API-014's (should), and not sharing detailed exception information in production API-010's (must), where the production 500 checks now sit. The owner accepted it on 2026-11-09 only in a blanket answer to a table of recommendations, so it was a rule until 2026-11-29 (ADR-0090 decision 17). The sample's and the shared host checks' Problem Details format tests still fail until they're changed to warn."
    strength: must
    sources: ["ADR-0038", "https://www.rfc-editor.org/rfc/rfc9457, retrieved 2026-11-07", "https://learn.microsoft.com/aspnet/core/fundamentals/error-handling-api?view=aspnetcore-10.0, retrieved 2026-11-17"]
    origin:
      - part: "Every HTTP API error response is Problem Details (RFC 9457), through AddProblemDetails, UseExceptionHandler and UseStatusCodePages"
        by: agent
        proposed: "2026-11-08, ADR-0038 (auto mode)"
      - part: "A client error such as malformed input stays a 400 in every environment"
        by: agent
        proposed: "2026-11-08, ADR-0038 review 1 (commit 85f96874)"
      - part: "Outside Development, Staging included, a 500 never carries the exception's message or stack, further than API-010"
        by: agent
        proposed: "2026-11-08, ADR-0038 (auto mode)"
  - id: API-003
    statement: "An HTTP API describes itself with the built-in OpenAPI document (Microsoft.AspNetCore.OpenApi) and typed results; the document is mapped in Development only; and a contract test snapshots the document, so every change to the API shows in review."
    why: "It proposes the built-in document as the API's contract. Microsoft documents the built-ins but doesn't direct their use, and its overview page only describes the template's restriction of the endpoint to Development, with no directive word. That any UI for the document is enabled in Development only is API-009's (should). The owner accepted it on 2026-11-09 only in a blanket answer, so it was a rule until 2026-11-29 (ADR-0090 decision 17). OpenApiTests and ContractTypeTests still fail until they're changed to warn; TST-003 holds the test matrix part."
    strength: must
    sources: ["ADR-0038", "https://learn.microsoft.com/aspnet/core/fundamentals/openapi/overview?view=aspnetcore-10.0, retrieved 2026-11-17"]
    origin:
      - part: "An HTTP API describes itself with the built-in OpenAPI document (Microsoft.AspNetCore.OpenApi) and typed results"
        by: agent
        proposed: "2026-11-08, ADR-0038 (auto mode)"
      - part: "The document is mapped in Development only"
        by: agent
        proposed: "2026-11-08, ADR-0038 (auto mode)"
      - part: "A contract test snapshots the document, so every change to the API shows in review"
        by: agent
        proposed: "2026-11-08, ADR-0038 (auto mode)"
  - id: API-004
    statement: "Every HTTP endpoint that lists a collection caps limit at 100 and offset at 10,000, and answers an object with the page's items and a nextLink, which is null on the last page the offset cap allows as well as on the last page."
    why: "It proposes the kit's numbers and response shape for paging. Paging in the data store, in a deterministic order, with limit and offset, a meaningful default such as 25, an upper limit to consider, and a next link null on the last page are API-011's (should), where the sample's paging checks now sit. 100 and 10,000 are the kit's own numbers (ADR-0038). The owner accepted it on 2026-11-09 only in a blanket answer, so it was a rule until 2026-11-29 (ADR-0090 decision 17)."
    strength: must
    sources: ["ADR-0038", "https://learn.microsoft.com/azure/architecture/best-practices/api-design#implement-data-pagination-and-filtering, retrieved 2026-11-17", "https://learn.microsoft.com/azure/architecture/best-practices/api-implementation#handling-large-requests-and-responses, retrieved 2026-11-17", "https://learn.microsoft.com/sql/connect/ado-net/sql/compare-guid-uniqueidentifier-values, retrieved 2026-11-08"]
    origin:
      - part: "Limit at most 100"
        by: agent
        proposed: "2026-11-08, ADR-0038 (auto mode)"
      - part: "Offset at most 10,000"
        by: agent
        proposed: "2026-11-08, ADR-0038 (auto mode)"
      - part: "The response is an object with the page's items, and nextLink is also null on the last page the offset cap allows"
        by: agent
        proposed: "2026-11-08, ADR-0038 (auto mode)"
---

# API design proposals

Agents' proposals for `docs/standards/api-design.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
