-- ============================================================
-- LidoRank — 0098: la sezione animali, e i servizi diventano filtri
--
-- PRIMA DI AGGIUNGERE, HO GUARDATO COSA C'ERA. Dei quindici servizi che
-- Francesco elenca — bar, ristorante, docce, cabine, Wi-Fi, ombra garantita,
-- area bimbi, menu bambini, noleggio attrezzature, campi sportivi,
-- animazione, carte accettate, parcheggio, piscina, bagnino — ci sono già
-- TUTTI, aggiunti dalla 0081. Quindi qui non si duplica niente: si aggiunge
-- la sola cosa che manca davvero (gli animali) e si costruisce il pezzo che
-- rende quei campi utili, cioè la possibilità di cercarci dentro.
--
-- ─────────────────────────────────────────────────────────────
-- 1. PERCHÉ GLI ANIMALI MERITANO UNA SEZIONE E NON UNA CASELLA
--
-- «Pet friendly» da solo non dice niente a chi deve decidere. Un bagno dove
-- il cane sta solo sulla passerella e uno dove può entrare in acqua sono due
-- posti diversi, e chi parte con un labrador ha bisogno di saperlo PRIMA di
-- caricare la macchina. Per questo ci sono tre liste separate: quali animali,
-- quali servizi, e a quali condizioni.
--
-- La taglia è la distinzione che conta di più: moltissimi stabilimenti
-- accettano cani piccoli e non grandi, ed è esattamente il dato che oggi si
-- scopre telefonando.
--
-- ─────────────────────────────────────────────────────────────
-- 2. CONVIVE CON IL FATTO «accesso_cani» GIÀ RACCOLTO DAI RECENSORI
--
-- Esiste già `accesso_cani` fra i fatti dichiarati da chi scrive una
-- recensione. Non si tocca e non si fonde: sono due cose diverse e le
-- vogliamo entrambe. Il fatto dice che cosa hanno visto i bagnanti, il
-- profilo dice che cosa dichiara il gestore — e quando le due non coincidono,
-- quella differenza è un'informazione, non un errore da nascondere.
--
-- ─────────────────────────────────────────────────────────────
-- 3. I FILTRI: UNA VISTA, NON VENTI COLONNE NELLA RICERCA
--
-- La ricerca oggi interroga `beach_scores` e non sa niente dei servizi. Il
-- modo sbagliato di risolverlo è infilare venti colonne lì dentro. Il modo
-- giusto è una vista che espone, per ogni scheda, l'elenco dei servizi come
-- un insieme di etichette: così aggiungere un filtro domani non richiede di
-- cambiare la ricerca, e una sola condizione «contiene tutte queste
-- etichette» copre qualunque combinazione.
--
-- LA VISTA MOSTRA SOLO LE SCHEDE VERIFICATE, come tutto ciò che viene dal
-- profilo del gestore: i dati dichiarati valgono perché c'è un'impresa dietro
-- a dichiararli, e su una scheda non rivendicata non c'è nessuno.
--
-- UNA COSA DA SAPERE PRIMA DI USARLI: oggi nessuno ha rivendicato la propria
-- scheda, quindi questi filtri non restituiranno quasi niente. Non è un
-- difetto — è la misura esatta di quanto serve il giro di telefonate. I
-- filtri vanno costruiti ora perché siano pronti quando i profili arrivano,
-- ma non vanno messi in evidenza finché sono vuoti.
--
-- Esegui DOPO 0097. Idempotente.
-- ============================================================

-- 1) Gli animali ------------------------------------------------------------
alter table public.profilo_stabilimento
  add column if not exists animali_ammessi   text[],
  add column if not exists animali_servizi   text[],
  add column if not exists animali_regole    text[],
  add column if not exists animali_zona      text,
  add column if not exists animali_supplemento numeric(6, 2);

comment on column public.profilo_stabilimento.animali_ammessi is
  'Quali animali: cani per taglia, gatti, altri piccoli. Vuoto = non dichiarato, che NON vuol dire vietati.';
comment on column public.profilo_stabilimento.animali_zona is
  'Dove possono stare: tutta la spiaggia, una zona dedicata, solo le passerelle, solo bar e ristorante.';

alter table public.profilo_stabilimento drop constraint if exists animali_zona_valori;
alter table public.profilo_stabilimento
  add constraint animali_zona_valori check (
    animali_zona is null or animali_zona in (
      'tutta_la_spiaggia', 'zona_dedicata', 'solo_passerelle', 'solo_bar_ristorante'
    )
  );

