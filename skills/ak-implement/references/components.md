# Components reference

## Suspense + ErrorBoundary pattern

Components calling suspense hooks (`useSuspenseQuery`, `useSuspenseFragment`, or any `useSuspense*`) must be wrapped in `<Suspense>` + `<ErrorBoundary>`.

**Rule**: never place a suspense hook in an exported component directly. Always split:
- `Content` — internal, contains the suspense hook and all logic
- exported component — wraps `<Content>` in `<ErrorBoundary>` + `<Suspense>`

```tsx
const Content = () => {
  const { data } = useSuspenseQuery(...)
  return <div>{data.value}</div>
}

export const MyComponent = () => (
  <ErrorBoundary domain="my-domain">
    <Suspense fallback={<GenericLoader />}>
      <Content />
    </Suspense>
  </ErrorBoundary>
)
```

- `ErrorBoundary` always wraps `Suspense` (outer)
- `domain` matches the feature domain (e.g. `"checkout"`, `"profile"`, `"orders"`)
- `fallback` on `Suspense` optional — omit when the parent already handles loading state

---

## File splitting and component organization

**Source of truth**: keep an ADR (or equivalent doc) for component filenames/nesting and
domain folder structure. Read it before creating or reorganizing files.

**Conventions**:
- one exported component per file; one hook per file
- utils, storage, constants each get their own file
- filename must exactly match the primary export
- colocate styled components with their consumer; if shared by siblings → extract to `styles.ts`

**200-line soft threshold**: if a `.tsx`/`.ts` exceeds 200 lines, evaluate a split (folder with `index.tsx` + sibling subcomponents).

---

## TypeScript conventions

### Props type naming

- single exported component → name the props type `Props`
- multiple components in a file → specific names (e.g. `UserCardProps`, `SummaryProps`)

```ts
// single export
type Props = { user: User | undefined }
export const UserCardContent = ({ user }: Props) => { ... }

// multiple components
type UserCardProps = { ... }
type SummaryProps = { ... }
```

### Hook extraction

If a function calls any hook, it IS a hook. Name and structure it accordingly. Don't leave logic as a standalone function + separate hook — extract immediately.

---

## Design system primitives

Always use design system primitives instead of native HTML elements.

- clickable element → a `Pressable` primitive
- layout → a `Flex` primitive
- text → a `Text` primitive
- never use `<button>`, `<div onClick>`, `<span>`, etc.

**Colors**: never use hex literals. Use design tokens:
- `COLOR_PRIMARY` — brand color
- `COLOR_WHITE` — white
- `COLOR_NEUTRAL_30` — light border
- `COLOR_NEUTRAL_20` — light background chip
- `COLOR_NEUTRAL_70` — muted text
- `BORDER_RADIUS_XS` (8px), `BORDER_RADIUS_SM` (12px)
- inline styles ok when using CSS variable tokens (`var(--...)` strings, browser-safe)

> Names above are illustrative — map them to whatever design-token package your project uses.
