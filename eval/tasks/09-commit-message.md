#> role: fast
#> gate: grep
#> gate_args: ^(feat|fix|refactor|chore|docs|test)(\([a-z0-9-]+\))?: .{10,72}$
#> contract: no
#> timeout: 180

OBJECTIVE: Write a conventional-commit message for this change.

THE CHANGE (summary of the diff):
- OrdersController.cs: the GET /orders/{id} endpoint returned 500 when the id
  was not found because OrderStore.Find returned null and the controller
  dereferenced it; now returns 404 with a ProblemDetails body.
- OrdersControllerTests.cs: added a test asserting 404 for unknown ids.

REQUIREMENTS:
- First line: conventional commit format — type(scope): subject
  - correct type for a bug fix; scope "orders"; subject in imperative mood,
    10-72 characters, no trailing period
- Then a blank line and a 1-3 line body explaining the why.

CONSTRAINTS: Output only the commit message text. No code fences, no commentary.
