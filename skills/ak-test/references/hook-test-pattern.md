# Hook test pattern

For testing hooks (especially mutation branching), follow this pattern:

1. `renderHook(() => useHook(), { wrapper })` — not renderWithContext + button click
2. `vi.spyOn(module, 'hookName').mockReturnValue(...)` — to mock data dependencies
3. `vi.spyOn(window, 'fetch')` — to assert which GraphQL operations are sent
4. `await act(() => result.current.someMethod(...))` — to trigger the hook method
5. assert on the fetch spy that the expected operation name was sent

Avoid: rendering components, clicking buttons, full MSW mock setup for the tested mutations. MSW is still fine for setup queries (data a provider needs to mount).

## Wrapper: minimal providers only

Only include the providers the hook actually needs to mount. No full app tree.

```tsx
const wrapper = ({ children }: PropsWithChildren) => (
  <ApolloProvider client={createApolloClient({})}>
    <MemoryRouter>
      <I18nProvider>
        <FeatureProvider id="example-1">
          {children}
        </FeatureProvider>
      </I18nProvider>
    </MemoryRouter>
  </ApolloProvider>
)
```

> The provider stack above is illustrative. Include only what your hook depends on.
