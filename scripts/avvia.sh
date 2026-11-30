#!/usr/bin/env bash
# THE DESCENT / Development runner — Linux
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/the-descent"
PORT="${PORT:-5173}"
HOST="${HOST:-127.0.0.1}"
MODE=start
INSTALL=1
BUILD=1
COLOR=always
[[ -n "${NO_COLOR:-}" ]] && COLOR=never
PORT_POLICY=auto
PORT_RANGE=30
AUDIT=off
IGNORE_SCRIPTS=0
ALLOW_REMOTE=0
ALLOW_ROOT=0
CHECK_ONLY=0
TIMEOUT=25
STOP_TIMEOUT=8
REINSTALL=0
VERBOSE=0
PALETTE=modern
OPEN_BROWSER=1
BROWSER_CHOICE=auto
START_TIME_MS=$(date +%s%3N)
PID_FILE="$STATE_DIR/vite.pid"
META_FILE="$STATE_DIR/vite.meta"
VITE_LOG="$STATE_DIR/vite.log"

usage() {
  cat <<'HELP'
THE DESCENT / Development runner

  ./scripts/avvia.sh [opzioni]

  --stato                 Mostra stato, PID, URL e health HTTP
  --ferma                 Arresta solo il server gestito dal runner
  --riavvia               Arresta e avvia nuovamente il server
  --log                   Segui il log Vite (Ctrl+C per uscire)
  --senza-browser         Non aprire il browser automaticamente
  --apri-browser          Abilita apertura automatica (default)
  --browser NOME          auto | default | chromium | firefox | altro eseguibile
  --check                 Verifiche senza installare, compilare o avviare
  --state-dir PATH        Directory di stato alternativa per un altro progetto
  --host HOST             Imposta indirizzo di bind (default 127.0.0.1)
  --port PORT             Imposta la porta iniziale (default 5173)
  --porta-occupata MOD    auto | chiedi | errore (default auto)
  --range N               Numero massimo di porte successive da provare (30)
  --timeout SEC           Timeout di avvio (25)
  --stop-timeout SEC      Timeout di arresto (8)
  --lan                   Consenti bind non loopback, anche sulla LAN
  --senza-install         Non installare o reinstallare dipendenze
  --reinstalla            Forza npm ci
  --senza-build           Salta la build
  --audit                 npm audit (rete; segnala problemi senza bloccare)
  --audit-strict          npm audit (blocca per vulnerabilità high/critical o errori)
  --ignore-scripts        Disabilita lifecycle script di npm ci (può rompere build)
  --consenti-root         Consenti esecuzione come root (sconsigliato)
  --verbose               Mostra le ultime righe dei log delle operazioni
  --color                 Forza colori ANSI, anche con TERM=dumb / NO_COLOR
  --no-color              Disabilita colori ANSI
  --color-auto            Colori solo su terminale interattivo compatibile
  --palette NOME          modern | mono
  -h, --help              Mostra questa guida

  HOST e PORT sono configurabili anche tramite ambiente.
  Esempi:
    ./scripts/avvia.sh --port 5173 --porta-occupata chiedi
    ./scripts/avvia.sh --audit-strict --senza-build
    ./scripts/avvia.sh --browser firefox
    ./scripts/avvia.sh --senza-browser
    ./scripts/avvia.sh --host 0.0.0.0 --lan
HELP
}

while (( $# )); do
  case "$1" in
    --senza-install) INSTALL=0 ;;
    --senza-build) BUILD=0 ;;
    --senza-browser|--no-browser|--no-open) OPEN_BROWSER=0 ;;
    --apri-browser|--open-browser|--open) OPEN_BROWSER=1 ;;
    --reinstalla) REINSTALL=1 ;;
    --stato) MODE=status ;;
    --ferma) MODE=stop ;;
    --riavvia) MODE=restart ;;
    --log) MODE=logs ;;
    --check) MODE=check ;;
    --audit) AUDIT=warn ;;
    --audit-strict) AUDIT=strict ;;
    --ignore-scripts) IGNORE_SCRIPTS=1 ;;
    --lan) ALLOW_REMOTE=1 ;;
    --consenti-root) ALLOW_ROOT=1 ;;
    --verbose) VERBOSE=1 ;;
    --color) COLOR=always ;;
    --no-color) COLOR=never ;;
    --color-auto) COLOR=auto ;;
    --state-dir|--host|--port|--porta-occupata|--range|--timeout|--stop-timeout|--palette|--browser)
      (( $# >= 2 )) || { printf 'Valore mancante: %s\n' "$1" >&2; exit 2; }
      case "$1" in
        --state-dir) STATE_DIR="$2" ;;
        --host) HOST="$2" ;; --port) PORT="$2" ;; --porta-occupata) PORT_POLICY="$2" ;;
        --range) PORT_RANGE="$2" ;; --timeout) TIMEOUT="$2" ;; --stop-timeout) STOP_TIMEOUT="$2" ;;
        --palette) PALETTE="$2" ;;
        --browser) BROWSER_CHOICE="$2"; OPEN_BROWSER=1 ;;
      esac; shift ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'Opzione sconosciuta: %s (usa --help)\n' "$1" >&2; exit 2 ;;
  esac
  shift
