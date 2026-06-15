---
name: ak-test
description: Write focused unit tests for hooks and logic branches. Trigger valid only when the current plan explicitly marks the target as "to test". Without that consent in the planning, do not auto-invoke.
---

## Step 0 — Gate

Verify the current plan **explicitly** marks the target as needing tests (e.g. "this hook should be tested", "add tests for X"). If no explicit consent: stop and ask.

## What to test

Test **logic branches** — which function, mutation, or path gets taken based on a condition. Not full flow, not every provider, not UI rendering.

Good targets:
- hook calling mutation A or B based on some field
- util returning different values based on input
- provider conditionally rendering null until data is available

## How to write tests

Full `renderHook + vi.spyOn + act()` recipe: `~/.claude/skills/ak-test/references/hook-test-pattern.md`.

### vi.spyOn vs MSW

Use **`vi.spyOn`** when a hook depends on data available synchronously on first render. MSW intercepts at the HTTP level — first render always has `loading: true`, can crash the hook or keep `result.current` null.

Use **MSW** only for HTTP calls your assertion depends on.

### Which MSW handlers are needed

Only add handlers that affect the assertion. A handler is required only if:
- a provider won't mount without it (e.g. a fetch provider blocks waiting for data)
- the mutation itself is what you're asserting

Don't add handlers "just in case."

### Asserting which mutation was called

`vi.spyOn(window, 'fetch')` + a matcher on the GraphQL operation name. Full recipe in `hook-test-pattern.md`.

### Data fixtures

Shared fixture as a typed constant. Override only the field that varies.

### File conventions

- test file: `index.test.tsx` co-located with the hook
- mocks: co-located in a `mocks/` folder per feature
- mutations: `.gql` files, not inline `gql` tags
- run tests: `yarn test <path>` (adjust to the project's test runner)
