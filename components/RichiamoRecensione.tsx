"use client";

import { useEffect, useState } from "react";
import { useTranslations } from "next-intl";
import { PortaAccesso } from "@/components/PortaAccesso";
import { createClient } from "@/lib/supabase/client";

/**
 * Il pulsante «Lascia una recensione».
 *
 * DOVE METTERE LA SOVRAIMPRESSIONE, e perché qui c'è un interruttore.
 *
 * Francesco la vuole al clic, prima della recensione. Il mio parere è che
 * vada dopo, e la ragione non è di gusto: oggi la cosa più scarsa che abbiamo
 * sono le recensioni — ne servono dieci per bagno solo per entrare in
 * classifica — mentre gli account sono un mezzo. Ogni schermata messa PRIMA
 * di un'azione ne perde una quota, ed è il risultato più solido che esista
 * sugli imbuti di conversione. In più il momento in cui una persona è più
 * disposta a creare un account non è prima di scrivere: è subito dopo aver
 * scritto, quando ha appena dato qualcosa e vuole che non si perda. Quel
 * momento è già coperto dal pannello che compare a recensione inviata.
 *
 * Siccome è una decisione di prodotto e non mia, sta in una costante.
 * Francesco l'ha chiesta due volte e con l'uscita «continua senza profilo»
 * ben visibile, quindi è accesa: chi vuole solo scrivere lo fa in un clic in
 * più, non in dieci. Resta una riga da cambiare se i numeri dicessero il
 * contrario — e il modo di saperlo è contare le recensioni al giorno prima e
 * dopo questa modifica, non discuterne.
 */
const GATE_PRIMA_DELLA_RECENSIONE = true;

export function RichiamoRecensione({
  classe,
  etichetta,
  ancora = "scrivi-recensione",
}: {
  classe: string;
  etichetta: string;
  /** Dove portare chi sceglie di continuare senza profilo. In home non c'è
      ancora un bagno scelto, quindi si va alla ricerca invece che al modulo. */
  ancora?: string;
}) {
  const t = useTranslations("accesso");
  const [porta, setPorta] = useState(false);

  /**
   * CHI È GIÀ ENTRATO NON DEVE VEDERE LA PORTA.
   *
   * Questo mancava, ed è il difetto che ha bloccato Francesco la prima sera:
   * cliccava «Lascia una recensione» da collegato, e si vedeva aprire una
   * finestra che gli chiedeva di creare un profilo o di accedere. Sceglieva
   * «ho già un profilo», scriveva la sua email, e riceveva un codice che non
   * gli serviva — o, al secondo tentativo entro il minuto, sempre lo stesso
   * errore di troppi invii. Un giro chiuso, su un passaggio che per lui non
   * aveva nessuna ragione di esistere.
   *
   * Si legge nel browser, non sul server: la scheda del bagno è in cache, e
   * calcolare lassù chi sta guardando la renderebbe dinamica per tutti.
   * Finché non si sa, il varco resta chiuso — meglio una finestra di troppo a
   * chi è anonimo che lasciarla comparire a chi è già dentro.
   */
  const [collegato, setCollegato] = useState<boolean | null>(null);
  useEffect(() => {
    let vivo = true;
    createClient()
      .auth.getUser()
      .then(({ data }) => {
        if (vivo) setCollegato(!!data.user);
      });
    return () => {
      vivo = false;
    };
  }, []);

  function vaiAvanti() {
    setPorta(false);
    const bersaglio = document.getElementById(ancora);
    if (bersaglio) bersaglio.scrollIntoView({ behavior: "smooth", block: "start" });
    else window.location.hash = `#${ancora}`;
  }

  return (
    <>
      <a
        href={`#${ancora}`}
        className={classe}
        onClick={(e) => {
          if (!GATE_PRIMA_DELLA_RECENSIONE) return;
          // Già collegato: si va diritti al modulo, senza chiedere niente.
          if (collegato) return;
          e.preventDefault();
          setPorta(true);
        }}
      >
        {etichetta}
      </a>

      <PortaAccesso
        aperto={porta}
        onChiudi={() => setPorta(false)}
        onContinuaSenza={vaiAvanti}
        titolo={t("titoloRecensione")}
        sottotitolo={t("sottotitoloRecensione")}
      />
    </>
  );
}
