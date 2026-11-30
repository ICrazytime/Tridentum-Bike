# Installazione e sviluppo

## Prerequisiti

- Node.js **22.12 o successivo**. Vite 8 richiede Node.js 20.19 o successivo, oppure 22.12 o successivo. Il runner verifica la serie 22.12+.
- npm, incluso nelle distribuzioni ufficiali di Node.js.
- Un browser con WebGL 2 per la scena interattiva. Chromium, Firefox, Safari e i browser mobili recenti lo supportano in base alle capacità del dispositivo.

Verifica le versioni:

```sh
node --version
npm --version
```

## Installazione iniziale

Apri un terminale nella cartella principale del progetto e installa le versioni esatte riportate nel lockfile:

```sh
npm ci
```

`npm ci` crea `node_modules/` a partire da `package-lock.json`. Se la cartella esiste già, npm la ricrea per garantire che la versione installata corrisponda al lockfile.

## Avvio rapido con il runner

Su Linux, il runner completo controlla Node.js e npm, verifica o reinstalla le dipendenze quando serve, esegue la build di produzione e avvia Vite. Una volta avviato, mostra l’URL attivo e salva lo stato e i log in `$XDG_STATE_HOME/the-descent/`, oppure in `~/.local/state/the-descent/` se `XDG_STATE_HOME` non è definita.

```sh
chmod +x scripts/avvia.sh
./scripts/avvia.sh
```

L’host predefinito è `127.0.0.1` e la porta iniziale è `5173`. Il runner gestisce eventuali conflitti di porta e usa una porta successiva, fino alla fine dell’intervallo configurato.

### Opzioni del runner

```text
--stato                 mostra processo, URL e stato HTTP
--ferma                 arresta il server avviato dal runner
--riavvia               riavvia il server
--log                   segue il log Vite
--senza-browser         non apre un browser
--browser NOME          auto, default, chromium, firefox o eseguibile
--check                 controlla l’ambiente senza avviare il server
--host HOST             imposta l’indirizzo di bind
--port PORT             imposta la porta iniziale
--porta-occupata MOD    auto, chiedi o errore
--range N               porte successive da provare
--timeout SEC           timeout di avvio
--state-dir PATH        imposta la directory di stato
--senza-install         non installa dipendenze mancanti
--reinstalla            forza npm ci
--senza-build           salta la build di produzione
--audit                 segnala risultati di npm audit
--audit-strict          interrompe in caso di vulnerabilità high/critical
--ignore-scripts        disabilita gli script lifecycle di npm
--no-color              disattiva i colori nel terminale
--help                  mostra tutte le opzioni
```

Esempi:

```sh
./scripts/avvia.sh --senza-browser
./scripts/avvia.sh --riavvia --senza-browser
./scripts/avvia.sh --stato
./scripts/avvia.sh --log
./scripts/avvia.sh --ferma
./scripts/avvia.sh --check
./scripts/avvia.sh --port 5180 --porta-occupata errore
./scripts/avvia.sh --host 0.0.0.0 --lan --senza-browser
```

Usa `--lan` solo quando vuoi rendere il server raggiungibile da altri dispositivi nella rete. L’host predefinito resta accessibile soltanto dalla macchina locale.

### Avvio manuale con npm

Per sviluppo quotidiano senza installazione automatica del runner:

```sh
npm run dev
```

Per specificare host e porta:

```sh
npm run dev -- --host 127.0.0.1 --port 5180 --strictPort
```

Vite mostra l’URL del server nel terminale. Per interromperlo, premi `Ctrl+C`.

## Comandi di sviluppo

```sh
npm test       # verifica percorso, quote e cinematica
npm run build  # controlla TypeScript e genera dist/
npm run preview # serve localmente la build già generata
```

Dopo `npm run build`, la build statica si trova in `dist/`. Per servirla su un indirizzo o una porta specifici:

```sh
npm run preview -- --host 127.0.0.1 --port 4173 --strictPort
```

## Manutenzione delle dipendenze

Le versioni dichiarate sono in `package.json`, quelle risolte da npm in `package-lock.json`. Quando modifichi le dipendenze:

```sh
npm install nome-pacchetto
npm run build
npm test
```

