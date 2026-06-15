# Forms reference

## react-hook-form virtual field pattern

When a component needs form validation for data not backed by a real input (e.g. an array of selected items):

### Registering

Use `form.register(key, { validate })` in an effect, with `form` stored in a ref to avoid infinite re-render loops (`useFormContext` is not referentially stable after register/trigger/setValue).

```ts
const formRef = useRef(form)
formRef.current = form

useEffect(() => {
  formRef.current.register(key, { validate })
  formRef.current.trigger(key)
}, [key, validate])
```

### Cleanup on unmount

With `shouldUnregister: false`, fields persist after unmount — this can block `isValid` on other steps. Fix: full unregister + restore value only.

```ts
useEffect(
  () => () => {
    const f = formRef.current
    const value = f.getValues(key)
    f.unregister(key)
    if (value != null) {
      f.setValue(key, value, { shouldValidate: false })
    }
  },
  [key],
)
```

### Persisting state across navigation

Don't use `useState([])` + sync to form. Instead:
- initialize `useState` from `form.getValues(key)` on mount
- call `form.setValue()` imperatively in the state setter (not in an effect)

An effect with `form.setValue(key, value)` + `[form, key, value]` deps → infinite loop (setValue mutates form state → destabilizes the form ref).

### Never put `form` in effect dependency arrays

`useFormContext()` returns an object NOT referentially stable across renders triggered by form state mutations. Always use a ref.
