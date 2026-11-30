# Architettura e configurazione

## Tecnologie

- **Vite 8** serve il progetto in sviluppo e genera la build statica.
- **TypeScript** controlla i moduli dell’applicazione.
- **Three.js** costruisce e renderizza la scena WebGL 2.
- **GSAP ScrollTrigger** converte lo scroll nativo in un progresso stabile.
- **HTML e CSS** forniscono contenuti semantici, layout, navigazione e la modalità senza WebGL.

## Avvio e percorso dei dati

`index.html` contiene il canvas e le aree semantiche. Il plugin HTML in `vite.config.ts` genera i collegamenti di navigazione e le otto sezioni a partire da `src/chapters.json`.

`src/main.ts` carica la scena in modo differito, registra la progressione e coordina la preferenza di movimento ridotto e la visibilità della scheda. `src/scroll.ts` usa ScrollTrigger per convertire lo scroll nativo in un valore tra zero e uno. Un’interpolazione dipendente dal tempo usa quel valore per animare il viaggio con rallentamento graduale e movimento inverso.

La stessa configurazione alimenta la progressione fisica del percorso, il contenuto HTML, il numero della tappa, l’indice, il profilo altimetrico e i parametri di ripresa.

## Moduli

| File | Responsabilità |
| --- | --- |
| `src/chapters.json` | Testi, identificativi, progressione, punti del percorso, composizione e camera. |
| `src/world/route.ts` | Curva 3D, campionamento per distanza, posizioni delle tappe e ricerca spaziale del percorso. |
| `src/world/terrain.ts` | Superficie triangolata, forme montuose, isoipse e quota del sentiero. |
| `src/world/trail.ts` | Superficie del sentiero, ponti, tunnel e checkpoint luminosi. |
| `src/world/details.ts` | Alberi e rocce generati con mesh instanziate. |
| `src/world/bike.ts` | Telaio, ruote, raggi, manubrio e componenti della bicicletta. |
| `src/world/rider.ts` | Ossa del ciclista stilizzato e posa procedurale. |
| `src/world/ik.ts` | Soluzione geometrica a due articolazioni per gambe e braccia. |
| `src/world/ride.ts` | Rotazione delle ruote, pedali, inclinazione in curva e sospensione. |
| `src/world/camera.ts` | Riprese, raccordi, posizione del testo e composizione mobile. |
| `src/world/lighting.ts` | Illuminazione, nebbia e transizione luminosa della galleria. |
| `src/world/scene.ts` | Renderer, composizione, dimensionamento, ciclo di disegno e rilascio delle risorse. |
| `src/interface.ts` | Stato narrativo, animazioni del testo, navigazione e telemetria. |
| `src/scroll.ts` | Sincronizzazione dello scroll attraverso ScrollTrigger. |
| `scripts/avvia.sh` | Runner Linux per ambiente, dipendenze, build, server e diagnostica. |

## Parametri delle tappe

Ogni oggetto in `chapters.json` include:

| Campo | Uso |
| --- | --- |
| `id` | ID HTML e ancora della navigazione. |
| `title` | Titolo visualizzato. |
| `label` | Etichetta editoriale associata alla tappa. |
| `description` | Testo del capitolo. |
| `side` | `left`, `right` oppure `center`. |
| `at` | Progresso dello scroll tra zero e uno. |
| `point` | Indice del punto di controllo sul tracciato. |
| `shot` | Azimut in radianti, distanza, elevazione relativa e anticipo dello sguardo. |

I valori di `point` definiscono anche i punti di passaggio usati da ponte e galleria in `src/world/route.ts` e `src/world/trail.ts`. Quando cambi il percorso o il numero dei suoi nodi, aggiorna insieme gli indici delle tappe e delle strutture. Le verifiche automatiche controllano il loro ordine e l’aderenza della bicicletta.

## Rendering e prestazioni

La geometria del terreno e gli elementi ripetuti vengono generati proceduralmente. Gli alberi e le rocce usano `InstancedMesh`. Il renderer limita il pixel ratio, riduce la risoluzione massima sui device meno capaci e si ferma quando la scheda non è visibile o non c’è animazione in corso. Le isoipse condividono una geometria e la pagina non scarica modelli o texture esterni.

Per confrontare una modifica:

1. Esegui `npm run build` e `npm test`.
2. Misura lo scroll in un browser con GPU hardware attiva, su una scena e un viewport costanti.
3. Controlla separatamente il browser software: Chromium con SwiftShader ha prestazioni diverse da una GPU reale.
4. Valuta densità del terreno, linee topografiche, pixel ratio e complessità degli elementi visibili prima di aggiungere asset più dettagliati.

Il renderer in questa implementazione è WebGL 2. La scena si degrada ai contenuti HTML leggibili quando WebGL 2 manca.
