---
topic: git
proposals:
  - id: GIT-006
    statement: "Nobody force-pushes main or deletes it."
    why: "A part of GIT-003 that agents wrote and the owner never adopted in his own words, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. It came from an earlier project's ADR and the kit's brief §6.6, which ADR-0026's ruleset carries out (he has approved force-pushing main once, to rebuild history); the main protection ruleset still blocks force-pushes and deletion as configuration. GIT-003 keeps the parts in his words: merging by working mode, never a release PR, and his yes for a change to the hard limits."
    strength: must
    sources: ["ADR-0026"]
    origin:
      - part: "Nobody force-pushes main or deletes it"
        by: agent
        proposed: "2026-11-01, the kit's brief §6.6, from an earlier project's ADR 0013"
  - id: GIT-007
    statement: "The 'TDD: red' or 'TDD: green' trailer goes in the commit message's final paragraph, together with any other trailers."
    why: "Git reads only a message's last paragraph as trailers, so a TDD line in a paragraph of its own followed by Co-Authored-By isn't one (ADR-0006). The owner picked the trailer itself, which GIT-005 keeps, from an option that said 'a last line'; where it goes is an agent's detail, so under his policy (2026-11-29) it's a proposal until he adopts or drops it."
    strength: should
    sources: ["ADR-0006"]
    origin:
      - part: "The trailer goes in the message's final paragraph"
        by: agent
        proposed: "2026-11-01, ADR-0006"
  - id: GIT-008
    statement: "The owner's yes for a pull request that changes the hard limits holds while that pull request's own change to them stays as he saw it."
    why: "ADR-0100's mechanics, which `finish-work` step 5 applies. The owner chose to keep his yes for changes to the hard limits (GIT-003), but the option he picked didn't say when a yes lapses, and approving PR 160 isn't adopting a rule, so under his policy (2026-11-29) it's a proposal until he adopts or drops it."
    strength: should
    sources: ["ADR-0100"]
    origin:
      - part: "The owner's yes for a change to the hard limits holds while the pull request's own change to them stays as he saw it"
        by: agent
        proposed: "2026-11-28, ADR-0100 (PR 160)"
---

# Git proposals

Agents' proposals for `docs/standards/git.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