done
[[ "$STATE_DIR" == /* && "$STATE_DIR" != / ]] || { printf 'La directory di stato deve essere un percorso assoluto diverso da /.\n' >&2; exit 2; }
PID_FILE="$STATE_DIR/vite.pid"
META_FILE="$STATE_DIR/vite.meta"
VITE_LOG="$STATE_DIR/vite.log"
case "$PORT_POLICY" in auto|chiedi|errore) ;; *) printf 'Politica porta non valida.\n' >&2; exit 2;; esac
[[ -n "$BROWSER_CHOICE" && "$BROWSER_CHOICE" != -* ]] || { printf 'Nome browser non valido.\n' >&2; exit 2; }
case "$PALETTE" in modern|mono) ;; *) printf 'Palette non valida.\n' >&2; exit 2;; esac
for key in PORT_RANGE TIMEOUT STOP_TIMEOUT; do
  value="${!key}"
  [[ "$value" =~ ^[0-9]{1,3}$ ]] && (( 10#$value >= 1 && 10#$value <= 300 )) || { printf '%s: valore richiesto tra 1 e 300.\n' "$key" >&2; exit 2; }
  printf -v "$key" '%d' "$((10#$value))"
done

# Colori ANSI espliciti: non dipendono da TERM per il default.
RESET='' BOLD='' DIM='' MUTED='' WHITE='' BLUE='' GREEN='' AMBER='' RED='' PURPLE='' BORDER=''
if [[ "$COLOR" == always || ( "$COLOR" == auto && -t 1 && "${TERM:-dumb}" != dumb && -z "${NO_COLOR:-}" ) ]]; then
  RESET=$'\033[0m'; BOLD=$'\033[1m'; DIM=$'\033[2m'
  MUTED=$'\033[38;5;250m'; WHITE=$'\033[38;5;255m'; BLUE=$'\033[38;5;81m'
  GREEN=$'\033[38;5;120m'; AMBER=$'\033[38;5;221m'; RED=$'\033[38;5;203m'
  PURPLE=$'\033[38;5;141m'; BORDER=$'\033[38;5;67m'
  if [[ "$PALETTE" == mono ]]; then BLUE="$WHITE"; PURPLE="$WHITE"; BORDER="$MUTED"; fi
fi

# I bordi sono calcolati dalla stessa larghezza, mai da spazi hardcoded.
COLS="${COLUMNS:-}"
if [[ -t 1 ]] && command -v tput >/dev/null 2>&1; then
  COLS="$(tput cols 2>/dev/null || printf '%s' "${COLS:-80}")"
fi
[[ "$COLS" =~ ^[0-9]{1,4}$ ]] || COLS=80
COLS=$((10#$COLS))
WIDTH=$((COLS - 4))
(( WIDTH > 76 )) && WIDTH=76
(( WIDTH < 24 )) && WIDTH=24
INNER=$((WIDTH - 4))
TL='╭' TR='╮' BL='╰' BR='╯' H='─' V='│' GOOD='✓' BAD='×' DOT='·' ARROW='›'
if [[ "${LC_ALL:-${LC_CTYPE:-${LANG:-C}}}" != *[Uu][Tt][Ff]*8* ]]; then
  TL='+' TR='+' BL='+' BR='+' H='-' V='|' GOOD='+' BAD='x' DOT='.' ARROW='>'
fi

repeat() { local s; printf -v s '%*s' "$2" ''; printf '%s' "${s// /$1}"; }
rule() { printf '  %s%s%s%s%s\n' "$BORDER" "$1" "$(repeat "$H" "$((WIDTH - 2))")" "$2" "$RESET"; }
# Il contenuto dei box e' volutamente ASCII; i percorsi lunghi sono stampati fuori.
box_line() {
  local value="$1" style="${2:-}" chunk
  while (( ${#value} > INNER )); do
    chunk="${value:0:INNER}"
    printf '  %s%s%s %s%-*s%s %s%s%s\n' "$BORDER" "$V" "$RESET" "$style" "$INNER" "$chunk" "$RESET" "$BORDER" "$V" "$RESET"
    value="${value:INNER}"
  done
  printf '  %s%s%s %s%-*s%s %s%s%s\n' "$BORDER" "$V" "$RESET" "$style" "$INNER" "$value" "$RESET" "$BORDER" "$V" "$RESET"
}

banner() {
  printf '\n'
  if (( COLS >= 28 )); then
    rule "$TL" "$TR"
    box_line ''
    box_line 'T H E   D E S C E N T' "$BOLD$WHITE"
    box_line 'MOUNTAIN JOURNEY  /  DEVELOPMENT TOOLKIT' "$BLUE"
    box_line ''
    rule "$BL" "$BR"
  else
    printf '%sTHE DESCENT%s\n' "$BOLD" "$RESET"
  fi
  printf '  %s%s  %s%s\n\n' "$MUTED" "$(date '+%d.%m.%Y  %H:%M:%S')" "${MODE^^}" "$RESET"
}

section() {
  printf '\n  %s%s%s  %s%s%s\n' "$PURPLE$BOLD" "$1" "$RESET" "$WHITE$BOLD" "$2" "$RESET"
  printf '  %s%s%s\n' "$MUTED" "$(repeat "$H" "$((WIDTH - 2))")" "$RESET"
}
safe_text() { printf '%s' "$1" | tr -d '\000-\037\177'; }
row() {
  local clean; clean="$(safe_text "$2")"; set -- "$1" "$clean" "${3:-$WHITE}"
  if (( COLS < 48 )); then
    printf '  %s%s%s\n    %s%s%s\n' "$MUTED" "$1" "$RESET" "${3:-$WHITE}" "$2" "$RESET"
  else
    printf '  %s%-16s%s  %s%s%s\n' "$MUTED" "$1" "$RESET" "${3:-$WHITE}" "$2" "$RESET"
  fi
}
message() { printf '  %s%s  %s%s\n' "$2" "$1" "$(safe_text "$3")" "$RESET"; }
info() { message "$ARROW" "$BLUE" "$*"; }
ok() { message "$GOOD" "$GREEN" "$*"; }
warn() { message '!' "$AMBER" "$*" >&2; }
fail() { message "$BAD" "$RED" "$*" >&2; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || fail "Comando richiesto non trovato: $1"; }

# /proc consente di distinguere PID riutilizzati e processi zombie.
proc_fields() {
  local line
  [[ "$1" =~ ^[1-9][0-9]*$ ]] || return 1
  IFS= read -r line 2>/dev/null < "/proc/$1/stat" || return 1
  printf '%s\n' "${line##*) }"
}
proc_token() {
  local fields
  fields="$(proc_fields "$1" 2>/dev/null)" || return 1
  local -a f
  read -ra f <<< "$fields"
  [[ "${f[0]:-Z}" != Z && -n "${f[19]:-}" ]] || return 1
  printf '%s\n' "${f[19]}"
}

# Il vecchio runner aveva solo un PID. Lo riconosciamo soltanto se coincide
# con un processo npm/Vite della stessa directory e con il suo gruppo.
legacy_owned() {
  local pid="$1" cmd cwd fields
  local -a f
  fields="$(proc_fields "$pid" 2>/dev/null)" || return 1
  read -ra f <<< "$fields"
  [[ "${f[2]:-}" == "$pid" ]] || return 1
  cwd="$(readlink -f "/proc/$pid/cwd" 2>/dev/null)" || return 1
  [[ "$cwd" == "$ROOT" ]] || return 1
  cmd="$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null)" || return 1
  [[ "$cmd" == *'npm run dev'* || "$cmd" == *'/vite '* ]]
}

LIVE_PID='' LIVE_HOST='' LIVE_PORT='' LIVE_TOKEN='' LIVE_LEGACY=0
load_server() {
  LIVE_PID='' LIVE_HOST='' LIVE_PORT='' LIVE_TOKEN='' LIVE_LEGACY=0
  [[ -f "$PID_FILE" ]] || return 1
  local pid token
  pid="$(<"$PID_FILE")"
  token="$(proc_token "$pid")" || return 1
  if [[ -f "$META_FILE" ]]; then
    local -a meta
    mapfile -t meta < "$META_FILE"
    [[ "${meta[0]:-}" == "$pid" && "${meta[1]:-}" == "$token" && "${meta[4]:-}" == "$ROOT" ]] || return 1
    LIVE_HOST="${meta[2]:-}"; LIVE_PORT="${meta[3]:-}"
    [[ -n "$LIVE_HOST" && "$LIVE_PORT" =~ ^[0-9]+$ ]] || return 1
  else
    legacy_owned "$pid" || return 1
    LIVE_LEGACY=1
  fi
  local group owner cwd
  group="$(ps -p "$pid" -o pgid= 2>/dev/null | tr -d ' ' || true)"
  owner="$(stat -c %u -- "/proc/$pid" 2>/dev/null || true)"
  cwd="$(readlink -f "/proc/$pid/cwd" 2>/dev/null || true)"
  [[ "$group" == "$pid" && "$owner" == "$EUID" && "$cwd" == "$ROOT" ]] || return 1
  LIVE_PID="$pid"; LIVE_TOKEN="$token"
}

url_for() {
  local host="$1" port="$2"
  case "$host" in 0.0.0.0) host=127.0.0.1 ;; ::|\[::\]) host='::1' ;; esac
  if [[ "$host" == *:* && "$host" != \[*\] ]]; then host="[$host]"; fi
  printf 'http://%s:%s/' "$host" "$port"
}
http_probe() {
  curl --noproxy '*' -sS -o /dev/null -w '%{http_code} %{time_total}' \
    --connect-timeout 1 --max-time 2 "$1" 2>/dev/null
}

# Non aprire un endpoint che non appartiene al gruppo del server gestito.
listener_owned() {
  local port="$1" pid="$2" listeners socket_pid pgid
  command -v ss >/dev/null 2>&1 || return 1
  listeners="$(ss -H -ltnp "sport = :$port" 2>/dev/null || true)"
  while IFS= read -r socket_pid; do
    [[ -n "$socket_pid" ]] || continue
    pgid="$(ps -p "$socket_pid" -o pgid= 2>/dev/null | tr -d ' ' || true)"
    [[ "$pgid" != "$pid" ]] || return 0
  done < <(grep -oE 'pid=[0-9]+' <<< "$listeners" | cut -d= -f2 | sort -u)
  return 1
}

# Risoluzione di soli eseguibili: niente eval, shell -c o argomenti impliciti.
BROWSER_CMD=()
resolve_browser() {
  local candidate executable app
  BROWSER_CMD=()
  case "$BROWSER_CHOICE" in
    auto)
      for candidate in chromium chromium-browser google-chrome-stable google-chrome brave-browser brave firefox librewolf vivaldi-stable vivaldi microsoft-edge-stable microsoft-edge; do
        if executable="$(type -P -- "$candidate")"; then BROWSER_CMD=("$executable"); return 0; fi
      done
      if executable="$(type -P -- flatpak)"; then
        for app in org.chromium.Chromium com.google.Chrome com.brave.Browser org.mozilla.firefox io.gitlab.librewolf-community com.vivaldi.Vivaldi; do
          if "$executable" info "$app" >/dev/null 2>&1; then BROWSER_CMD=("$executable" run "$app"); return 0; fi
        done
      fi
      ;;
    default) ;;
    *)
      if [[ "$BROWSER_CHOICE" == /* ]]; then
        [[ -f "$BROWSER_CHOICE" && -x "$BROWSER_CHOICE" ]] || return 1
        BROWSER_CMD=("$BROWSER_CHOICE"); return 0
      fi
      if executable="$(type -P -- "$BROWSER_CHOICE")"; then BROWSER_CMD=("$executable"); return 0; fi
      if executable="$(type -P -- flatpak)"; then
        case "$BROWSER_CHOICE" in
          chromium|chromium-browser) app=org.chromium.Chromium ;;
          google-chrome|google-chrome-stable) app=com.google.Chrome ;;
          firefox) app=org.mozilla.firefox ;;
          brave|brave-browser) app=com.brave.Browser ;;
          librewolf) app=io.gitlab.librewolf-community ;;
          vivaldi|vivaldi-stable) app=com.vivaldi.Vivaldi ;;
          *) return 1 ;;
        esac
        if "$executable" info "$app" >/dev/null 2>&1; then BROWSER_CMD=("$executable" run "$app"); return 0; fi
      fi
      return 1 ;;
  esac
  if executable="$(type -P -- xdg-open)"; then BROWSER_CMD=("$executable"); return 0; fi
  if executable="$(type -P -- gio)"; then BROWSER_CMD=("$executable" open); return 0; fi
  return 1
}

open_browser() {
  local url result code elapsed browser_pid label log="$STATE_DIR/browser.log"
  section '::' 'Browser / Preview'
  if (( ! OPEN_BROWSER )); then row 'Apertura' 'Disabilitata (--senza-browser)' "$MUTED"; return 0; fi
  if (( EUID == 0 )); then warn 'Browser non avviato come root; il server resta attivo.'; return 0; fi
  if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then warn 'Sessione grafica non rilevata (X11/Wayland). Apertura saltata.'; return 0; fi
  if (( LIVE_LEGACY )); then warn 'Endpoint del vecchio runner non registrato. Usa --riavvia.'; return 0; fi
  # Validazione anche per i metadati di un server gia' avviato.
  if [[ ! "$LIVE_HOST" =~ ^[a-zA-Z0-9.:%_-]+$ || ! "$LIVE_PORT" =~ ^[0-9]{1,5}$ ]] || (( 10#$LIVE_PORT < 1024 || 10#$LIVE_PORT > 65535 )); then
    warn 'Endpoint non valido: apertura annullata.'; return 0
  fi
  url="$(url_for "$LIVE_HOST" "$LIVE_PORT")"
  row 'URL' "$url" "$BLUE"
  result="$(http_probe "$url" || true)"
  read -r code elapsed <<< "$result"
  if [[ ! "$code" =~ ^2[0-9][0-9]$ ]] || ! listener_owned "$LIVE_PORT" "$LIVE_PID"; then
    warn 'Endpoint non pronto o listener non verificato. Apertura annullata.'; return 0
  fi
  if ! resolve_browser; then warn "Browser non trovato: $BROWSER_CHOICE. Apri manualmente l'URL."; return 0; fi
  label="${BROWSER_CMD[0]##*/}"
  if (( ${#BROWSER_CMD[@]} > 1 )); then label+=" ${BROWSER_CMD[*]:1}"; fi
  row 'Browser' "$label"
  row 'Log browser' "$log"
  # Sessione separata, niente lock ereditato, nessun flag che disattivi il sandbox.
  nohup setsid -- "${BROWSER_CMD[@]}" "$url" 9>&- </dev/null >"$log" 2>&1 &
  browser_pid=$!
  sleep .35
  if kill -0 "$browser_pid" 2>/dev/null; then
    ok 'Richiesta di apertura inviata al browser.'
  elif wait "$browser_pid"; then
    ok 'Comando di apertura completato.'
  else
    warn "Apertura fallita. Consulta $log. Il server resta attivo."
  fi
  return 0
}

server_summary() {
  local pid="$LIVE_PID" url result code elapsed uptime mem
  section '::' 'Server / Runtime'
  row 'Stato' 'PROCESSO ATTIVO' "$GREEN$BOLD"
  row 'PID' "$pid"
  uptime="$(ps -p "$pid" -o etime= 2>/dev/null | tr -d ' ' || true)"
  mem="$(ps -p "$pid" -o rss= 2>/dev/null | awk '{printf "%.1f MiB", $1/1024}' || true)"
  row 'Uptime' "${uptime:-n/d}"
  row 'RSS processo npm' "${mem:-n/d}"
  local group_stats
  group_stats="$(ps -eo pgid=,rss=,stat= | awk -v p="$pid" '$1==p && $3 !~ /^Z/ {n++; r+=$2} END {printf "%d processi / %.1f MiB RSS",n,r/1024}')"
  row 'Gruppo processi' "$group_stats"
  if (( LIVE_LEGACY )); then
    row 'Endpoint' 'Non registrato dal vecchio runner' "$AMBER"
  else
    url="$(url_for "$LIVE_HOST" "$LIVE_PORT")"
    row 'URL locale' "$url" "$BLUE$BOLD"
    local bind="${url#http://}"
    row 'Bind' "${bind%/}"
    if command -v curl >/dev/null 2>&1; then
      result="$(http_probe "$url" || true)"
      read -r code elapsed <<< "$result"
      if [[ "$code" =~ ^2[0-9][0-9]$ ]]; then
        row 'Health HTTP' "${code} OK" "$GREEN"
        row 'Risposta HTTP' "$(awk -v t="$elapsed" 'BEGIN {printf "%.1f ms", t*1000}')"
      else
        row 'Health HTTP' "${code:-n/d} / non pronto" "$AMBER"
      fi
    fi
  fi
  row 'Log Vite' "$VITE_LOG"
  row 'Stato runner' "$STATE_DIR"
  printf '\n  %sComandi%s\n' "$BOLD" "$RESET"
  row 'Log live' './scripts/avvia.sh --log'
  row 'Riavvia' './scripts/avvia.sh --riavvia'
  row 'Arresta' './scripts/avvia.sh --ferma'
  printf '\n'
}

stop_server() {
  if ! load_server; then
    warn 'Nessun processo del runner verificabile. Nessun segnale inviato.'
    return 0
  fi
  local pid="$LIVE_PID" token="$LIVE_TOKEN" deadline=$((SECONDS + STOP_TIMEOUT)) current
  info "Arresto del gruppo Vite (PID $pid)..."
  kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
  while :; do
    current="$(proc_token "$pid" || true)"
    if [[ "$current" != "$token" ]] && ! ps -eo pgid=,stat= | awk -v p="$pid" '$1 == p && $2 !~ /^Z/ {found=1} END {exit !found}'; then
      break
    fi
    (( SECONDS < deadline )) || fail "Il processo $pid non si e' arrestato. Metadati conservati."
    sleep .2
  done
  rm -f -- "$PID_FILE" "$META_FILE"
  ok 'Server arrestato.'
}

duration() {
  local ms=$(( $(date +%s%3N) - $1 ))
  (( ms < 0 )) && ms=0
  printf '%d.%03d s' "$((ms / 1000))" "$((ms % 1000))"
}

run_logged() {
  local label="$1" file="$2" begin
  begin=$(date +%s%3N)
  shift 2
  info "$label..."
  if "$@" >"$file" 2>&1; then
    ok "$label OK ($(duration "$begin"))"
    if (( VERBOSE )); then tail -n 12 -- "$file"; fi
  else
    printf '\n  %sUltime righe del log%s\n' "$RED$BOLD" "$RESET" >&2
    tail -n 35 -- "$file" >&2 || true
    fail "Operazione fallita. Log: $file"
  fi
}

check_port() {
  node --input-type=module - "$HOST" "$1" <<'NODE'
import net from 'node:net';
const [host, port] = process.argv.slice(2);
const server = net.createServer();
server.once('error', e => { console.log(e.code || 'UNKNOWN'); process.exitCode = 1; });
server.listen(Number(port), host, () => server.close());
NODE
}

port_owner() {
  if command -v ss >/dev/null 2>&1; then
    local details
    details="$(ss -H -ltnp "sport = :$1" 2>/dev/null || true)"
    if [[ -n "$details" ]]; then
      while IFS= read -r line; do printf '    %s%s%s\n' "$MUTED" "$line" "$RESET"; done <<< "$details"
    else
      warn 'Nessun listener identificabile con ss (permessi o race).'
    fi
  else
    warn 'ss non disponibile; installa iproute2 per identificare il listener.'
  fi
}

select_port() {
  local requested="$PORT" reason candidate answer limit
  if reason="$(check_port "$PORT")"; then ok "Porta $PORT disponibile."; return 0; fi
  warn "Bind $HOST:$PORT non disponibile ($reason)."
  [[ "$reason" == EADDRINUSE ]] || fail 'Errore di bind diverso da porta occupata; verifica host e permessi.'
  port_owner "$PORT"
  [[ "$PORT_POLICY" != errore ]] || fail 'Porta occupata. Usa --port o --porta-occupata auto.'
  if [[ "$PORT_POLICY" == chiedi ]]; then
    [[ -t 0 ]] || fail 'Modalità chiedi richiede input interattivo. Usa auto o errore.'
    printf '\n  %s[1]%s Cerca porta libera   %s[2]%s Scegli porta   %s[3]%s Annulla\n  > ' "$BLUE" "$RESET" "$BLUE" "$RESET" "$BLUE" "$RESET"
    read -r answer || fail 'Input interrotto.'
    case "$answer" in
      1) ;;
      2) printf '  Porta (1024-65535): '; read -r candidate || fail 'Input interrotto.'
         [[ "$candidate" =~ ^[0-9]{1,5}$ ]] || fail 'Porta non valida.'
         candidate=$((10#$candidate)); (( candidate >= 1024 && candidate <= 65535 )) || fail 'Porta non valida.'
         reason="$(check_port "$candidate")" || fail "Porta $candidate non disponibile ($reason)."
         PORT="$candidate"; ok "Porta alternativa: $PORT"; return 0 ;;
      *) fail 'Avvio annullato.' ;;
    esac
  fi
  limit=$((requested + PORT_RANGE)); (( limit <= 65535 )) || limit=65535
  for ((candidate=requested+1; candidate<=limit; candidate++)); do
    if reason="$(check_port "$candidate")"; then
      PORT="$candidate"; ok "Porta alternativa: $requested -> $PORT (nessun processo arrestato)."; return 0
    fi
    [[ "$reason" == EADDRINUSE ]] || fail "Errore di bind sulla porta $candidate ($reason)."
  done
  fail "Nessuna porta disponibile dopo $requested (range $PORT_RANGE)."
}

# Verifica file di stato prima di leggere, troncare o scrivere.
secure_state() {
  [[ ! -L "$STATE_DIR" ]] || fail 'Directory di stato simbolica: operazione rifiutata.'
  mkdir -p -- "$STATE_DIR"
  [[ -d "$STATE_DIR" && -O "$STATE_DIR" ]] || fail 'Directory di stato non posseduta dall’utente corrente.'
  [[ "$(stat -c %a -- "$STATE_DIR")" == 700 ]] || fail "Directory di stato non privata: $STATE_DIR (richiesto 0700; scegli una directory dedicata)."
  local file
  for file in "$PID_FILE" "$META_FILE" "$VITE_LOG" "$STATE_DIR"/{runner.lock,deps.log,build.log,install.log,audit.log,browser.log}; do
    [[ ! -L "$file" ]] || fail "File di stato simbolico: $file"
    if [[ -e "$file" ]]; then
      [[ -f "$file" && -O "$file" && "$(stat -c %h -- "$file")" == 1 ]] || fail "File di stato non sicuro: $file"
      chmod 600 -- "$file"
    fi
  done
}

security_checks() {
  section '02' 'Security / Preflight'
  if (( EUID == 0 && ! ALLOW_ROOT )); then fail 'Non avviare npm/Vite come root (usa --consenti-root solo se necessario).'; fi
  (( EUID != 0 )) && ok 'Processo senza privilegi root.' || warn 'Esecuzione root autorizzata esplicitamente.'
  if [[ "$HOST" == 127.0.0.1 || "$HOST" == ::1 ]]; then
    ok 'Bind limitato al loopback.'
  else
    (( ALLOW_REMOTE )) || fail 'Bind non esplicitamente loopback: usa --lan per autorizzarlo.'
    warn 'Server dev esposto al network: non utilizzare come server di produzione.'
  fi
  (( PORT >= 1024 )) || fail 'Porta privilegiata (<1024) non consentita.'
  ok 'Stato privato: directory 0700, file 0600.'
  local mode file
  for file in "$ROOT" "$ROOT/package.json" "$ROOT/package-lock.json"; do
    mode="$(stat -Lc %a -- "$file")"
    if (( 8#$mode & 0022 )); then warn "Scrivibile da gruppo/altri: $file ($mode)"; fi
  done
  node --input-type=module <<'NODE' || fail 'Manifest o lockfile non valido; script dev/build richiesti.'
import fs from 'node:fs';
const p=JSON.parse(fs.readFileSync('package.json','utf8'));
const l=JSON.parse(fs.readFileSync('package-lock.json','utf8'));
if (!p.scripts?.dev || !Number.isInteger(l.lockfileVersion)) process.exit(1);
NODE
  ok 'Manifest e lockfile JSON leggibili; script dev presente.'
  if (( BUILD )); then node -e 'if(!require("./package.json").scripts?.build)process.exit(1)' || fail 'Script build mancante.'; fi
  if (( IGNORE_SCRIPTS )); then row 'Lifecycle npm ci' 'Disabilitati' "$GREEN"; else row 'Lifecycle npm ci' 'Abilitati (codice di terze parti)' "$AMBER"; fi
  local f
  for f in .env .env.local .env.development .env.development.local; do
    if [[ -f "$f" ]]; then
      mode="$(stat -Lc %a -- "$f")"
      if (( 8#$mode & 0044 )); then warn "$f leggibile da gruppo/altri ($mode)."; fi
    fi
  done
  if [[ "$AUDIT" != off ]]; then
    info 'Audit npm sul lockfile (richiede rete)...'
    if npm audit --package-lock-only --audit-level=high --fetch-retries=0 --fetch-timeout=15000 >"$STATE_DIR/audit.log" 2>&1; then
      ok 'npm audit: nessuna vulnerabilità high/critical segnalata.'
    else
      warn "Audit con vulnerabilità o errore di rete. Log: $STATE_DIR/audit.log"
      tail -n 15 -- "$STATE_DIR/audit.log" >&2 || true
      [[ "$AUDIT" != strict ]] || fail 'Audit strict non superato.'
    fi
  else
    row 'Audit dipendenze' 'Non richiesto (--audit / --audit-strict)' "$AMBER"
  fi
}

banner
if (( EUID == 0 && ! ALLOW_ROOT )); then fail 'Esecuzione root rifiutata (usa --consenti-root solo se necessario).'; fi
umask 077
secure_state
if [[ "$MODE" == logs ]]; then
  [[ -f "$VITE_LOG" ]] || fail "Log non ancora disponibile: $VITE_LOG"
  exec tail -n 50 -F -- "$VITE_LOG"
fi
need flock
# Serializza avvio/arresto per evitare due processi concorrenti.
exec 9>"$STATE_DIR/runner.lock"
flock -n 9 || fail 'Un altro comando del runner è già in esecuzione.'

case "$MODE" in
  status)
    if load_server; then server_summary; else row 'Stato' 'NON ATTIVO / NON VERIFICATO' "$AMBER"; fi
    exit 0 ;;
  stop) stop_server; exit 0 ;;
esac

section '01' 'Environment'
for cmd in node npm curl nohup setsid stat ss; do need "$cmd"; done
[[ -f "$ROOT/package.json" && -f "$ROOT/package-lock.json" ]] || fail 'package.json o package-lock.json mancante.'
[[ "$PORT" =~ ^[0-9]{1,5}$ ]] || fail "Porta non valida: $PORT"
PORT=$((10#$PORT))
(( PORT >= 1 && PORT <= 65535 )) || fail "Porta non valida: $PORT"
[[ "$HOST" =~ ^[a-zA-Z0-9.:%_-]+$ ]] || fail "Host non valido: $HOST"
node --input-type=module <<'NODE' || fail 'Node.js non soddisfa il requisito del runner (22.12+).'
const [major, minor] = process.versions.node.split('.').map(Number);
if (!(major > 22 || major === 22 && minor >= 12)) process.exit(1);
NODE
cd -- "$ROOT"
row 'Progetto' "$(node -p 'const p=require("./package.json"); `${p.name || "the-descent"} @ ${p.version || "n/d"}`')"
row 'Directory' "$ROOT"
row 'Sistema' "$(uname -srm)"
row 'Node.js' "$(node --version)"
row 'npm' "v$(npm --version)"
row 'Modalita' 'Development / Vite'
row 'Build' "$([[ "$BUILD" == 1 ]] && printf attiva || printf saltata)"
row 'Installazione' "$([[ "$INSTALL" == 1 ]] && printf automatica || printf disabilitata)"
row 'Porta richiesta' "$PORT" "$BLUE"
row 'Politica porta' "$PORT_POLICY"
row 'Colore' "$COLOR / $PALETTE"
row 'Browser' "$([[ "$OPEN_BROWSER" == 1 ]] && printf '%s / auto-open' "$BROWSER_CHOICE" || printf disabilitato)"
row 'Utente' "$(id -un) (UID $EUID)"
row 'CPU logiche' "$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf 'n/d')"
row 'Spazio libero' "$(df -hP -- "$ROOT" | awk 'NR==2 {print $4}')"
row 'Timeout HTTP' "${TIMEOUT}s"
ok 'Ambiente verificato.'
security_checks
if [[ "$MODE" == check ]]; then
  section '03' 'Port / Diagnostics'
  if result="$(check_port "$PORT")"; then ok "Porta $PORT disponibile."; else warn "Porta $PORT: $result"; port_owner "$PORT"; fi
  if npm ls --depth=0 >"$STATE_DIR/deps.log" 2>&1; then ok 'Dipendenze coerenti.'; else warn "Dipendenze mancanti o incoerenti: $STATE_DIR/deps.log"; fi
  exit 0
fi

if [[ "$MODE" == restart ]]; then stop_server; fi
if load_server; then
  info 'Server già attivo; nessun nuovo processo avviato.'
  server_summary
  open_browser
  exit 0
fi

if [[ -f "$PID_FILE" ]]; then
  previous_pid="$(<"$PID_FILE")"
  if proc_token "$previous_pid" >/dev/null 2>&1; then
    fail "PID $previous_pid ancora attivo ma non attribuibile a questo progetto. Verifica $PID_FILE prima di procedere."
  fi
  rm -f -- "$PID_FILE" "$META_FILE"
fi

section '03' 'Port / Allocation'
select_port

section '04' 'Dependencies'
if (( REINSTALL )) || [[ ! -d node_modules ]] || ! npm ls --depth=0 >"$STATE_DIR/deps.log" 2>&1; then
  (( INSTALL )) || fail 'Dipendenze assenti o incoerenti. Rimuovi --senza-install.'
  install_args=(ci --no-audit --no-fund)
  (( ! IGNORE_SCRIPTS )) || install_args+=(--ignore-scripts)
  run_logged 'Installazione npm ci' "$STATE_DIR/install.log" npm "${install_args[@]}"
  npm ls --depth=0 >"$STATE_DIR/deps.log" 2>&1 || fail "Dipendenze non coerenti. Log: $STATE_DIR/deps.log"
else
  ok 'Dipendenze già installate e coerenti.'
fi
row 'Dipendenze' "$(node -p 'Object.keys(require("./package.json").dependencies || {}).length') runtime"
row 'Dev dependencies' "$(node -p 'Object.keys(require("./package.json").devDependencies || {}).length') dichiarate"
for package in vite typescript three gsap; do
  version="$(node -p "try { require('./node_modules/$package/package.json').version } catch { '' }" 2>/dev/null || true)"
  [[ -z "$version" ]] || row "$package" "v$version"
done
row 'Log verifica' "$STATE_DIR/deps.log"

section '05' 'Production build'
if (( BUILD )); then
  run_logged 'Build di produzione' "$STATE_DIR/build.log" npm run build
  if [[ -d dist ]]; then
    row 'Output standard' 'dist/'
    row 'Dimensione disco' "$(du -sh -- dist | cut -f1)"
    row 'File generati' "$(find dist -type f -printf '.' | wc -c | tr -d ' ')"
  fi
  row 'Log build' "$STATE_DIR/build.log"
else
  row 'Stato' 'SKIPPED / --senza-build' "$AMBER"
fi

section '06' 'Launch / Health check'
# Ricontrollo dopo la build, per ridurre la finestra di race.
select_port
# Il processo figlio non deve ereditare il lock del runner.
nohup setsid npm run dev -- --host "$HOST" --port "$PORT" --strictPort 9>&- </dev/null >"$VITE_LOG" 2>&1 &
new_pid=$!
new_token=''
for _ in {1..20}; do
  new_token="$(proc_token "$new_pid" || true)"
  [[ -n "$new_token" ]] && break
  sleep .05
done
[[ -n "$new_token" ]] || fail "Impossibile identificare il processo. Log: $VITE_LOG"
printf '%s\n' "$new_pid" "$new_token" "$HOST" "$PORT" "$ROOT" >"$META_FILE"
printf '%s\n' "$new_pid" >"$PID_FILE"
url="$(url_for "$HOST" "$PORT")"
info "Vite in avvio (PID $new_pid)..."
launch_time=$(date +%s%3N)
deadline=$((SECONDS + TIMEOUT))
while (( SECONDS < deadline )); do
  [[ "$(proc_token "$new_pid" || true)" == "$new_token" ]] || break
  response="$(http_probe "$url" || true)"
  read -r code elapsed <<< "$response"
  if [[ "$code" =~ ^2[0-9][0-9]$ ]]; then
    if ! listener_owned "$PORT" "$new_pid"; then sleep .25; continue; fi
    ok "Endpoint HTTP pronto ($(duration "$launch_time"))."
    load_server || fail 'Il processo si è arrestato dopo il controllo HTTP.'
    server_summary
    open_browser
    if (( COLS >= 28 )); then
      rule "$TL" "$TR"
      box_line 'READY / DEVELOPMENT SERVER' "$GREEN$BOLD"
      box_line "Total startup: $(duration "$START_TIME_MS")" "$MUTED"
      rule "$BL" "$BR"
    else
      ok "READY / $(duration "$START_TIME_MS")"
    fi
    printf '\n'
    exit 0
  fi
  sleep .25
done
warn 'Il server non ha superato il controllo HTTP entro il tempo previsto o si è arrestato.'
tail -n 35 -- "$VITE_LOG" >&2 || true
# Non lasciare un server avviato a meta' senza tracciamento.
stop_server
fail "Avvio fallito. Log: $VITE_LOG"
