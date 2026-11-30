#!/usr/bin/env node
/**
 * Crée une épreuve sur la plateforme à partir d'un fichier d'épreuve (.cybersup-exam.json), par l'API.
 * L'épreuve est créée en brouillon (non publiée) : réglages du fichier, puis toutes les questions.
 *
 * Variables d'environnement : CX_API_URL, CX_API_KEY, CX_SIGNING_SECRET (voir scripts/importer-epreuve.sh).
 * Usage : node scripts/importer-epreuve.mjs fichier.cybersup-exam.json
 */
import { createHash, createHmac, randomBytes } from "node:crypto";
import { readFileSync } from "node:fs";

const file = process.argv[2];
const { CX_API_URL = "https://exam.cybersup.ai", CX_API_KEY, CX_SIGNING_SECRET } = process.env;
if (!file || !CX_API_KEY || !CX_SIGNING_SECRET) { console.error("Usage : CX_API_KEY=… CX_SIGNING_SECRET=… node scripts/importer-epreuve.mjs fichier.json"); process.exit(1); }
const exam = JSON.parse(readFileSync(file, "utf8"));
if (exam.format !== "cybersup-exam" || !Array.isArray(exam.questions) || !exam.test?.title) { console.error("Ce n'est pas un fichier d'épreuve Cybersup."); process.exit(1); }

async function call(method, path, payload) {
  const body = payload === undefined ? "" : JSON.stringify(payload);
  const ts = Math.floor(Date.now() / 1000).toString();
  const nonce = randomBytes(18).toString("base64url");
  const canonical = `${ts}\n${nonce}\n${method}\n${path}\n${createHash("sha256").update(body).digest("hex")}`;
  const res = await fetch(CX_API_URL.replace(/\/$/, "") + path, {
    method, body: body || undefined,
    headers: { Authorization: `Bearer ${CX_API_KEY}`, "Content-Type": "application/json", "X-Cx-Timestamp": ts, "X-Cx-Nonce": nonce,
      "X-Cx-Signature": createHmac("sha256", CX_SIGNING_SECRET).update(canonical).digest("hex") },
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(`${method} ${path} : ${res.status} ${json?.message || json?.error || ""}`);
  return json.data;
}

try {
  // La lecture demande la portée tests:read : sans elle, on crée quand même, sans contrôle de doublon ni relecture
  let canRead = true, existing = [];
  try { existing = (await call("GET", "/api/v1/tests")).filter((t) => t.title === exam.test.title); }
  catch (e) { if (!/ 403 /.test(e.message)) throw e; canRead = false; console.log("Clé sans la portée tests:read : pas de contrôle de doublon ni de relecture après l'envoi."); }
  if (existing.length && !process.argv.includes("--doublon")) {
    console.error(`Une épreuve « ${exam.test.title} » existe déjà (${existing.length}). Rien n'a été créé. Ajoutez --doublon pour en créer une autre.`);
    process.exit(2);
  }
  const test = await call("POST", "/api/v1/tests", { ...exam.test, is_published: false });
  console.log(`Épreuve créée en brouillon : ${test.title}`);
  try {
    await call("PUT", `/api/v1/tests/${test.id}/questions`, exam.questions);
  } catch (e) {
    console.error(`Les questions n'ont pas été enregistrées : ${e.message}`);
    console.error(`L'épreuve vide est à supprimer ou à compléter : ${CX_API_URL}/admin/tests/${test.id}/questions`);
    process.exit(1);
  }
  if (canRead) {
    const back = await call("GET", `/api/v1/tests/${test.id}/questions`);
    console.log(`${back.length} question(s) enregistrée(s) sur ${exam.questions.length}.`);
  } else console.log(`${exam.questions.length} question(s) envoyée(s) et acceptées par la plateforme.`);
  console.log(`À relire puis publier : ${CX_API_URL}/admin/tests/${test.id}/questions`);
} catch (e) { console.error(e.message); process.exit(1); }
