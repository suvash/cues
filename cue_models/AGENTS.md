# Cue Models Agent Notes

This file captures common understandings and workflow agreements for this repo.

## Workflow
- Use TDD: add tests first, run them, then implement.
- After implementation, re-run tests until green, then move to the next task.
- Always run tests after sweeping changes.
- Keep code free of warnings.
- Update documentation whenever code changes affect behavior or usage.
- Prefer smaller steps and tight feedback loops.
- Use a single streaming path (no non-stream codepaths).


## Integration Tests
- Integration tests are excluded by default unless `TESTING_INTEGRATION=1`.
- Logs are captured by default; show logs with `TESTING_CAPTURE_LOGS=false`.
- Prefer tagging and running explicitly (e.g. `--only integration` or `--only anthropic` and similar provider tags).
