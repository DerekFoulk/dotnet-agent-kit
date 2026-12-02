---
topic: git
proposals:
  - id: GIT-007
    statement: "The 'TDD: red' or 'TDD: green' trailer goes in the commit message's final paragraph, together with any other trailers."
    why: "Git reads only a message's last paragraph as trailers, so a TDD line in a paragraph of its own followed by Co-Authored-By isn't one (ADR-0006). The owner picked the trailer itself, which GIT-005 keeps, from an option that said 'a last line'; where it goes is an agent's detail, so under his policy (2026-11-29) it's a proposal until he adopts or drops it."
    strength: should
    sources: ["ADR-0006"]
    origin:
      - part: "The trailer goes in the message's final paragraph"
        by: agent
        proposed: "2026-11-01, ADR-0006"
---

# Git proposals

Agents' proposals for `docs/standards/git.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
