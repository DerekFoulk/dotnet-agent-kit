---
topic: communication
proposals:
  - id: COM-002
    statement: "On first use, explain any term, tool or document the owner hasn't used himself, in plain words with an example; refer to documents by path, never by a nickname."
    why: "Unexplained terms and made-up names were corrected more than five times across three projects, but each time by a one-off request (of a term he didn't know: \"Please explain.\", 2026-10-30); the standing rule is an agent's, so under the owner's policy (2026-11-29) it's a proposal until he adopts or drops it. It had no authority parts."
    strength: must
    origin:
      - part: "Explain any term, tool or document the owner hasn't used himself, on first use, in plain words with an example"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
      - part: "Refer to documents by path, never by a nickname"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
  - id: COM-003
    statement: "When the owner answers a batch of questions, restate them with his answers as a table."
    why: "It confirms each answer was understood before work depends on it. The rule is an agent's alone, with no words of the owner's, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. It had no authority parts."
    strength: must
    origin:
      - part: "Restate a batch of his answers as a table"
        by: agent
        proposed: "2026-11-01, the kit's brief (harvest O12)"
  - id: COM-004
    statement: "Say in one line what a command or script does before running it, and run it yourself whenever you can instead of handing it to the owner."
    why: "Commands were handed over instead of run many times in two projects, and the owner asked one-off questions (\"First of all- what are we doing with these scripts?\", \"Will you please try running that again (for me)?\", 2026-10-31); the standing rule is an agent's, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. It had no authority parts."
    strength: must
    sources: ["ADR-0011"]
    origin:
      - part: "Say in one line what a command or script does before running it"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3 and ADR-0011"
      - part: "Run it yourself whenever you can instead of handing it to the owner"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3 and ADR-0011"
  - id: COM-005
    statement: "Point to a button, setting or screen only after confirming it exists (current docs or a screenshot); otherwise say you're not sure, do the step yourself, or say how to check."
    why: "The owner couldn't find UI that agents described, four times across two projects (\"I don't see that anywhere in this interface man...\", 2026-10-26); his words name the problem, and the remedy is an agent's, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. It had no authority parts."
    strength: must
    origin:
      - part: "Point to a button, setting or screen only after confirming it exists (current docs or a screenshot)"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
      - part: "Otherwise say you're not sure, do the step yourself, or say how to check"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
  - id: COM-006
    statement: "Make an improvement now when it is cheap, instead of deferring it."
    why: "The owner asked about single items (\"Can we do that now?\", 2026-10-26; \"Are you going to fix it now?\", 2026-11-10), and an agent made that a standing rule, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. It had no authority parts."
    strength: must
    origin:
      - part: "Make an improvement now when it is cheap, instead of deferring it"
        by: agent
        proposed: "2026-11-01, the kit's brief §6.4 (harvest O14)"
  - id: COM-008
    statement: "Lead every question or proposal with one recommendation and a one-line reason; list options only when the answer depends on the owner's personal preference."
    why: "The form of COM-001's recommendation, which an agent wrote; the owner asked for recommendations (COM-001 keeps that), and has also asked for the options themselves (\"Well, what are the pros and cons of each? I want to understand what I'm choosing\", 2026-11-05). Under his policy (2026-11-29) it's a proposal until he adopts or drops it."
    strength: must
    origin:
      - part: "Lead every question or proposal with one recommendation and a one-line reason"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
      - part: "List options only when the answer depends on the owner's personal preference"
        by: agent
        proposed: "2026-11-01, the kit's brief §1.3"
  - id: COM-009
    statement: "Never merge past an unanswered question the pull request depends on."
    why: "COM-007's merge hold, which an agent added after a pull request merged before the owner could answer its questions (2026-11-09); his words named the problem, not this remedy, so under his policy (2026-11-29) it's a proposal until he adopts or drops it. COM-007 keeps asking in the chat; finish-work steps 4 and 5 apply the hold."
    strength: must
    origin:
      - part: "Never merge past an unanswered question the pull request depends on"
        by: agent
        proposed: "2026-11-09, PR 34"
---

# Communication proposals

Agents' proposals for `docs/standards/communication.md`, which aren't rules (ADR-0090 decision 17). Each keeps the strength its own words give, and no check enforces it. When the owner adopts one, it moves into the standard with his words in its origin and keeps its ID. When he drops one, it's deleted here, and its ID is never used again.
