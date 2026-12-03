import { defineConfig } from "vitest/config";
import path from "node:path";
import { existsSync } from "node:fs";

// Les épreuves d'admission (questions et corrigés) ne sont pas dans le dépôt : elles restent en local,
// dans supabase/seed/ (ignoré par git). Les tests qui les relisent ne tournent que si elles sont présentes.
const epreuves = existsSync(path.resolve(__dirname, "supabase/seed/admission-2026"));
const SANS_EPREUVES = ["tests/unit/admission-seed.test.ts", "tests/unit/missions.test.ts", "tests/unit/epreuves-admission.test.ts"];

export default defineConfig({
  resolve: { alias: { "@": path.resolve(__dirname, ".") } },
  test: { include: ["tests/unit/**/*.test.ts"], exclude: epreuves ? [] : SANS_EPREUVES, environment: "node" },
});
