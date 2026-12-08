# Conduct

Rules that apply to the whole software and to how we work on it.

## Universal rules

1. **Time zone is always IST.** All databases use `Asia/Kolkata` (+05:30) by
   design. Server and session time zones are set to it. Use `timestamptz`.
   APIs state the offset explicitly. Never store naive local times. Decided
   2026-12-08. See [architecture.md](architecture.md).

## Working rules

- Commits carry no trailers (no `Co-Authored-By` or similar).
- Use git flow. Feature branches are `feature/<name>`. Merge to `develop` only
  when asked.
