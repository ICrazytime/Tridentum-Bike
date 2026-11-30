# The Descent

Un viaggio interattivo in otto tappe lungo un sentiero di montagna. Lo scroll controlla ciclista e telecamera in un’unica scena Three.js. I contenuti editoriali restano navigabili anche con tastiera, movimento ridotto o senza WebGL.

## Avvio rapido

Richiede Node.js 22.12 o successivo e npm.

```sh
npm ci
npm run dev
```

Per l’installazione assistita su Linux, usa `./scripts/avvia.sh`. Il runner verifica le dipendenze, compila il progetto e avvia il server locale. Per arrestarlo esegui `./scripts/avvia.sh --ferma`.

## Documentazione

La [documentazione del progetto](docs/project/README.md) raccoglie le guide dettagliate:

- [Installazione e setup di sviluppo su Linux e Windows](docs/project/development.md)
- [Guida all’applicazione](docs/project/application.md)
- [Architettura e configurazione](docs/project/architecture.md)

I test automatici si eseguono con `npm test`. Per controllare TypeScript e creare la build statica:

```sh
npm run build
npm run preview
```

## Personalizzare il viaggio

[Configurazione dei capitoli](src/chapters.json) raccoglie testi, progressione e riprese. La cartella `src/world/` contiene il percorso, il terreno e la scena, oltre alla bicicletta e all’animazione procedurale del ciclista.

Per le fonti di ricerca e la direzione artistica consulta [la specifica](docs/superpowers/specs/2026-11-30-mountain-descent-design.md).
