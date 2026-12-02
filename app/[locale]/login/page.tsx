"use client";

import { useEffect, useState } from "react";
import { useTranslations } from "next-intl";
import { Link } from "@/i18n/navigation";
import { useRouter } from "@/i18n/navigation";
import { createClient } from "@/lib/supabase/client";

/**
 * Accesso: password oppure codice via email.
 *
 * ─────────────────────────────────────────────────────────────
 * PERCHÉ ORA C'È LA PASSWORD, dopo averla rifiutata tre volte.
 *
 * L'obiezione che facevo — la password è la cosa più rubata del web, chi entra
 * una volta al mese la dimentica comunque — resta vera, ma rispondeva alla
 * domanda sbagliata. L'attrito vero non era l'assenza della password: era che
 * dopo un logout serviva per forza un giro via email. Per chi prova il
 * prodotto dieci volte al giorno è una tortura, e per un bagnino che entra
 * tre volte a stagione è il momento esatto in cui molla.
 *
 * ─────────────────────────────────────────────────────────────
 * LA REGISTRAZIONE RESTA SENZA PASSWORD. È la parte che conta.
 *
 * Chiedere di inventare una password PRIMA di lasciare una recensione costa
 * recensioni, e le recensioni sono la cosa più scarsa che abbiamo: ogni campo
 * messo prima dell'obiettivo ne perde una quota, ed è il risultato più solido
 * che esista sugli imbuti. Quindi: si entra la prima volta con un codice, e
 * la password si aggiunge DOPO, dal proprio profilo, da chi vuole rientrare
 * in fretta. Comodità per chi torna, nessun pedaggio per chi arriva.
 *
 * ─────────────────────────────────────────────────────────────
 * NIENTE «PASSWORD DIMENTICATA», ED È VOLUTO.
 *
 * Il recupero esiste già e si chiama «entra con un codice»: si entra, e si
 * cambia la password dal profilo. Un percorso di reimpostazione separato
 * sarebbe una pagina in più, un'altra email, un altro indirizzo che può
 * scadere — tutto per fare una cosa che si fa già. Meno pezzi, meno cose che
 * si rompono il giorno della presentazione.
 */

// Il passo e l'indirizzo sopravvivono a un ricaricamento.
const CHIAVE = "lidorank_accesso";

// Quante cifre ha il codice: Supabase lo genera fra 6 e 10 secondo
// l'impostazione del progetto, e il nostro ne manda 8. Sta scritto qui una
// volta sola invece che sparso fra maxLength, slice e il controllo del
// pulsante.
const LUNGHEZZA = Math.min(
  10,
  Math.max(6, Number(process.env.NEXT_PUBLIC_LUNGHEZZA_CODICE) || 8)
);

/** Minimo per una password nuova. Più severo di quanto chieda Supabase. */
const PASSWORD_MINIMA = 10;

