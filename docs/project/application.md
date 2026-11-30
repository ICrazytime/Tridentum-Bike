# Guida all’applicazione

## Il viaggio

**The Descent** è un racconto visivo in otto tappe. Una scena Three.js a schermo intero mostra una montagna procedurale, un sentiero, un ciclista e la telecamera. Il contenuto editoriale resta in HTML e segue la progressione dello scroll.

1. **The Beginning** — la vetta e l’apertura del percorso.
2. **The First Descent** — la prima discesa.
3. **The Forest** — il sentiero sotto gli alberi geometrici.
4. **The Crossing** — il ponte sospeso sulla gola.
5. **Into the Dark** — il passaggio nella galleria.
6. **The Edge** — il punto panoramico sul bordo della valle.
7. **The Final Descent** — la vista d’insieme dell’ultima discesa.
8. **The Destination** — l’arrivo e il riepilogo visivo del percorso.

## Controlli

- Scorri verso il basso per scendere dalla vetta. Scorri verso l’alto per ripercorrere il tragitto.
- Fermati in qualsiasi punto per fermare gradualmente il movimento.
- Usa l’indice numerato sul bordo dello schermo per raggiungere direttamente una tappa.
- Seleziona **Begin descent** per iniziare o **Ride again** per tornare all’inizio.
- Segui l’indicatore di progresso, il profilo altimetrico e l’altitudine simulata nella barra inferiore.
- Da tastiera, usa `Tab` per raggiungere i link e `Invio` per attivarli. Quando raggiungi una tappa tramite tastiera, il titolo riceve il focus.

## Mobile

Su schermi stretti l’indice delle tappe diventa una barra in basso con otto collegamenti numerati. Il testo compare sopra il bordo inferiore della scena. Per raggiungere una tappa usa i numeri dell’indice oppure scorri la pagina.

La scena riduce la risoluzione massima sui dispositivi compatti. La qualità effettiva dipende anche dal browser e dalla GPU.

## Movimento ridotto

Con l’impostazione di sistema **Riduci movimento** attiva, l’esperienza rinuncia alla telecamera 3D in movimento. I capitoli diventano contenuto HTML scorrevole, leggibile e navigabile con le stesse ancore. Puoi impostare questa preferenza dal sistema operativo o dagli strumenti di accessibilità del browser.

## Senza WebGL o JavaScript

I titoli e le descrizioni dei capitoli sono presenti nell’HTML, perciò restano disponibili anche senza WebGL. Senza JavaScript la pagina mostra i contenuti in ordine come sezioni editoriali. L’indice del viaggio è costituito da link HTML alle sezioni.

## Modificare i testi e la progressione

I testi, gli ID, la posizione editoriale e la progressione delle tappe sono centralizzati in [`src/chapters.json`](../../src/chapters.json). La struttura deve contenere otto capitoli e rimanere ordinata dal valore `at: 0` fino a `at: 1`.

Per scambiare il lato editoriale usa `left` o `right`. La tappa finale può usare `center`. `point` associa il capitolo a un punto di controllo nel percorso. `shot` determina la distanza e la direzione di ripresa della camera. Dopo aver modificato la progressione verifica il viaggio con:

```sh
npm test
npm run build
```
