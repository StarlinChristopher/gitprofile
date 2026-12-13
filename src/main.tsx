import React from 'react';
import ReactDOM from 'react-dom/client';
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom';
import { listen } from 'quicklink';
import GitProfile from './components/gitprofile.tsx';

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <BrowserRouter basename={CONFIG.base}>
      <Routes>
        <Route path="/" element={<GitProfile config={CONFIG} />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </BrowserRouter>
  </React.StrictMode>,
);

// This is currently a single-route SPA; only prefetch future same-origin
// navigations. Skip anchors, API endpoints, downloads, and new-tab links.
window.addEventListener(
  'load',
  () => {
    listen({
      delay: 150,
      limit: 3,
      throttle: 2,
      timeout: 2000,
      ignores: [
        /\/api(?:\/|$)/,
        /\.(?:pdf|zip|gz|tar|png|jpe?g|gif|webp|svg)(?:$|[?#])/i,
        (href, anchor) => {
          const url = new URL(href, window.location.href);
          return (
            anchor.hasAttribute('download') ||
            anchor.target === '_blank' ||
            (url.pathname === window.location.pathname && Boolean(url.hash))
          );
        },
      ],
    });
  },
  { once: true },
);
