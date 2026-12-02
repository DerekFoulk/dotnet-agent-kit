---
topic: communication
rules:
  - id: COM-001
    statement: "Give the developer your recommendation on the decisions you bring them, throughout the work: lead every question or proposal with one recommendation and a one-line reason, and list options only when the answer depends on the developer's personal preference."
    why: "The owner asked for agents' recommendations throughout a project (\"I would love your recommendations on things like this throughout the project\"), after options without one left him to research and decide alone. The form an agent added, one recommendation with a one-line reason and options only for his personal preference, was proposal COM-008 from 2026-11-29; the owner adopted it into this rule in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), confirmed on 2026-12-02 (ADR-0103), and COM-008 retired."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Give the owner the agent's recommendations on decisions, throughout the work"
        by: owner
        words: "I would love your recommendations on things like this throughout the project."
        said: "2026-10-25, StarCitizenCcuTool session 7d44c7a2"
      - part: "It's a kit default, a must"
        by: agent
        words: "I think they're all something that are my preferences- but I don't think that disqualifies them from being kit defaults... let's consider The rule of ten (CRF-012) a personal preference, then use the rest as kit defaults."
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), relayed to PR 169's session"
      - part: "Lead every question or proposal with one recommendation and a one-line reason"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "List options only when the answer depends on the owner's personal preference"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-10-25", "owner, 2026-11-29", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool; scored on every practice task (practice/)"
    scope: core
    paths: ["**"]
  - id: COM-004
    statement: "Say in one line what a command or script does before running it, and run it yourself whenever you can instead of handing it to the developer."
    why: "Commands were handed over instead of run many times in two projects, and the owner asked one-off questions (\"First of all- what are we doing with these scripts?\", \"Will you please try running that again (for me)?\", 2026-10-31); the standing rule is an agent's. It had no authority parts. The owner adopted it as a kit default in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Say in one line what a command or script does before running it"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3 and ADR-0011"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "Run it yourself whenever you can instead of handing it to the owner"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3 and ADR-0011"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["ADR-0011", "owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool"
    scope: core
    paths: ["**"]
  - id: COM-006
    statement: "Make an improvement now when it is cheap, instead of deferring it."
    why: "The owner asked about single items (\"Can we do that now?\", 2026-10-26; \"Are you going to fix it now?\", 2026-11-10), and an agent made that a standing rule. It had no authority parts. The owner adopted it as a kit default in the agent-rules sort on 2026-11-30 (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103)."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Make an improvement now when it is cheap, instead of deferring it"
        by: agent
        proposed: "2026-11-01, the kit's brief §6.4 (harvest O14)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool"
    scope: core
    paths: ["**"]
  - id: COM-002
    statement: "On first use, explain any term, tool or document the owner hasn't used himself, in plain words with an example; refer to documents by path, never by a nickname."
    why: "Unexplained terms and made-up names were corrected more than five times across three projects, but each time by a one-off request (of a term he didn't know: \"Please explain.\", 2026-10-30); the standing rule is an agent's. It had no authority parts. In the agent-rules sort on 2026-11-30 the owner adopted it as his own personal preference, not a kit default, (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103). Like CRF-012, it's a should here until a developer's own preferences file (ADR-0091) can hold it."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    origin:
      - part: "Explain any term, tool or document the owner hasn't used himself, on first use, in plain words with an example"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
      - part: "Refer to documents by path, never by a nickname"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool"
    scope: core
    paths: ["**"]
  - id: COM-003
    statement: "When the owner answers a batch of questions, restate them with his answers as a table."
    why: "It confirms each answer was understood before work depends on it. The rule is an agent's alone, with no words of the owner's. It had no authority parts. In the agent-rules sort on 2026-11-30 the owner adopted it as his own personal preference, not a kit default, (\"Yes, apply it\"), and confirmed on 2026-12-02 that it counts (ADR-0103). Like CRF-012, it's a should here until a developer's own preferences file (ADR-0091) can hold it."
    layer: owner
    basis: preference
    status: accepted
    strength: should
    origin:
      - part: "Restate a batch of his answers as a table"
        by: agent
        proposed: "2026-11-01, the kit's brief (harvest O12)"
        words: "Yes, apply it"
        approved: "2026-11-30, kit session local_35834b75 (Kit machine setup and handoff), the agent-rules sort (ADR-0103); on 2026-12-02 he confirmed it adopts each rule in it: \"Yes, it counts\""
    sources: ["owner, 2026-11-30", "owner, 2026-12-02", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool"
    scope: core
    paths: ["**"]
  - id: COM-008
    statement: "Lead every question or proposal with one recommendation and a one-line reason; list options only when the answer depends on the owner's personal preference."
    why: "Retired 2026-11-30: the owner adopted it into COM-001 in the agent-rules sort (ADR-0103), which states it (CRF-003)."
    layer: owner
    basis: preference
    status: retired
    sources: ["owner, 2026-11-30", "ADR-0103"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "none: retired; COM-001 holds it"
    scope: core
    paths: ["**"]
---

# Communication

How agents talk to the owner. Two rules are his: COM-001, a recommendation on each decision, and COM-007, every question asked in the chat. The rest grew from his feedback (brief §1, themes 5–8), but in an agent's words, so on 2026-11-29 they became proposals (ADR-0090 decision 17), and on 2026-11-30 the owner sorted them (ADR-0103): COM-004 and COM-006 are kit defaults here, COM-002 and COM-003 his own preferences at should, the form of a recommendation (COM-008) joined COM-001, and COM-005, COM-007 and COM-009 are agent rules in `docs/standards/agent-rules.md`. No tool can check a conversation, so these rules are advisory; the practice tasks are to score COM-001 on every run (checkpoint §4).

## In practice

- **A question:** "Should the import accept CSV only? Recommended: yes, because every source you named exports CSV. JSON can come later without breaking anything."
- **A pull request question:** the PR's "For the owner" section says "Should new apps get SHA pinning too?", and the same question, with its recommendation, goes to the owner in the chat.
