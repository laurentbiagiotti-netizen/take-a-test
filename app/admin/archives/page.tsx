import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";

export const dynamic = "force-dynamic";

const day = (d?: string | null) => d ? new Date(d).toLocaleString("fr-FR", { timeZone: "Europe/Paris", dateStyle: "short", timeStyle: "short" }) : "-";
const STATUS: Record<string, string> = { pending: "pas commencée", in_progress: "en cours", submitted: "rendue", expired: "temps écoulé", terminated: "interrompue" };

/** Épreuves supprimées : réglages, invitations, créneaux, copies et résultats gardés à la suppression. */
export default async function Archives() {
  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  const { data: profile } = await supabase.from("profiles").select("role").eq("id", user!.id).single();
  if (!profile || !["admin", "proctor"].includes(profile.role)) redirect("/admin");
  const { data: rows } = await supabase.from("test_archives").select("*").order("deleted_at", { ascending: false }).limit(200);
  const ids = Array.from(new Set((rows || []).map((r: any) => r.deleted_by).filter(Boolean)));
  const { data: people } = ids.length ? await supabase.from("profiles").select("id, email").in("id", ids) : { data: [] as any[] };
  const who = new Map((people || []).map((p: any) => [p.id, p.email]));
  return (
    <main className="max-w-6xl mx-auto px-6 py-10">
      <a href="/admin" className="text-sm text-muted">← Retour</a>
      <h1 className="h1 mt-2">Épreuves supprimées</h1>
      <p className="text-sm text-muted mt-1">À la suppression d&apos;une épreuve, ses questions rejoignent la banque de questions. Cette page garde le reste : réglages et mot-clé d&apos;agenda, invitations et créneaux, copies et résultats des candidats.</p>
      {(rows || []).length === 0 && <p className="mt-8 rounded-xl border border-line p-6 text-sm text-muted">Aucune épreuve supprimée pour l&apos;instant. Les épreuves supprimées avant la mise en place de cette page n&apos;y figurent pas.</p>}
      <div className="mt-6 space-y-3">
        {(rows || []).map((r: any) => {
          const s = r.settings || {};
          const results: any[] = r.results || [];
          const invites: any[] = r.invites || [];
          return (
            <details key={r.id} className="rounded-xl border border-line bg-surface p-4">
              <summary className="flex cursor-pointer flex-wrap items-center gap-x-4 gap-y-1">
                <span className="font-semibold">{r.title}</span>
                {r.formation && <span className="rounded-md bg-fg/[0.06] px-2 py-0.5 text-xs">{r.formation}</span>}
                <span className="ml-auto text-sm text-muted">{r.n_results} copie{r.n_results > 1 ? "s" : ""} · {r.n_invites} invitation{r.n_invites > 1 ? "s" : ""} · supprimée le {day(r.deleted_at)}{r.deleted_by ? ` par ${who.get(r.deleted_by) || "un administrateur"}` : ""}</span>
              </summary>
              <div className="mt-4 space-y-5 text-sm">
                <section>
                  <h2 className="font-semibold">Réglages</h2>
                  <p className="mt-1 text-muted">
                    Durée : {s.duration_minutes ?? "-"} min · seuil : {s.pass_mark ?? "-"} · mot-clé d&apos;agenda : {s.agenda_keyword ? <strong className="text-fg">{s.agenda_keyword}</strong> : "aucun"} · {s.is_published ? "publiée" : "brouillon"} · ouverture : {day(s.opens_at)} · fermeture : {day(s.closes_at)}
                  </p>
                </section>
                <section>
                  <h2 className="font-semibold">Copies et résultats ({results.length})</h2>
                  {results.length === 0 ? <p className="mt-1 text-muted">Aucun candidat n&apos;avait ouvert cette épreuve.</p> : (
                    <table className="mt-2 w-full">
                      <thead className="text-left text-xs uppercase tracking-wide text-muted"><tr><th className="py-1.5">Candidat</th><th>État</th><th>Note</th><th>Rendue le</th><th>Par domaine</th></tr></thead>
                      <tbody>
                        {results.map((x: any, i: number) => (
                          <tr key={i} className="border-t border-line align-top">
                            <td className="py-1.5">{x.full_name || ""} <span className="text-muted">{x.email}</span></td>
                            <td>{STATUS[x.status] || x.status}</td>
                            <td className="tabular-nums">{x.score != null ? `${x.score} / ${x.max_score}` : "-"}</td>
                            <td className="whitespace-nowrap text-muted">{day(x.submitted_at)}</td>
                            <td className="text-muted">{(x.report?.domains || []).map((d: any) => `${d.domain} ${d.score}/${d.max}${d.bonus ? " (hors barème)" : ""}`).join(" · ")}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  )}
                </section>
                <section>
                  <h2 className="font-semibold">Invitations et créneaux ({invites.length})</h2>
                  {invites.length === 0 ? <p className="mt-1 text-muted">Aucune invitation.</p> : (
                    <table className="mt-2 w-full">
                      <thead className="text-left text-xs uppercase tracking-wide text-muted"><tr><th className="py-1.5">Candidat</th><th>Créneau</th><th>Temps supplémentaire</th><th>Invitée le</th><th>Utilisée le</th></tr></thead>
                      <tbody>
                        {invites.map((x: any, i: number) => (
                          <tr key={i} className="border-t border-line">
                            <td className="py-1.5">{x.full_name || ""} <span className="text-muted">{x.email}</span>{x.preview ? <span className="ml-2 text-xs text-muted">(aperçu)</span> : null}</td>
                            <td className="whitespace-nowrap">{day(x.slot_at)}</td>
                            <td>{x.extra_minutes ? `${x.extra_minutes} min` : "-"}</td>
                            <td className="whitespace-nowrap text-muted">{day(x.created_at)}</td>
                            <td className="whitespace-nowrap text-muted">{day(x.used_at)}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  )}
                </section>
                <a className="inline-block underline" href={`data:application/json;charset=utf-8,${encodeURIComponent(JSON.stringify(r, null, 1))}`} download={`epreuve-supprimee-${String(r.title).replace(/[^\p{L}\p{N}]+/gu, "-").slice(0, 60)}.json`}>Télécharger la sauvegarde complète (réponses comprises)</a>
              </div>
            </details>
          );
        })}
      </div>
    </main>
  );
}
