---
topic: communication
rules:
  - id: COM-001
    statement: "Give the developer your recommendation on the decisions you bring them, throughout the work."
    why: "The owner asked for agents' recommendations throughout a project (\"I would love your recommendations on things like this throughout the project\"), after options without one left him to research and decide alone. The form an agent added, one recommendation with a one-line reason and options only for his personal preference, moved to proposal COM-008, retired 2026-11-29 by his policy (ADR-0090 decision 17). It stays a must while he checks it (2026-11-29)."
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
    sources: ["owner, 2026-11-30", "owner, 2026-10-25", "owner, 2026-11-29"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool; scored on every practice task (practice/)"
    scope: core
    paths: ["**"]
---

# Communication

How agents talk to the owner. Two rules are his: COM-001, a recommendation on each decision, and COM-007, every question asked in the chat. The rest grew from his feedback (brief §1, themes 5–8), but in an agent's words, so on 2026-11-29 they became proposals in `docs/proposals/communication.md` (ADR-0090 decision 17): COM-002 to COM-006, the form of a recommendation (COM-008) and the merge hold on an unanswered question (COM-009). No tool can check a conversation, so these rules are advisory; the practice tasks are to score COM-001 on every run (checkpoint §4).

## In practice

- **A question:** "Should the import accept CSV only? Recommended: yes, because every source you named exports CSV. JSON can come later without breaking anything."
- **A pull request question:** the PR's "For the owner" section says "Should new apps get SHA pinning too?", and the same question, with its recommendation, goes to the owner in the chat.
