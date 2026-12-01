/**
 * Écrit les 5 défis « manipulation » hors barème de l'admission B1 (repérage des profils avancés)
 * à partir des modèles de la plateforme. Usage : npx vite-node scripts/exporter-defis-b1.ts
 */
import { writeFileSync } from "node:fs";
import { B1_TERMINAL, EXTRA_TEMPLATES, PRACTICAL_TEMPLATES } from "../lib/questions/templates";
import { encodeForRecipe, type RecipeStep } from "../lib/questions/decode";

const DOMAIN = "Défis bonus (hors barème)";
const intro = "Défi bonus, hors barème : il ne compte pas dans votre note. Essayez, sans inquiétude si vous n'y arrivez pas.\n\n";
const clone = <T,>(x: T): T => JSON.parse(JSON.stringify(x));

// 1. Terminal Linux, sans mode d'emploi : seul un candidat qui connaît déjà la ligne de commande trouve le code.
const FLAG = "CYBER{p3p1t3_d3t3ct33}";
const terminal = {
  ...clone(B1_TERMINAL),
  motd: "Terminal Linux. Un code secret, qui commence par CYBER{, est caché quelque part dans ce compte. Trouvez-le et recopiez-le dans la case sous le terminal.",
  files: {
    "/home/explorateur/LISEZMOI.txt": "Un agent a caché un code secret dans ce compte. Cette fois, aucun mode d'emploi : à vous de fouiller.\n",
    "/home/explorateur/coffre/etagere/carton.txt": "Rien ici.\n",
    "/home/explorateur/coffre/notes.txt": "L'étagère n'est pas aussi vide qu'elle en a l'air.\n",
    "/home/explorateur/coffre/etagere/.boite_noire/code.txt": `Bravo ! Le code est : ${FLAG}\n`,
    "/home/explorateur/documents/todo.txt": "Penser à changer le mot de passe du wifi.\n",
  },
  objectives: [],
};

// 2. Décodage en deux étapes (Base64 puis ROT13), à construire dans l'atelier de recettes.
const RECIPE: RecipeStep[] = [{ op: "from_base64" }, { op: "rot13" }];
const DECODE_FLAG = "CYBER{d3c0d4g3_r3uss1}";

const questions = [
  { type: "terminal", prompt: intro + "Un code secret est caché dans ce terminal Linux. Trouvez-le et recopiez-le.", options: null, correct: null,
    terminal: { scenario: terminal, flag: FLAG } },
  { type: "decode", prompt: intro + "Ce message a été intercepté sur le réseau de l'école. Il cache un code. Construisez la recette qui le décode, puis recopiez le code.",
    options: { input: encodeForRecipe(DECODE_FLAG, RECIPE), help: true }, correct: { answers: [DECODE_FLAG], case_sensitive: true, recipe: RECIPE } },
  { type: "robot", prompt: intro + EXTRA_TEMPLATES.robot.prompt, options: clone(EXTRA_TEMPLATES.robot.options), correct: null },
  { type: "netpuzzle", prompt: intro + "Le carré au centre est un serveur, les petits écrans sont des ordinateurs. Cliquez sur une case pour la faire tourner, jusqu'à ce que tous les ordinateurs soient reliés au serveur, sans câble qui part dans le vide.",
    options: { w: 6, h: 6, help: true }, correct: null },
  { type: "password", prompt: intro + "Un pirate essaie d'abord les mots de passe les plus courants, puis des mots du dictionnaire avec de petites variantes. Classez ces mots de passe, du plus vite deviné (en haut) au plus difficile à deviner (en bas).",
    options: clone(PRACTICAL_TEMPLATES.password.options), correct: null },
].map((q) => ({ ...q, points: 1, domain: DOMAIN, bonus: true,
  explanation: "Défi hors barème : sert seulement à repérer les candidats qui pratiquent déjà. Le résultat se lit dans le domaine « Défis bonus (hors barème) »." }));

writeFileSync("supabase/seed/admission-2026/src/outils/b1-defis.json", JSON.stringify(questions, null, 1) + "\n");
console.log(questions.length, "défis écrits");
