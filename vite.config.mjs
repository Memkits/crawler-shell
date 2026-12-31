import { defineConfig } from "vite";
import { respoCssPlugin } from "./.calcit/modules/respo.calcit/vite-plugin-respo-css.mjs";

const backendTarget = process.env.CRAWLER_SHELL_SERVER_URL || "http://127.0.0.1:4310";

export default defineConfig({
  plugins: [respoCssPlugin()],
  build: {
    sourcemap: true,
  },
  server: {
    port: 3000,
    proxy: {
      "/api": {
        target: backendTarget,
        changeOrigin: true,
      },
      "/local-media": {
        target: backendTarget,
        changeOrigin: true,
      },
      "/local-frames": {
        target: backendTarget,
        changeOrigin: true,
      },
    },
  },
});
