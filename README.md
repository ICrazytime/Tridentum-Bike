# The Descent

Un viaggio interattivo in otto tappe lungo un sentiero di montagna. Lo scroll muove ciclista, telecamera e atmosfera nella stessa scena WebGL. I capitoli si possono raggiungere anche tramite l’indice fisso.

## Avvio

Richiede Node.js 22.13 o successivo.

```sh
npm ci
npm run dev
```

`npm test` verifica il percorso, l’estensione della traccia sotto le ruote ai capi, la cinematica inversa e le quote del terreno. `npm run build` compila TypeScript e genera il sito statico in `dist/`. `npm run preview` serve la build.

## Modifica del viaggio

- [Capitoli](src/chapters.json) contiene titoli, descrizioni, allineamenti, posizioni di scroll e punti del percorso. I valori di `shot` esprimono azimut in radianti, distanza, fattore di elevazione e anticipo sull’asse di marcia.
- [Percorso](src/world/route.ts), [terreno](src/world/terrain.ts) e [sentiero](src/world/trail.ts) generano rilievo, traccia, ponte, galleria e checkpoint. [Camera](src/world/camera.ts) controlla i raccordi e le tre inquadrature panoramiche.
- [Bicicletta](src/world/bike.ts), [ciclista](src/world/rider.ts), [cinematica inversa](src/world/ik.ts) e [animazione](src/world/ride.ts) condividono i punti di contatto meccanici.
- [Interfaccia](src/interface.ts) e [scroll](src/scroll.ts) sincronizzano contenuti e telemetria. Con movimento ridotto i capitoli scorrono in forma testuale sopra un’inquadratura ferma. I contenuti sono inclusi nell’HTML anche senza JavaScript o WebGL.

[Direzione artistica e fonti](docs/superpowers/specs/2026-11-30-mountain-descent-design.md) · [Piano](docs/superpowers/plans/2026-11-30-mountain-descent.md)
