import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// Proxying /api/* keeps frontend and backend on the same origin from the
// browser's point of view — no CORS quirks ever, and when the backend is
// down you get an explicit 502/504 instead of an opaque "Failed to fetch".
export default defineConfig({
  plugins: [react()],
  server: {
    port: Number(process.env.PORT) || 5173,
    open: true,
    proxy: {
      '/api': {
        target: 'http://localhost:8000',
        changeOrigin: true,
      },
    },
  },
})
