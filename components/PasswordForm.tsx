"use client";

import { useState } from "react";
import { useTranslations } from "next-intl";
import { createClient } from "@/lib/supabase/client";

/** Minimo per una password nuova. Più severo di quanto chieda Supabase. */
const MINIMA = 10;

/**
 * Imposta o cambia la password, dal proprio profilo.
 *
 * STA QUI E NON NELLA REGISTRAZIONE, ed è la decisione che tiene insieme le
 * due esigenze opposte. Chiedere di inventare una password prima di lasciare
 * una recensione costa recensioni — ogni campo messo prima dell'obiettivo ne
 * perde una quota — e le recensioni sono la cosa più scarsa che abbiamo. Ma
 * chi torna vuole entrare in due secondi. Quindi: la prima volta si entra con
 * un codice, e la password la aggiunge dopo chi ha capito che gli serve.
 *
 * DIECI CARATTERI, NON OTTO. Costa un secondo in più a chi la sceglie e
 * cambia radicalmente quanto tempo serve a indovinarla. Il controllo è qui e
 * anche su Supabase: questo si aggira disattivando JavaScript, quello no.
 *
 * NIENTE INDICATORE DI «FORZA» con le barrette colorate. Misurano male — una
 * password lunga di parole comuni passa per debole e «Estate2026!» per forte,
 * quando è il contrario — e insegnano alla gente a sostituire la a con la @
 * credendo di aver fatto qualcosa. Meglio una regola sola, detta chiara.
 */
export function PasswordForm() {
  const t = useTranslations("password");
  const [apri, setApri] = useState(false);
  const [nuova, setNuova] = useState("");
  const [ripeti, setRipeti] = useState("");
  const [attesa, setAttesa] = useState(false);
  const [errore, setErrore] = useState<string | null>(null);
  const [fatto, setFatto] = useState(false);

  /**
   * NON PROVIAMO A INDOVINARE SE UNA PASSWORD C'È GIÀ.
   *
   * Supabase non espone un campo «ha la password», e ricavarlo dai metodi di
   * accesso dà risposte sbagliate nei casi che contano. Un'etichetta che dice
   * «imposta» a chi ce l'ha già, o «cambia» a chi non ce l'ha, è peggio di
   * un'etichetta neutra: fa dubitare della propria memoria. Quindi il
   * pulsante dice la stessa cosa a tutti, e l'operazione è la stessa in
   * entrambi i casi — scriverne una nuova.
   */

  const corta = nuova.length > 0 && nuova.length < MINIMA;
  const diverse = ripeti.length > 0 && nuova !== ripeti;
  const valida = nuova.length >= MINIMA && nuova === ripeti;

  async function salva(e: React.FormEvent) {
    e.preventDefault();
    if (!valida) return;
    setAttesa(true);
    setErrore(null);
    const supabase = createClient();
    const { error } = await supabase.auth.updateUser({ password: nuova });
    setAttesa(false);
    if (error) {
      const m = error.message || "";
      // Supabase rifiuta le password trovate nelle fughe di dati, se la
      // protezione è accesa nel progetto. Vale la pena dirlo per esteso:
      // «non valida» farebbe pensare a un problema di formato.
      if (/pwned|leaked|compromis/i.test(m)) setErrore(t("errTrapelata"));
      else if (/short|least/i.test(m)) setErrore(t("errCorta", { n: MINIMA }));
      else setErrore(t("errGenerico"));
      return;
    }
    setNuova("");
    setRipeti("");
    setFatto(true);
    setApri(false);
  }

  const campo =
    "mt-1 w-full rounded-xl border border-sea-200 px-4 py-3 text-sea-900 focus:border-sea-400 focus:outline-none focus:ring-2 focus:ring-sea-200";

  if (!apri) {
    return (
      <section className="rounded-2xl border border-sea-100 bg-white p-5 shadow-sm">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div className="min-w-0">
            <h2 className="text-sm font-semibold text-sea-800">{t("titolo")}</h2>
            <p className="mt-0.5 text-xs text-sea-500">{t("intro")}</p>
          </div>
          <button
            onClick={() => {
              setApri(true);
              setFatto(false);
            }}
            className="shrink-0 rounded-xl border border-sea-300 px-4 py-2 text-sm font-medium text-sea-700 transition hover:bg-sea-50"
          >
            {t("imposta")}
          </button>
        </div>
        {fatto ? (
          <p className="mt-3 rounded-lg bg-emerald-50 px-3 py-2 text-sm text-emerald-800">
            {t("salvata")}
          </p>
        ) : null}
      </section>
    );
  }

  return (
    <section className="rounded-2xl border border-sea-100 bg-white p-5 shadow-sm">
      <h2 className="text-sm font-semibold text-sea-800">{t("titolo")}</h2>
      <p className="mt-0.5 text-xs text-sea-500">{t("regola", { n: MINIMA })}</p>

      <form onSubmit={salva} className="mt-3 space-y-3">
        <div>
          <label htmlFor="pw_nuova" className="text-xs font-medium text-sea-700">
            {t("nuova")}
          </label>
          <input
            id="pw_nuova"
            type="password"
            autoComplete="new-password"
            value={nuova}
            onChange={(e) => setNuova(e.target.value)}
            className={campo}
          />
          {corta ? (
            <p className="mt-1 text-[11px] text-amber-700">{t("errCorta", { n: MINIMA })}</p>
          ) : null}
        </div>

        <div>
          <label htmlFor="pw_ripeti" className="text-xs font-medium text-sea-700">
            {t("ripeti")}
          </label>
          <input
            id="pw_ripeti"
            type="password"
            autoComplete="new-password"
            value={ripeti}
            onChange={(e) => setRipeti(e.target.value)}
            className={campo}
          />
          {diverse ? (
            <p className="mt-1 text-[11px] text-amber-700">{t("errDiverse")}</p>
          ) : null}
        </div>

        {errore ? (
          <p className="rounded-lg bg-red-50 px-3 py-2 text-sm text-red-700">{errore}</p>
        ) : null}

        <div className="flex gap-2">
          <button
            type="submit"
            disabled={attesa || !valida}
            className="flex-1 rounded-xl bg-sea-500 px-5 py-2.5 text-sm font-semibold text-white transition hover:bg-sea-600 disabled:opacity-60"
          >
            {attesa ? t("salvo") : t("salva")}
          </button>
          <button
            type="button"
            onClick={() => {
              setApri(false);
              setNuova("");
              setRipeti("");
              setErrore(null);
            }}
            className="rounded-xl border border-sea-200 px-4 py-2.5 text-sm text-sea-600 transition hover:bg-sea-50"
          >
            {t("annulla")}
          </button>
        </div>
      </form>

      <p className="mt-3 text-[11px] leading-relaxed text-sea-400">{t("nota")}</p>
    </section>
  );
}
