# Guide del progetto

Questa sezione raccoglie le istruzioni per installare e usare **The Descent**, avviare lo sviluppo, verificare una build e orientarsi nell’architettura dell’esperienza.

## Guide

- [Installazione e sviluppo](development.md) — prerequisiti, installazione pulita, avvio con npm o runner Linux/Windows, configurazione host e porta, controlli e arresto.
- [Guida all’applicazione](application.md) — controlli del viaggio, navigazione fra le tappe, interazione da tastiera, modalità movimento ridotto e versione senza WebGL.
- [Architettura e configurazione](architecture.md) — mappa dei moduli, percorso e terreno, personaggio, capitoli, telecamera, rendering e prestazioni.

## In breve

Per iniziare servono Node.js compatibile con Vite 8 e npm. Dalla radice del progetto:

```sh
npm ci
npm run dev
```

Il runner `./scripts/avvia.sh` controlla l’ambiente, installa e verifica le dipendenze, esegue la build e avvia il sito. Per i dettagli, le opzioni e la gestione della porta, consulta la [guida di sviluppo](development.md).
