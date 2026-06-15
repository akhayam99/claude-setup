# Mutations reference

## Control/variant pattern

When a hook needs two mutation implementations (e.g. v1 vs v2), split into separate files with `index.ts` as the router:

```
useSomeHook/
  index.ts               ← router: picks based on a flag/condition
  useMutationControl.ts  ← v1 legacy mutation
  useMutationVariant.ts  ← v2 new mutation
  mutation.gql           ← colocated with the hook that uses it
```

**index.ts** pattern:
```ts
export const useSomeHook = (props) => {
  const control = useMutationControl(props)
  const variant = useMutationVariant(props)
  return isNewPath(props.type) ? variant : control
}
```

Both variants return the same interface (e.g. `{ loading, onSubmit }`). No if/else inside a single hook.

---

## Apollo cache eviction pattern

Orchestration hooks that mutate a parent entity must evict the parent cache entity after a successful mutation. Bare mutation hooks (single `useMutation` wrappers) don't — cache management is the controller's responsibility.

```ts
import { startTransition } from 'react'

// inside onCompleted / after a successful mutation:
startTransition(() => {
  client.cache.evict({ id: client.cache.identify({ __typename: 'Order', id: orderId }) })
  client.cache.gc()
})
```

- `startTransition` keeps eviction non-blocking
- evict the parent entity (e.g. `Order`) to invalidate all nested fields
- `gc()` cleans orphaned references

**When to apply**: create, update, cancel, delete on a parent entity → evict that parent. Any mutation changing entity relationships or counts on a parent entity.

**When NOT**: low-level mutation hooks with no orchestration. Mutations updating a single field already in the mutation response (Apollo normalizes automatically).

---

## GraphQL collocation

Avoid wrapper hooks for mutations (e.g. `useV2CancelOrder`). Instead:

1. declare the mutation in a `mutation.gql` colocated with the component/hook
2. import and use `useMutation` (or `client.mutate`) directly

If a component needs a mutation, transform the flat file into a folder:
```
/components
  component1.tsx     →    /component1
                             index.tsx
                             mutation.gql
```