-- I valori ammessi nelle liste stanno in una tabella invece che in un vincolo:
-- un elenco che crescerà — e che l'interfaccia deve poter leggere per
-- disegnare le caselle — non si tiene in un CHECK, che per cambiarlo
-- costringe a riscrivere la tabella.
create table if not exists public.animali_voci (
  gruppo    text not null,
  valore    text not null,
  ordine    int  not null default 100,
  primary key (gruppo, valore),
  constraint animali_voci_gruppo check (gruppo in ('ammessi', 'servizi', 'regole'))
);

insert into public.animali_voci (gruppo, valore, ordine) values
  -- Quali animali. La taglia è la distinzione che conta davvero.
  ('ammessi', 'cani_piccola_taglia',   10),
  ('ammessi', 'cani_media_taglia',     20),
  ('ammessi', 'cani_grande_taglia',    30),
  ('ammessi', 'gatti',                 40),
  ('ammessi', 'altri_piccoli',         50),

  -- I servizi. Scelti fra quelli che esistono davvero negli stabilimenti
  -- italiani, non fra quelli che fanno scena in un elenco.
  ('servizi', 'ciotole_acqua',         10),
  ('servizi', 'doccia_per_cani',       20),
  ('servizi', 'area_ombreggiata',      30),
  ('servizi', 'lettino_dedicato',      40),
  ('servizi', 'accesso_al_mare',       50),
  ('servizi', 'area_sgambatura',       60),
  ('servizi', 'sacchetti_igienici',    70),
  ('servizi', 'menu_per_cani',         80),
  ('servizi', 'ciotole_al_tavolo',     90),
  ('servizi', 'dog_sitter',           100),
  ('servizi', 'trasportino_prestito', 110),

  -- Le condizioni. Non sono servizi e non vanno mescolate: chi arriva deve
  -- sapere cosa gli verrà chiesto, non solo cosa gli viene offerto.
  ('regole',  'guinzaglio_obbligatorio',   10),
  ('regole',  'museruola_richiesta',       20),
  ('regole',  'libretto_vaccinazioni',     30),
  ('regole',  'solo_fuori_orari_di_punta', 40),
  ('regole',  'numero_massimo_per_ombrellone', 50),
  ('regole',  'supplemento_giornaliero',   60)
on conflict (gruppo, valore) do update set ordine = excluded.ordine;

alter table public.animali_voci enable row level security;
drop policy if exists "animali_voci_lettura" on public.animali_voci;
create policy "animali_voci_lettura" on public.animali_voci for select using (true);
grant select on public.animali_voci to anon, authenticated;

-- 2) I servizi come etichette cercabili --------------------------------------
-- Una riga per scheda, con l'elenco dei servizi attivi. I nomi delle etichette
-- sono quelli dei campi: chi legge la vista capisce da solo a cosa
-- corrispondono, senza una tabella di traduzione a parte.
create or replace view public.bagni_servizi as
  select b.id as beach_id,
         b.nome,
         b.localita,
         b.regione,
         b.paese,
         (
           -- `array_remove(..., null)` tiene solo i servizi dichiarati veri.
           -- Un campo nullo vuol dire «non dichiarato», e non deve diventare
           -- né un sì né un no: è la differenza fra «non ha il Wi-Fi» e «non
           -- lo sappiamo», e confonderle è il modo più rapido per far
           -- arrabbiare un gestore.
           array_remove(array[
             case when p.bar                   then 'bar'                   end,
             case when p.ristorante            then 'ristorante'            end,
             case when p.docce                 then 'docce'                 end,
             case when p.cabine                then 'cabine'                end,
             case when p.wifi                  then 'wifi'                  end,
             case when p.ombra_garantita       then 'ombra_garantita'       end,
             case when p.area_bimbi            then 'area_bimbi'            end,
             case when p.menu_bambini          then 'menu_bambini'          end,
             case when p.noleggio_attrezzature then 'noleggio_attrezzature' end,
             case when p.campi_sportivi        then 'campi_sportivi'        end,
             case when p.animazione            then 'animazione'            end,
             case when p.pagamenti_carte       then 'pagamenti_carte'       end,
             case when p.piscina               then 'piscina'               end,
             case when p.bagnino                then 'bagnino'               end,
             case when p.accesso_senza_scalini then 'accesso_senza_scalini' end,
             case when p.passerella_fino_al_mare then 'passerella_fino_al_mare' end,
             case when p.sedia_mare            then 'sedia_mare'            end,
             case when p.bagno_accessibile     then 'bagno_accessibile'     end,
             case when p.parcheggio is not null and p.parcheggio <> 'no'
                                               then 'parcheggio'            end,
             -- «Animali ammessi» è vero se è stato dichiarato almeno un
             -- animale: è l'etichetta grossolana che serve al filtro
             -- principale, mentre il dettaglio sta nelle colonne apposta.
             case when coalesce(array_length(p.animali_ammessi, 1), 0) > 0
                                               then 'animali_ammessi'       end
           ], null)
           -- E in coda i servizi per animali, uno per uno, con un prefisso
           -- che li tiene distinguibili dagli altri.
           || coalesce((select array_agg('animali_' || s) from unnest(p.animali_servizi) as s), '{}')
         ) as servizi,
         p.animali_ammessi,
         p.animali_servizi,
         p.animali_regole,
         p.animali_zona,
         p.animali_supplemento
    from public.beaches b
    join public.profilo_stabilimento p on p.beach_id = b.id
   where b.profile_status = 'verificato';

