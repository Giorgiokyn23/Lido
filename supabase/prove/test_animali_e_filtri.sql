-- ============================================================
-- PROVA della 0098 — animali e filtri sui servizi
-- Si incolla nel SQL editor. L'errore finale è voluto e annulla tutto.
-- ============================================================

do $$
declare
  v_bagno    uuid;
  v_altro    uuid;
  v_n        int;
  v_servizi  text[];
  v_esiti    text := '';
  v_ok       boolean;
begin
  -- Due schede: una verificata, una no. Servono entrambe, perché metà delle
  -- prove riguarda proprio chi NON deve comparire.
  select id into v_bagno from public.beaches where profile_status = 'verificato' limit 1;
  if v_bagno is null then
    raise exception 'PROVA NON ESEGUITA: serve almeno una scheda con profile_status = verificato.';
  end if;
  select id into v_altro from public.beaches
   where profile_status <> 'verificato' limit 1;

  -- Si lavora sul profilo esistente senza distruggerlo: tutto viene annullato
  -- alla fine, ma intanto meglio non toccare colonne che non c'entrano.
  insert into public.profilo_stabilimento (beach_id) values (v_bagno)
  on conflict (beach_id) do nothing;

  update public.profilo_stabilimento
     set bar = true,
         wifi = null,              -- non dichiarato
         piscina = false,          -- dichiarato assente
         animali_ammessi = array['cani_piccola_taglia', 'cani_media_taglia'],
         animali_servizi = array['ciotole_acqua', 'doccia_per_cani'],
         animali_regole  = array['guinzaglio_obbligatorio'],
         animali_zona = 'zona_dedicata',
         animali_supplemento = 5.00
   where beach_id = v_bagno;

  -- ---------------------------------------------------------------
  -- 1. Le voci degli animali sono in archivio e leggibili.
  -- ---------------------------------------------------------------
  select count(*) into v_n from public.animali_voci;
  v_esiti := v_esiti || format(E'\n 1. l''elenco delle voci esiste .............. %s',
    case when v_n >= 20 then 'PASSA (' || v_n || ' voci)' else 'FALLISCE (' || v_n || ')' end);

  -- ---------------------------------------------------------------
  -- 2. I tre gruppi sono separati: animali, servizi e regole non si
  --    mescolano. Una regola presentata come servizio ingannerebbe chi legge.
  -- ---------------------------------------------------------------
  select count(distinct gruppo) into v_n from public.animali_voci;
  v_esiti := v_esiti || format(E'\n 2. ammessi, servizi e regole distinti ...... %s',
    case when v_n = 3 then 'PASSA' else 'FALLISCE (' || v_n || ' gruppi)' end);

  -- ---------------------------------------------------------------
  -- 3. Una zona inventata viene rifiutata.
  -- ---------------------------------------------------------------
  begin
    update public.profilo_stabilimento set animali_zona = 'ovunque_tranne_il_mare'
     where beach_id = v_bagno;
    v_ok := false;
  exception when check_violation then
    v_ok := true;
  end;
  v_esiti := v_esiti || format(E'\n 3. zona inventata rifiutata ................ %s',
    case when v_ok then 'PASSA' else 'FALLISCE' end);

  -- ---------------------------------------------------------------
  -- 4. UN CAMPO NON DICHIARATO NON DIVENTA UN «NO».
  --    È la distinzione che tiene in piedi tutto: «non ha il Wi-Fi» e «non
  --    lo sappiamo» sono due cose diverse, e confonderle è il modo più
  --    rapido per far arrabbiare un gestore.
  -- ---------------------------------------------------------------
  select servizi into v_servizi from public.bagni_servizi where beach_id = v_bagno;
  v_ok := not ('wifi' = any(v_servizi))        -- era null
      and not ('piscina' = any(v_servizi))     -- era false
      and ('bar' = any(v_servizi));            -- era true
  v_esiti := v_esiti || format(E'\n 4. «non dichiarato» non diventa «no» ....... %s',
    case when v_ok then 'PASSA' else 'FALLISCE' end);

  -- ---------------------------------------------------------------
  -- 5. Gli animali entrano nei filtri: l'etichetta grossolana e quelle
  --    di dettaglio, con il prefisso che le tiene distinguibili.
  -- ---------------------------------------------------------------
  v_ok := ('animali_ammessi' = any(v_servizi))
      and ('animali_ciotole_acqua' = any(v_servizi))
      and ('animali_doccia_per_cani' = any(v_servizi));
  v_esiti := v_esiti || format(E'\n 5. i servizi per animali sono cercabili .... %s',
    case when v_ok then 'PASSA' else 'FALLISCE' end);

  -- ---------------------------------------------------------------
  -- 6. UNA SCHEDA NON RIVENDICATA NON COMPARE, anche se ha un profilo
  --    compilato: i dati dichiarati valgono perché c'è un'impresa dietro a
  --    dichiararli, e su una scheda non rivendicata non c'è nessuno.
  -- ---------------------------------------------------------------
  if v_altro is not null then
    insert into public.profilo_stabilimento (beach_id, bar) values (v_altro, true)
    on conflict (beach_id) do update set bar = true;
    select count(*) into v_n from public.bagni_servizi where beach_id = v_altro;
    v_esiti := v_esiti || format(E'\n 6. le schede non verificate restano fuori .. %s',
      case when v_n = 0 then 'PASSA' else 'FALLISCE' end);
  else
    v_esiti := v_esiti || E'\n 6. le schede non verificate restano fuori .. SALTATA (nessuna disponibile)';
  end if;

  -- ---------------------------------------------------------------
  -- 7. Il filtro vuole TUTTI i servizi chiesti, non almeno uno: chi cerca
  --    «bar e piscina» non vuole un bagno col solo bar.
  -- ---------------------------------------------------------------
  select count(*) into v_n from public.bagni_con_servizi(array['bar'])
   where beach_id = v_bagno;
  v_ok := (v_n = 1);
  select count(*) into v_n from public.bagni_con_servizi(array['bar', 'piscina'])
   where beach_id = v_bagno;
  v_ok := v_ok and (v_n = 0);
  v_esiti := v_esiti || format(E'\n 7. il filtro li vuole tutti, non uno ....... %s',
    case when v_ok then 'PASSA' else 'FALLISCE' end);

  -- ---------------------------------------------------------------
  -- 8. Senza filtri la funzione restituisce comunque le schede: un elenco
  --    vuoto di filtri non deve voler dire «nessun risultato».
  -- ---------------------------------------------------------------
  select count(*) into v_n from public.bagni_con_servizi(null);
  v_ok := (v_n >= 1);
  select count(*) into v_n from public.bagni_con_servizi(array[]::text[]);
  v_ok := v_ok and (v_n >= 1);
  v_esiti := v_esiti || format(E'\n 8. nessun filtro = tutte le schede ......... %s',
    case when v_ok then 'PASSA' else 'FALLISCE' end);

  -- ---------------------------------------------------------------
  -- 9. Il conteggio per servizio funziona: serve a non offrire un filtro
  --    che darebbe zero risultati.
  -- ---------------------------------------------------------------
  select quanti into v_n from public.conteggio_servizi(null) where servizio = 'bar';
  v_esiti := v_esiti || format(E'\n 9. il conteggio per servizio risponde ...... %s',
    case when coalesce(v_n, 0) >= 1 then 'PASSA' else 'FALLISCE' end);

  -- ---------------------------------------------------------------
  -- 10. Niente di tutto questo tocca il punteggio.
  -- ---------------------------------------------------------------
  select count(*) into v_n from public.verifica_separazione_ranking();
  v_esiti := v_esiti || format(E'\n10. animali e filtri fuori dal ranking ...... %s',
    case when v_n = 0 then 'PASSA' else 'FALLISCE (' || v_n || ')' end);

  raise exception E'\n\n=== PROVA 0098 — animali e filtri ===%\n\n(Questo errore è voluto: annulla tutto quello che la prova ha scritto.)\n', v_esiti;
end $$;
