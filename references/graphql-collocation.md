# GraphQL mutations collocation pattern

Avoid creating wrapper hooks for GraphQL mutations (e.g. `useV2CancelOrder`, `useSomeMutation`). Instead:

1. declare the mutation in a `mutation.gql` file colocated with the component/hook that uses it
2. import it and use `useMutation` (or `client.mutate`) directly

If a component needs a mutation, transform the flat file into a folder:
```
/components
  component1.tsx          →    /component1
                                 index.tsx
                                 mutation.gql
  component2.tsx               component2.tsx
```