grant select on public.bagni_servizi to anon, authenticated;

-- 3) La ricerca per servizi ---------------------------------------------------
-- Una funzione sola, con l'elenco dei servizi voluti. L'operatore `@>` di
-- PostgreSQL vuol dire «contiene tutti questi»: una condizione per qualunque
-- combinazione, invece di una clausola per filtro.
create or replace function public.bagni_con_servizi(
  _servizi  text[] default null,
  _paese    text   default null,
  _localita text   default null,
  _limite   int    default 60
)
  returns table (
    beach_id uuid,
    nome     text,
    localita text,
    regione  text,
    servizi  text[]
  )
  language sql
  stable
  security definer
  set search_path = public
as $$
  select s.beach_id, s.nome, s.localita, s.regione, s.servizi
    from public.bagni_servizi s
   where (_paese    is null or s.paese = _paese)
     and (_localita is null or s.localita = _localita)
     and (
       _servizi is null
       or array_length(_servizi, 1) is null
       or s.servizi @> _servizi
     )
   order by s.nome
   limit greatest(1, least(coalesce(_limite, 60), 200));
$$;

revoke all on function public.bagni_con_servizi(text[], text, text, int) from public;
grant execute on function public.bagni_con_servizi(text[], text, text, int) to anon, authenticated;

-- Quanti bagni hanno ciascun servizio: serve all'interfaccia per non offrire
-- un filtro che darebbe zero risultati, e a noi per sapere quanto sono
-- davvero compilati i profili.
create or replace function public.conteggio_servizi(_paese text default null)
  returns table (servizio text, quanti int)
  language sql
  stable
  security definer
  set search_path = public
as $$
  select s AS servizio, count(*)::int
    from public.bagni_servizi v, unnest(v.servizi) as s
   where (_paese is null or v.paese = _paese)
   group by s
   order by count(*) desc, s;
$$;

revoke all on function public.conteggio_servizi(text) from public;
grant execute on function public.conteggio_servizi(text) to anon, authenticated;

-- 4) Niente di tutto questo tocca il punteggio --------------------------------
create or replace function public.verifica_separazione_ranking()
  returns table (oggetto text, problema text)
  language sql
  stable
as $$
  with definizioni as (
    select c.relname::text as nome, pg_get_viewdef(c.oid) as corpo
      from pg_class c
      join pg_namespace n on n.oid = c.relnamespace
     where n.nspname = 'public' and c.relkind in ('v', 'm')
    union all
    select p.proname::text, pg_get_functiondef(p.oid)
      from pg_proc p
      join pg_namespace n on n.oid = p.pronamespace
     where n.nspname = 'public' and p.prokind = 'f'
  ),
  vietati(parola) as (
    values ('rivendicazioni'), ('profile_status'), ('partner'),
           ('entitlement'), ('abbonament'), ('membership'), ('fonte'),
           ('eventi_gestore'), ('calendario_eventi'),
           ('profilo_stabilimento'), ('gruppi'), ('crocier'), ('esperienze'),
           ('specializzazion'), ('music'), ('abbonato'),
           ('public.foto'), ('storage.'),
           ('amicizie'), ('liste_utente'), ('handle'),
           ('percors'), ('tappe'),
           ('bagni_servizi'), ('animali')
  )
  select d.nome, 'riferimento vietato: ' || v.parola
    from definizioni d
    cross join vietati v
   where (d.nome ilike '%rank%' or d.nome ilike '%score%')
     and d.nome <> 'verifica_separazione_ranking'
     and d.corpo ilike '%' || v.parola || '%';
$$;

-- ============================================================
-- DOPO L'ESECUZIONE, per vedere quanto sono compilati i profili:
--     select * from public.conteggio_servizi('IT');
-- Oggi sarà vuoto o quasi, perché nessuna scheda è ancora rivendicata.
-- È la misura di quanto serve il giro di telefonate.
-- ============================================================
