---
topic: communication
rules:
  - id: COM-001
    statement: "Lead every question or proposal with one recommendation and a one-line reason; list options only when the answer depends on the owner's personal preference."
    why: "Options without a recommendation left the owner to research and decide alone, three times in one project."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Give the owner the agent's recommendations"
        by: owner
        words: "Do you have any recommendations on additional ideas, considerations, revisions to my ideas/directions, questions that need to be asked, other factors that I'm not thinking of- anything like that that you could provide to improve the plan (and the final product)?"
        said: "2026-10-26, claude.ai 'Automated stock trading software plan'"
      - part: "Lead every question or proposal with one recommendation and a one-line reason; list options only when the answer depends on his personal preference"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["owner, 2026-11-01", "owner, 2026-10-26"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool; scored on every practice task (practice/)"
    scope: core
    paths: ["**"]
  - id: COM-002
    statement: "On first use, explain any term, tool or document the owner hasn't used himself, in plain words with an example; refer to documents by path, never by a nickname."
    why: "Unexplained terms and made-up names were corrected more than five times across three projects."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Explain a term or document he doesn't know"
        by: owner
        words: "I don't know what \"questionnaire\" your referring to. Please explain."
        said: "2026-10-30, claude.ai 'Molalla Mat Club app'"
      - part: "On first use, in plain words with an example; refer to documents by path, never by a nickname"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["owner, 2026-11-01", "owner, 2026-10-30"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool; scored on every practice task (practice/)"
    scope: core
    paths: ["**"]
  - id: COM-003
    statement: "When the owner answers a batch of questions, restate them with his answers as a table."
    why: "It confirms each answer was understood before work depends on it."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Restate a batch of his answers as a table"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["owner, 2026-11-01"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool; scored on every practice task (practice/)"
    scope: core
    paths: ["**"]
  - id: COM-004
    statement: "Say in one line what a command or script does before running it, and run it yourself whenever you can instead of handing it to the owner."
    why: "Commands were handed over instead of run many times in two projects; the owner asked agents to run things for him."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Say what a command or script does"
        by: owner
        words: "First of all- what are we doing with these scripts?"
        said: "2026-10-31, claude.ai 'Automated stock trading software plan'"
      - part: "Run a command for him"
        by: owner
        words: "Will you please try running that again (for me)?"
        said: "2026-10-31, claude.ai 'Automated stock trading software plan'"
      - part: "The standing rule: say it in one line before running it, and run it yourself whenever you can instead of handing it over"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["owner, 2026-10-31", "ADR-0011"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool; scored on every practice task (practice/)"
    scope: core
    paths: ["**"]
  - id: COM-005
    statement: "Point to a button, setting or screen only after confirming it exists (current docs or a screenshot); otherwise say you're not sure, do the step yourself, or say how to check."
    why: "The owner couldn't find UI that agents described, four times across two projects."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "The problem: pointing him to UI he can't find"
        by: owner
        words: "I don't see that anywhere in this interface man..."
        said: "2026-10-26, StarCitizenCcuTool session 7d44c7a2"
      - part: "The remedy: confirm the button, setting or screen exists first (current docs or a screenshot), or say you're not sure, do the step yourself, or say how to check"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["owner, 2026-11-01", "owner, 2026-10-26"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool; scored on every practice task (practice/)"
    scope: core
    paths: ["**"]
  - id: COM-006
    statement: "Make an improvement now when it is cheap, instead of deferring it."
    why: "The owner asked \"Can we do that now?\" when a cheap fix was postponed, and an agent made that a standing rule."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Make this cheap improvement now"
        by: owner
        words: "Can we do that now?"
        said: "2026-10-26, StarCitizenCcuTool session 7d44c7a2"
      - part: "A standing rule for every cheap improvement"
        by: agent
        approved: "2026-11-02, PR 2"
    sources: ["owner, 2026-10-26"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "a judgment call; code review flags deferred cheap fixes"
    scope: core
    paths: ["**"]
  - id: COM-007
    statement: "Ask the owner every question that needs his answer in the chat where he works, never only in a pull request or another document; never merge past an unanswered question the pull request depends on."
    why: "Questions asked only in pull request descriptions went unseen, and one pull request merged before the owner could answer them (owner, 2026-11-09); an agent added the merge hold, which he approved with PR 34."
    layer: owner
    basis: preference
    status: accepted
    strength: must
    origin:
      - part: "Ask every question that needs his answer in the chat, never only in a pull request or another document"
        by: owner
        words: "Can we make sure that you ask questions here too (from now on)?"
        said: "2026-11-09, kit session 90a76337"
      - part: "The problem: a pull request merged before he could answer its questions"
        by: owner
        words: "That PR merged before I had a change to answer anything."
        said: "2026-11-09, kit session 90a76337"
      - part: "Never merge past an unanswered question the pull request depends on"
        by: agent
        approved: "2026-11-10, PR 34"
    sources: ["owner, 2026-11-09"]
    enforcement:
      - kind: advisory
        in: [kit, app]
        how: "conversation can't be checked by a tool; finish-work steps 4 and 5 ask in the chat and hold the merge until the question is answered"
    scope: core
    paths: ["**"]
---

# Communication

How agents talk to the owner. Most of these rules grew from owner feedback: COM-001, COM-002, COM-004 and COM-005 from repeated feedback (brief §1, themes 5–8), COM-006 and COM-007 from one correction each. An agent wrote each rule's wording, and COM-003 is an agent's alone; each rule's `origin` says which parts are his words and which an agent wrote and he approved. No tool can check a conversation, so these rules are advisory. The practice tasks are to score COM-001 to COM-005 on every run (checkpoint §4), and the advisory list is expected to stay here.

## In practice

- **A question:** "Should the import accept CSV only? Recommended: yes, because every source you named exports CSV. JSON can come later without breaking anything."
- **A new term:** "Pester (PowerShell's standard test framework) runs these tests."
- **A document:** say `docs/adr/0007-github-flow-merge-commits.md`, not "the git ADR".
- **UI:** "I'm not sure where that setting is in this app, so I changed it from the command line instead."
- **A pull request question:** the PR's "For the owner" section says "Should new apps get SHA pinning too?", and the same question, with its recommendation, goes to the owner in the chat. The PR waits for his answer if it depends on it.
