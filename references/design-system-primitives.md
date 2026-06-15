# Design system primitives

Always use design system primitives instead of native HTML elements. Native elements bypass the design system's styling and behavior contracts.

- clickable element → a `Pressable` primitive
- layout → a `Flex` primitive
- text → a `Text` primitive
- never use `<button>`, `<div onClick>`, `<span>`, etc.

**Colors:** never use hex literals (`#7c5cf8`, `#e0e0e0`). Always use design tokens:
- `COLOR_PRIMARY` — brand color
- `COLOR_WHITE` — white
- `COLOR_NEUTRAL_30` — light border
- `COLOR_NEUTRAL_20` — light background chip
- `COLOR_NEUTRAL_70` — muted text
- `BORDER_RADIUS_XS` (8px), `BORDER_RADIUS_SM` (12px)
- inline styles are ok when using CSS variable tokens (they are `var(--...)` strings, browser-safe)

> Primitive and token names above are illustrative — map them to whatever component
> library and design-token package your project uses.
