import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import path from "node:path";

export default defineConfig({
  plugins: [react()],
  resolve: {
    // The components ship with `@/components/ui/...` imports; keep that contract
    // so files can be dropped in verbatim from the design source.
    alias: { "@": path.resolve(__dirname, "./src") },
  },
});