Aggiungi al commit sia `package.json` sia `package-lock.json`. Per ricreare l’ambiente dal repository usa sempre `npm ci`.

## Risoluzione dei problemi

### Node.js non è compatibile

Aggiorna Node.js a una versione 22.12 o successiva e controlla che il terminale stia usando il binario giusto con `node --version`.

### Le dipendenze non si installano

Controlla la connessione al registry npm. Esamina il messaggio di `npm ci` e riprova. Con il runner puoi ottenere una reinstallazione completa usando `./scripts/avvia.sh --reinstalla`.

### La porta è occupata

Il runner cerca una porta successiva secondo la sua politica configurata. Per scegliere una porta libera manualmente, imposta `PORT` oppure usa `--port`. Se avvii Vite direttamente, senza `--strictPort`, Vite sceglie automaticamente una porta successiva e la stampa nel terminale.

### La scena 3D non appare

La pagina mostra comunque i capitoli in HTML. Se WebGL 2 non è disponibile o viene disabilitato dal browser, l’esperienza resta consultabile come pagina editoriale. Controlla inoltre le impostazioni di accelerazione grafica e prova un browser aggiornato.

### Dove trovare i log

Con il runner, l’output di Vite è in `$XDG_STATE_HOME/the-descent/vite.log` o `~/.local/state/the-descent/vite.log`. Lo stato è consultabile con `./scripts/avvia.sh --stato`.

## Windows

I launcher Windows sono in `scripts/avvia.cmd` e `scripts/avvia.ps1`, nella cartella `scripts/` del progetto. Servono Windows 10 o 11, PowerShell 5.1 o PowerShell 7, Node.js 22.12+ e npm. Apri il terminale come utente normale.

Dal Prompt dei comandi:

```bat
.\scripts\avvia.cmd
```

Da Windows Terminal o PowerShell:

```powershell
.\scripts\avvia.cmd
```

Per eseguire PowerShell 7 direttamente:

```powershell
pwsh -NoProfile -File .\scripts\avvia.ps1
```

Se `RemoteSigned` blocca uno script scaricato, esaminalo e, solo se attendibile, sblocca quel file:

```powershell
Unblock-File -LiteralPath .\scripts\avvia.ps1
```

Il launcher applica la policy solo al proprio processo e non modifica la configurazione permanente di Windows.

### Opzioni Windows

Il launcher Windows offre le opzioni condivise con quello Linux, con queste differenze: i nomi del browser includono `chrome`, `edge`, `brave`, `vivaldi` e `librewolf`; il flag `--consenti-admin` consente l’esecuzione elevata; la directory di stato predefinita è una cartella specifica del progetto sotto `%LOCALAPPDATA%`.

```bat
.\scripts\avvia.cmd --help
.\scripts\avvia.cmd --senza-browser
.\scripts\avvia.cmd --senza-build --browser chromium
.\scripts\avvia.cmd --port 5173 --porta-occupata chiedi
.\scripts\avvia.cmd --check --audit
.\scripts\avvia.cmd --audit-strict
.\scripts\avvia.cmd --stato
.\scripts\avvia.cmd --log
.\scripts\avvia.cmd --riavvia
.\scripts\avvia.cmd --ferma
```

La modalità `--check` controlla l’ambiente senza installare, compilare o avviare il server. `--audit` richiede l’accesso alla rete npm. `--audit-strict` interrompe l’esecuzione se l’audit trova vulnerabilità high/critical o se il controllo non riesce. `--ignore-scripts` disabilita gli script lifecycle di npm e può impedire la build.

### Porte, browser e stato

Il runner non termina programmi estranei per liberare una porta. In modalità `auto` seleziona una porta successiva nell’intervallo configurato. Il browser viene aperto dopo il controllo HTTP e la verifica del listener. Lo stato del progetto risiede in `%LOCALAPPDATA%\TheDescent-<hash-del-percorso>`, oppure nella directory scelta con `--state-dir`. `--log` segue stdout e stderr di Vite.

L’arresto su Windows usa `taskkill /T /F` sull’albero di processi del server identificato dal runner. È forzato, e non un arresto POSIX graduale. I launcher Windows sono stati revisionati staticamente, senza una macchina Windows disponibile per una verifica d’esecuzione.
