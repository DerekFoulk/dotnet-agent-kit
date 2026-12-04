# {{Name}}'s modules and how they depend on each other

The kit's rule ARC-021 (`docs/standards/architecture.md`) asks for architecture design diagrams, and its proposal ARC-013 (`docs/proposals/architecture.md`) for this one, of the app's modules and the dependencies between them, here; and `./.kit/tools/Test-ArchitectureDiagram.ps1` checks in CI that it's there. Update it in the same pull request as any change that adds a module or project, or a dependency between them. Each arrow is a project reference, or a call between modules through their Contracts (kit proposal ARC-002).

```mermaid
flowchart LR
    App["{{Name}}"]
```
