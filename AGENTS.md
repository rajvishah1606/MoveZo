# MoveZo repository guidance

Before changing application code, read `docs/PROJECT_REFERENCE.md` for the current architecture, screen flows, reusable components, integrations, and quality conventions.

When a change affects functionality, navigation, state, APIs, persistence, shared UI, localization, assets, dependencies, or platform configuration, update the relevant section of `docs/PROJECT_REFERENCE.md` in the same change. Add a concise entry to its change log when the behavior or architecture materially changes.

Preserve existing user work in the repository. Do not rewrite unrelated code or discard uncommitted changes.

For Flutter changes, run focused tests and `flutter analyze` where practical. Do not introduce new analyzer warnings. Prefer existing shared components and tokens listed in the reference before creating duplicates.
