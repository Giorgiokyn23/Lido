-- ============================================================
-- LidoRank — 0097: i bagni mancanti di Castiglioncello
--
-- PERCHÉ ESISTE. Francesco ha provato a recensire il Bagno Etruria e non
-- l'ha trovato. Da domani si comincia a telefonare ai gestori: una scheda
-- che non esiste è una telefonata che non si può fare, ed è il problema più
-- urgente della lista — più di qualunque funzione nuova.
--
-- DA DOVE VENGONO I DATI. Dal sito dello stabilimento, letto direttamente:
-- nome, indirizzo, comune, provincia. Niente di inventato, e niente di
-- dedotto. Le coordinate NON ci sono su quel sito e qui restano vuote: una
-- scheda senza coordinate si corregge in dieci secondi, una scheda con
-- coordinate sbagliate manda la gente sulla spiaggia accanto e nessuno se ne
-- accorge.
--
-- IL NUMERO DI CONCESSIONE NON LO METTIAMO, e questa è la parte su cui vale
-- la pena essere rigidi. Per Bagno Roma a Quercetano è arrivato il numero
-- «268/2012» da una conversazione, senza una fonte. L'identificativo di
-- concessione è l'unica cosa di questo archivio che si può verificare contro
-- il demanio, ed è il motivo per cui l'archivio vale qualcosa: un numero
-- sbagliato è peggio di un numero assente, perché un campo vuoto si vede e
-- uno pieno di una cosa falsa no. Si aggiunge quando c'è la fonte.
--
-- CASTIGLIONCELLO NON È CASTIGLIONE DELLA PESCAIA. La 0039 riguarda il
-- secondo (provincia di Grosseto); questo è il primo, frazione di Rosignano
-- Marittimo in provincia di Livorno. Due posti diversi a centoventi
-- chilometri di distanza, con nomi che si somigliano: metterli nella stessa
-- località sarebbe un errore difficile da scoprire dopo.
--
-- Idempotente: inserisce solo ciò che non c'è già, confrontando nome e
-- località senza distinzione fra maiuscole e minuscole.
-- ============================================================

-- 1) Che cosa c'è già -------------------------------------------------------
-- Prima di inserire, questa riga dice cosa esiste. Se il nome c'è già scritto
-- in un altro modo («Bagno Etruria» invece di «Bagni Etruria»), l'inserimento
-- qui sotto NON lo riconosce e crea un doppione: in quel caso si corregge il
-- nome esistente invece di aggiungerne uno nuovo.
--
--   select id, nome, localita, id_concessione, profile_status
--     from public.beaches
--    where localita ilike '%castiglioncello%' or localita ilike '%quercetano%'
--    order by nome;

-- 2) Gli stabilimenti -------------------------------------------------------
insert into public.beaches (nome, localita, regione, paese, tipo, categoria, fonte)
select v.nome, v.localita, 'Toscana', 'IT', 'stabilimento', 'Stabilimento Balneare', v.fonte
  from (values
    -- Lungomare Colombo 3, 57016 Castiglioncello (Rosignano Marittimo, LI).
    -- Telefono 0586 752476, info@bagnietruria.it, P.IVA IT01783430497.
    -- Ragione sociale sul loro sito: «Bagno Etruria di Donati Fabio» — al
    -- singolare — mentre il nome commerciale è «Bagni Etruria». Usiamo il
    -- nome commerciale, che è quello con cui la gente lo cerca.
    ('Bagni Etruria', 'Castiglioncello', 'sito ufficiale bagnietruria.it'),

    -- Quercetano è la baia a sud di Castiglioncello, nello stesso comune.
    -- Senza numero di concessione, per la ragione scritta in cima.
    ('Bagno Roma Quercetano', 'Castiglioncello', 'segnalazione da verificare')
  ) as v(nome, localita, fonte)
 where not exists (
   select 1 from public.beaches b
    where lower(btrim(b.nome)) = lower(btrim(v.nome))
      and lower(btrim(b.localita)) = lower(btrim(v.localita))
 );

-- ============================================================
-- DOPO L'ESECUZIONE, per avere subito l'indirizzo delle schede da passare a
-- chi deve recensirle:
--
--   select id, nome, localita, 'https://lidorank.com/lido/' || id as scheda
--     from public.beaches
--    where localita ilike 'Castiglioncello'
--    order by nome;
--
-- NOTA sul nome «Bagno Roma». In archivio esiste già un «Bagni Roma» a
-- Livorno, che è un altro stabilimento: quello di Quercetano è distinto e si
-- chiama così apposta. Se dopo l'esecuzione la ricerca ne mostra due simili,
-- non è un doppione — sono due bagni diversi.
-- ============================================================
