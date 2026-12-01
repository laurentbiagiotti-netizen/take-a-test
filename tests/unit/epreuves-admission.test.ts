import { describe, it, expect } from "vitest";
import { readFileSync, readdirSync } from "node:fs";
import { build } from "@/lib/api/questions";

/** Les fichiers d'épreuve du dépôt doivent être acceptés tels quels par l'API d'import. */
const DIR = "supabase/seed/admission-2026";
const files = readdirSync(DIR).filter((f) => f.endsWith(".cybersup-exam.json"));

describe("fichiers d'épreuve d'admission", () => {
  it("il y en a au moins quatre", () => expect(files.length).toBeGreaterThanOrEqual(4));
  for (const f of files) {
    it(`${f} est accepté par l'API`, () => {
      const exam = JSON.parse(readFileSync(`${DIR}/${f}`, "utf8"));
      const r: any = build("00000000-0000-0000-0000-000000000000", exam.questions, 0);
      expect(r.error).toBeUndefined();
      expect(r.rows).toHaveLength(exam.questions.length);
    });
  }
  it("B1 v9 : 50 questions notées et 5 défis hors barème", () => {
    const exam = JSON.parse(readFileSync(`${DIR}/b1-v9.cybersup-exam.json`, "utf8"));
    const r: any = build("00000000-0000-0000-0000-000000000000", exam.questions, 0);
    const bonus = r.rows.filter((x: any) => x.bonus);
    expect(bonus).toHaveLength(5);
    expect(new Set(bonus.map((x: any) => x.type)).size).toBe(5);
    expect(r.rows.filter((x: any) => !x.bonus).reduce((s: number, x: any) => s + x.points, 0)).toBe(50);
  });
});
