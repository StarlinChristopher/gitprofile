---
name: liquid-logo
description: Use the collidingScopes/liquid-logo WebGL shader app as a reference when creating liquid-metal logo effects or image animation/export experiences.
---

# Liquid Logo

Repository: https://github.com/collidingScopes/liquid-logo

The upstream repository is a standalone browser application using WebGL, GLSL shaders, HTML Canvas, and JavaScript controls. It is not a React component package.

## Use

- Inspect upstream `main.js`, shader files, UI, and license before adapting any code.
- Treat it as a visual/technical reference for logo effects, image textures, WebGL shader animation, and client-side PNG/MP4 export.
- For integration into this React/Vite repository, isolate rendering behind a React component and manage WebGL resources and animation-frame cleanup on mount/unmount.
- Keep file upload and export controls accessible, labeled, keyboard-operable, and usable without hover.
- Check WebGL support and provide a useful fallback/error state; respect reduced-motion preferences for continuous animation.
- Do not copy the whole standalone app, analytics, external assets, or build assumptions into this project unless explicitly requested.
