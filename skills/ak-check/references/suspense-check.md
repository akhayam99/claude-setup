# Suspense + ErrorBoundary check

For each file touched by the branch: if the file imports `useSuspenseQuery`, `useSuspenseFragment`, or any `useSuspense*` hook, verify:

1. suspense hook called inside a non-exported `Content` component
2. exported component wraps `<Content>` in `<Suspense>`
3. `<Suspense>` wrapped by `<ErrorBoundary>` (outer)
4. parent route/caller does NOT need its own boundary

```bash
git diff main..HEAD --name-only | xargs grep -l 'useSuspense' 2>/dev/null
```

Open each match, verify `ErrorBoundary` + `Suspense` in the exported wrapper.

If the pattern is missing: refactor following `ak-implement/references/components.md` (Suspense + ErrorBoundary section).