export default function LoginPage() {
  const t = useTranslations("login");
  const router = useRouter();

  /** «password» per chi torna, «codice» per chi arriva o l'ha dimenticata. */
  const [modo, setModo] = useState<"password" | "codice">("password");
  const [passo, setPasso] = useState<"email" | "codice">("email");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [codice, setCodice] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [suggerisciCodice, setSuggerisciCodice] = useState(false);
  const [loading, setLoading] = useState(false);
  const [attesa, setAttesa] = useState(0);

  useEffect(() => {
    try {
      const salvato = sessionStorage.getItem(CHIAVE);
      if (salvato) {
        const d = JSON.parse(salvato) as { email?: string; passo?: string };
        if (d.email) setEmail(d.email);
        if (d.passo === "codice") {
          setModo("codice");
          setPasso("codice");
        }
      }
    } catch {
      // Navigazione privata o storage bloccato: si riparte dal primo passo.
    }
    if (new URLSearchParams(window.location.search).get("errore") === "link") {
      setModo("codice");
      setError(t("errLink"));
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    try {
      if (modo === "codice" && passo === "codice" && email) {
        sessionStorage.setItem(CHIAVE, JSON.stringify({ email, passo }));
      } else if (passo === "email") {
        sessionStorage.removeItem(CHIAVE);
      }
    } catch {
      // Lo storage è un comodo in più, non una dipendenza.
    }
  }, [modo, passo, email]);

  // Supabase accetta una nuova richiesta per lo stesso indirizzo ogni 60
  // secondi: mostriamo il conto alla rovescia invece di far sbattere la
  // persona contro un errore.
  useEffect(() => {
    if (attesa <= 0) return;
    const id = setInterval(() => setAttesa((s) => s - 1), 1000);
    return () => clearInterval(id);
  }, [attesa]);

  function messaggio(e: { status?: number; message?: string } | null): string {
    const msg = e?.message ?? "";
    if (e?.status === 429 || /rate/i.test(msg)) return t("errRate");
    if (/expired|invalid/i.test(msg)) return t("errCodice");
    return t("errGeneric");
  }

  async function entraConPassword(e: React.FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    setSuggerisciCodice(false);
    const supabase = createClient();
    const { error } = await supabase.auth.signInWithPassword({
      email: email.trim(),
      password,
    });
    setLoading(false);
    if (error) {
      /**
       * «Credenziali non valide» copre DUE casi che non possiamo distinguere:
       * password sbagliata, oppure account che una password non ce l'ha mai
       * avuta — chi si è registrato con un codice. E non possiamo nemmeno
       * dire quale dei due, perché rivelare se un indirizzo è registrato è
       * un modo di spifferare chi sta su LidoRank.
       *
       * Quindi il messaggio copre entrambi e offre la via che funziona in
       * tutti e due i casi: il codice.
       */
      setError(t("errPassword"));
      setSuggerisciCodice(true);
      return;
    }
    router.push("/profilo");
    router.refresh();
  }

  async function inviaCodice(e: React.FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    const supabase = createClient();
    const { error } = await supabase.auth.signInWithOtp({
      email: email.trim(),
      options: {
        shouldCreateUser: true,
        emailRedirectTo: `${window.location.origin}/auth/confirm`,
      },
    });
    setLoading(false);
    if (error) {
      setError(messaggio(error as { status?: number; message?: string }));
      return;
    }
    setPasso("codice");
    setAttesa(60);
  }

  async function verificaCodice(e: React.FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    const supabase = createClient();
    const { error } = await supabase.auth.verifyOtp({
      email: email.trim(),
      token: codice.replace(/\D/g, ""),
      type: "email",
    });
    setLoading(false);
    if (error) {
      setError(messaggio(error as { status?: number; message?: string }));
      return;
    }
    try {
      sessionStorage.removeItem(CHIAVE);
    } catch {
      // ignorabile
    }
    router.push("/profilo");
    router.refresh();
  }

  const campo =
    "w-full rounded-xl border border-sea-200 px-4 py-3 text-sea-900 focus:border-sea-400 focus:outline-none focus:ring-2 focus:ring-sea-200";
  const linguetta = (attiva: boolean) =>
    `flex-1 rounded-xl px-4 py-2.5 text-sm font-semibold transition ${
      attiva ? "bg-white text-sea-900 shadow-sm" : "text-sea-600 hover:text-sea-800"
    }`;

  return (
    <div className="mx-auto max-w-md">
      <Link href="/" className="text-sm text-sea-500 hover:underline">
        ← Home
      </Link>
      <div className="mt-4 rounded-2xl border border-sea-100 bg-white p-8 shadow-sm">
        <h1 className="text-2xl font-bold text-sea-900">{t("title")}</h1>

        {passo === "email" ? (
          <>
            <div className="mt-5 flex gap-1 rounded-2xl bg-sea-50 p-1">
              <button
                type="button"
                onClick={() => {
                  setModo("password");
                  setError(null);
                  setSuggerisciCodice(false);
                }}
                className={linguetta(modo === "password")}
              >
                {t("conPassword")}
              </button>
              <button
                type="button"
                onClick={() => {
                  setModo("codice");
                  setError(null);
                  setSuggerisciCodice(false);
                }}
                className={linguetta(modo === "codice")}
              >
                {t("conCodice")}
              </button>
            </div>

            <p className="mt-3 text-sm text-sea-500">
              {modo === "password" ? t("introPassword") : t("introCodice")}
            </p>

            <form
              onSubmit={modo === "password" ? entraConPassword : inviaCodice}
              className="mt-4 space-y-3"
            >
              <input
                type="email"
                required
                autoComplete="email"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                placeholder={t("emailPlaceholder")}
                className={campo}
              />

              {modo === "password" ? (
                <input
                  type="password"
                  required
                  autoComplete="current-password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  placeholder={t("passwordPlaceholder")}
                  className={campo}
                />
              ) : null}

              {error ? (
                <p className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>
              ) : null}

              {suggerisciCodice ? (
                <button
                  type="button"
                  onClick={() => {
                    setModo("codice");
                    setError(null);
                    setSuggerisciCodice(false);
                  }}
                  className="w-full rounded-lg bg-sea-50 px-3 py-2 text-left text-sm text-sea-700 hover:bg-sea-100"
                >
                  {t("provaIlCodice")}
                </button>
              ) : null}

              <button
                type="submit"
                disabled={loading}
                className="w-full rounded-xl bg-sea-500 px-5 py-3 font-semibold text-white transition hover:bg-sea-600 disabled:opacity-60"
              >
                {loading
                  ? t("submitting")
                  : modo === "password"
                    ? t("entra")
                    : t("submitCodice")}
              </button>
            </form>

            {modo === "codice" ? (
              /* Via di ritorno per chi un codice ce l'ha già: ha chiuso la
                 scheda, ha cliccato il link e si è ritrovato qui, o ha
                 chiesto il codice dal telefono e lo scrive dal computer. */
              <button
                onClick={() => {
                  if (!email.trim()) {
                    setError(t("errEmailPrima"));
                    return;
                  }
                  setError(null);
                  setPasso("codice");
                }}
                className="mt-4 text-xs text-sea-500 underline underline-offset-2"
              >
                {t("giaCodice")}
              </button>
            ) : (
              <p className="mt-4 text-xs leading-relaxed text-sea-400">{t("primaVolta")}</p>
            )}
          </>
        ) : (
          <>
            <p className="mt-1 text-sm text-sea-500">{t("codiceIntro", { email })}</p>
            <form onSubmit={verificaCodice} className="mt-6 space-y-3">
              <input
                inputMode="numeric"
                autoComplete="one-time-code"
                required
                maxLength={LUNGHEZZA}
                value={codice}
                onChange={(e) => setCodice(e.target.value.replace(/\D/g, "").slice(0, LUNGHEZZA))}
                placeholder={"0".repeat(LUNGHEZZA)}
                aria-label={t("codiceLabel")}
                className={`${campo} text-center text-2xl font-bold tracking-[0.25em]`}
              />
              {error ? (
                <p className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{error}</p>
              ) : null}
              <button
                type="submit"
                disabled={loading || codice.length < LUNGHEZZA}
                className="w-full rounded-xl bg-sea-500 px-5 py-3 font-semibold text-white transition hover:bg-sea-600 disabled:opacity-60"
              >
                {loading ? t("submitting") : t("verifica")}
              </button>
            </form>

            <div className="mt-4 flex flex-wrap items-center justify-between gap-2 text-xs">
              <button
                onClick={() => {
                  setPasso("email");
                  setCodice("");
                  setError(null);
                }}
                className="text-sea-500 underline underline-offset-2"
              >
                {t("cambiaEmail")}
              </button>
              <button
                onClick={(e) => (attesa > 0 ? undefined : inviaCodice(e))}
                disabled={attesa > 0 || loading}
                className="text-sea-500 underline underline-offset-2 disabled:no-underline disabled:opacity-60"
              >
                {attesa > 0 ? t("reinviaFra", { secondi: attesa }) : t("reinvia")}
              </button>
            </div>

            <p className="mt-4 rounded-lg bg-sea-50 px-3 py-2 text-xs text-sea-600">
              {t("ancheLink")}
            </p>
          </>
        )}

        <p className="mt-4 text-xs text-sea-400">{t("anonNote")}</p>
      </div>

      <p className="mt-3 text-center text-[11px] text-sea-400">
        {t("passwordMinima", { n: PASSWORD_MINIMA })}
      </p>
    </div>
  );
}
