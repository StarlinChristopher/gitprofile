---
name: shadergradient-threejs
description: Use the installed @shadergradient/react and React Three Fiber stack when a task explicitly calls for shader-based gradients, Three.js scenes, or WebGL visual components.
---

# ShaderGradient and React Three Fiber

Use this skill only for requested Three.js/WebGL UI features. Installed project packages include `@shadergradient/react`, `@react-three/fiber`, `three`, `three-stdlib`, `camera-controls`, and `@types/three`.

## Use

- Inspect the installed package exports and examples before choosing the integration API; do not assume upstream examples match the installed version.
- Keep the canvas lazy-loaded and scoped to the feature that needs it; provide a CSS/static fallback when WebGL is unavailable.
- Set an explicit canvas size and camera/scene bounds; avoid mounting a full-viewport render loop for a small decorative element.
- Clean up controls, event listeners, animation loops, and WebGL resources when a scene unmounts.
- Respect `prefers-reduced-motion`, pause unnecessary rendering when off-screen, and keep text and controls as accessible DOM content outside the canvas.
- Use semantic theme tokens for surrounding UI and preserve responsiveness and keyboard access.
