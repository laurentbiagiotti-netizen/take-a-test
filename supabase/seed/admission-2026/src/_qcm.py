"""Outils communs aux QCM écrits au format RAW (b3_v6.py, m2.py).

RAW : (énoncé, [bonnes réponses], [mauvaises réponses], domaine, explication).
build(RAW) rend le format des autres sources : (énoncé, [4 réponses], "A" ou "A,B,D", domaine, explication).
"""
import json, pathlib

OUT = pathlib.Path(__file__).resolve().parent.parent


def build(raw):
    out = []
    for i, (prompt, good, bad, domain, expl) in enumerate(raw):
        assert len(good) + len(bad) == 4, prompt
        slot = (i * 3 + 1) % 4          # place de la bonne réponse (ou de l'intrus), répartie sur A à D
        if len(good) == 1:
            opts = bad[:slot] + good + bad[slot:]
            ans = "ABCD"[slot]
        else:
            opts = good[:slot] + bad + good[slot:]
            ans = ",".join(l for k, l in enumerate("ABCD") if k != slot)
        assert len(set(opts)) == 4, prompt
        out.append((prompt, opts, ans, domain, expl))
    return out


def write(name, title, desc, formation, q, floors, shuffle_questions, minutes=50, pass_mark=25):
    ids = "abcd"
    questions = []
    for prompt, opts, ans, domain, expl in q:
        correct = [ids["ABCD".index(a)] for a in ans.split(",")]
        questions.append({"type": "mcq_multi" if len(correct) > 1 else "mcq_single", "prompt": prompt,
                          "options": [{"id": k, "text": t} for k, t in zip(ids, opts)],
                          "correct": correct, "points": 1, "domain": domain, "explanation": expl})
    exam = {"format": "cybersup-exam", "version": 1,
            "test": {"title": title, "description": desc, "formation": formation,
                     "duration_minutes": minutes, "pass_mark": pass_mark, "domain_floors": floors,
                     "invite_only": True, "shuffle_questions": shuffle_questions, "shuffle_options": True},
            "questions": questions}
    (OUT / f"{name}.cybersup-exam.json").write_text(json.dumps(exam, ensure_ascii=False, indent=1) + "\n")
    seed = {"title": title, "description": desc,
            "questions": [{"position": n, **x} for n, x in enumerate(questions, 1)]}
    (OUT / f"{name}.json").write_text(json.dumps(seed, ensure_ascii=False, indent=1) + "\n")
    print(name, ":", len(questions), "questions écrites")
