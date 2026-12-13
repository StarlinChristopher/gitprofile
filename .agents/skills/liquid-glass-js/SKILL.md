---
name: liquid-glass-js
description: Use the dashersw/liquid-glass-js WebGL library when implementing liquid-glass/refraction effects with its vanilla JavaScript Container and Button components.
---

# Liquid Glass JS

Repository: https://github.com/dashersw/liquid-glass-js

This project is a vanilla JavaScript/WebGL 2 library, not a React Three Fiber skill or package. It supplies `container.js`, `button.js`, CSS, and demos.

## Use

- Read the upstream README and inspect the library source before integrating.
- Load the stylesheet files and scripts as documented by the project, and include `html2canvas` when using the page snapshot functionality.
- Create `Container` or `Button` instances, attach their `.element` to the DOM, and use `addChild` for nested glass elements.
- Confirm WebGL 2 availability, responsive sizing, and browser fallback behavior; the library requires modern ES6+ JavaScript and WebGL 2.
- Keep imports and interop compatible with this repository's Vite/React build; upstream currently documents direct script usage rather than a bundled npm package or React wrapper.
- Avoid adding the upstream demo or replacing project UI unless the user explicitly requests it.

## Cautions

The upstream README describes accessibility improvements as roadmap work. Preserve semantic HTML controls, keyboard behavior, and visible focus styles around any integrated visual effect. Consider GPU and page-capture costs before using effects across large or numerous surfaces.
