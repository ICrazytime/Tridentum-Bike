# THE DESCENT | Development toolkit - Windows 10/11, PowerShell 5.1/7
# Run only in a trusted project: npm scripts execute code with your permissions.
$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Timer = [Diagnostics.Stopwatch]::StartNew()
$Mode = 'start'; $Install = $true; $Build = $true; $Reinstall = $false
$ColorMode = 'always'; if ($env:NO_COLOR) { $ColorMode = 'never' }
$Palette = 'modern'; $PortPolicy = 'auto'; $PortRange = 30
$BindHost = '127.0.0.1'; if ($env:HOST) { $BindHost = $env:HOST }
$Port = '5173'; if ($env:PORT) { $Port = $env:PORT }
$Timeout = 25; $StopTimeout = 8; $Audit = 'off'; $IgnoreScripts = $false
$AllowRemote = $false; $AllowAdmin = $false; $VerboseLogs = $false
$OpenBrowser = $true; $BrowserChoice = 'auto'; $StateDir = $null
$Lock = $null; $Client = $null; $ExitCode = 0

function Show-Help {
@'
THE DESCENT / Development toolkit for Windows

  .\scripts\avvia.cmd [opzioni]       oppure: .\scripts\avvia.ps1 [opzioni]

  --stato                 Mostra stato, PID, URL, RAM e health HTTP
  --ferma                 Arresta solo l'albero del server gestito
  --riavvia               Arresta e avvia nuovamente
  --log                   Segui stdout e stderr di Vite (Ctrl+C)
  --check                 Diagnostica senza installare, compilare o avviare
  --senza-browser         Non aprire il browser (alias --no-open)
  --apri-browser          Abilita l'apertura automatica (default)
  --browser NOME          auto | default | chromium | chrome | firefox | brave
                          edge | vivaldi | librewolf | percorso .exe assoluto
  --host HOST             IP di bind (default 127.0.0.1; localhost accettato)
  --port PORT             Porta iniziale (default 5173)
  --porta-occupata MOD    auto | chiedi | errore (default auto)
  --range N               Numero di porte alternative da provare (30)
  --timeout SEC           Timeout di avvio (25)
  --stop-timeout SEC      Timeout di arresto (8)
  --lan                   Autorizza bind non loopback
  --senza-install         Non installare/reinstallare dipendenze
  --reinstalla            Forza npm ci
  --senza-build           Salta la build
  --audit                 Audit npm opzionale (richiede rete)
  --audit-strict          Blocca per audit high/critical o fallimento audit
  --ignore-scripts        Disabilita lifecycle script di npm ci
  --consenti-admin        Consenti esecuzione elevata (sconsigliata)
  --consenti-root         Alias compatibile Linux per --consenti-admin
  --state-dir PATH        Directory di stato assoluta alternativa e dedicata
  --verbose               Mostra le ultime righe dei log
  --color                 Forza colori del terminale
  --no-color              Disattiva colori
  --color-auto            Colori su console interattiva
  --palette NOME          modern | mono
  -h, --help              Mostra questa guida

  HOST e PORT sono configurabili anche tramite ambiente.
  Esempi:
    .\scripts\avvia.cmd --senza-build --browser chromium
    .\scripts\avvia.cmd --port 5173 --porta-occupata chiedi
    .\scripts\avvia.cmd --check --audit
    .\scripts\avvia.cmd --host 0.0.0.0 --lan --senza-browser
'@ | Write-Output
}
function Integer-Option($Value, [int]$Min, [int]$Max, [string]$Label) {
    $number = 0
    if ("$Value" -notmatch '^\d{1,10}$' -or -not [int]::TryParse("$Value", [ref]$number) -or $number -lt $Min -or $number -gt $Max) { throw "$Label : valore richiesto tra $Min e $Max." }
    return $number
}
try {
    for ($i=0; $i -lt $args.Count; $i++) {
        $option = [string]$args[$i]
        if ($option -in @('--state-dir','--host','--port','--porta-occupata','--range','--timeout','--stop-timeout','--palette','--browser')) {
            $i++; if ($i -ge $args.Count) { throw "Valore mancante: $option" }; $value = [string]$args[$i]
            switch ($option) {
                '--state-dir' { $StateDir = $value }
                '--host' { $BindHost = $value }
                '--port' { $Port = $value }
                '--porta-occupata' { $PortPolicy = $value }
                '--range' { $PortRange = $value }
                '--timeout' { $Timeout = $value }
                '--stop-timeout' { $StopTimeout = $value }
                '--palette' { $Palette = $value }
                '--browser' { $BrowserChoice = $value; $OpenBrowser = $true }
            }
            continue
        }
        switch -Regex ($option) {
            '^(-h|--help)$' { Show-Help; exit 0 }
            '^--stato$' { $Mode='status' }
            '^--ferma$' { $Mode='stop' }
            '^--riavvia$' { $Mode='restart' }
            '^--log$' { $Mode='logs' }
            '^--check$' { $Mode='check' }
            '^--senza-install$' { $Install=$false }
            '^--senza-build$' { $Build=$false }
            '^--reinstalla$' { $Reinstall=$true }
            '^--(senza-browser|no-browser|no-open)$' { $OpenBrowser=$false }
            '^--(apri-browser|open-browser|open)$' { $OpenBrowser=$true }
            '^--audit$' { $Audit='warn' }
            '^--audit-strict$' { $Audit='strict' }
            '^--ignore-scripts$' { $IgnoreScripts=$true }
            '^--lan$' { $AllowRemote=$true }
            '^--consenti-(root|admin)$' { $AllowAdmin=$true }
            '^--verbose$' { $VerboseLogs=$true }
            '^--color$' { $ColorMode='always' }
            '^--no-color$' { $ColorMode='never' }
            '^--color-auto$' { $ColorMode='auto' }
            default { throw "Opzione sconosciuta: $option (usa --help)." }
        }
    }
    $Port = Integer-Option $Port 1024 65535 'Porta'
    $PortRange = Integer-Option $PortRange 1 300 'Range'
    $Timeout = Integer-Option $Timeout 1 300 'Timeout'
    $StopTimeout = Integer-Option $StopTimeout 1 300 'Stop timeout'
    if ($PortPolicy -notin @('auto','chiedi','errore')) { throw 'Politica porta non valida.' }
    if ($Palette -notin @('modern','mono')) { throw 'Palette non valida.' }
    if (-not $BrowserChoice -or $BrowserChoice.StartsWith('-')) { throw 'Browser non valido.' }
    if ($Reinstall -and -not $Install) { throw '--reinstalla incompatibile con --senza-install.' }
    if ($BindHost -eq 'localhost') { $BindHost='127.0.0.1' }
    $ip = $null
    if ($BindHost -notmatch '^[0-9a-fA-F:.]+$' -or -not [Net.IPAddress]::TryParse($BindHost,[ref]$ip)) { throw 'Host non valido: usa un indirizzo IP o localhost.' }
    $BindHost = $ip.ToString()
} catch { Write-Host ('  x  ' + $_.Exception.Message) -ForegroundColor Red; exit 2 }

$UseColor = $ColorMode -eq 'always' -or ($ColorMode -eq 'auto' -and -not [Console]::IsOutputRedirected -and -not $env:NO_COLOR)
$Tones = @{ accent='Cyan'; heading='White'; section='Magenta'; border='DarkCyan'; muted='Gray'; good='Green'; warn='Yellow'; bad='Red'; value='White' }
if ($Palette -eq 'mono') { $Tones.accent='White'; $Tones.section='White'; $Tones.border='Gray' }
function Clean-Text($Value) { return ([string]$Value -replace '[\x00-\x1f\x7f-\x9f]', '') }
function Say([string]$Text, [string]$Tone='value', [switch]$NoNewline) {
    $Text = Clean-Text $Text
    if ($UseColor) { Write-Host $Text -ForegroundColor $Tones[$Tone] -NoNewline:$NoNewline }
    else { Write-Host $Text -NoNewline:$NoNewline }
}
$Columns=80; try { $Columns=$Host.UI.RawUI.WindowSize.Width } catch {}
$Width=[Math]::Max(8,[Math]::Min(76,$Columns-4)); $Inner=$Width-4
function Box-Rule([string]$Left,[string]$Right) { Say ('  '+$Left+('─'*($Width-2))+$Right) border }
function Box-Line([string]$Text='', [string]$Tone='value') {
    # Box text is ASCII, so Length equals terminal cell width.
    do {
        $n=[Math]::Min($Inner,$Text.Length); $part=$Text.Substring(0,$n); $Text=$Text.Substring($n)
        Say '  │ ' border -NoNewline; Say ($part.PadRight($Inner)) $Tone -NoNewline; Say ' │' border
    } while ($Text.Length -gt 0)
}
function Banner {
    Write-Host ''
    Box-Rule '╭' '╮'; Box-Line; Box-Line 'T H E   D E S C E N T' heading
    Box-Line 'MOUNTAIN JOURNEY / WINDOWS DEVELOPMENT TOOLKIT' accent; Box-Line; Box-Rule '╰' '╯'
    Say ('  '+(Get-Date -Format 'dd.MM.yyyy  HH:mm:ss')+'  '+$Mode.ToUpperInvariant()) muted
}
function Section([string]$Number,[string]$Title) {
    Write-Host ''; Say ('  '+$Number+'  ') section -NoNewline; Say $Title heading
    Say ('  '+('─'*($Width-2))) muted
}
function Row([string]$Label,$Value,[string]$Tone='value') {
    if ($Columns -lt 48) { Say ('  '+$Label) muted; Say ('    '+(Clean-Text $Value)) $Tone }
    else { Say ('  '+$Label.PadRight(20)+' ') muted -NoNewline; Say (Clean-Text $Value) $Tone }
}
function Info([string]$Text) { Say ('  ›  '+$Text) accent }
function Good([string]$Text) { Say ('  ✓  '+$Text) good }
function Warn([string]$Text) { Say ('  !  '+$Text) warn }
function Seconds($Watch) { return ('{0:0.000} s' -f $Watch.Elapsed.TotalSeconds) }

# State lives outside the repository, with a project-specific key and private DACL.
function Assert-PlainPath([string]$Path,[bool]$Directory) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    $item=Get-Item -LiteralPath $Path -Force
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.PSIsContainer -ne $Directory) { throw "Percorso di stato non sicuro: $Path" }
}
function Assert-PrivateAcl([string]$Path) {
    $acl=Get-Acl -LiteralPath $Path
    $owner=$acl.GetOwner([Security.Principal.SecurityIdentifier]).Value
    if ($owner -ne $script:UserSid.Value -and $owner -notin @('S-1-5-18','S-1-5-32-544')) { throw "Proprietario non attendibile: $Path" }
    $allowed=@($script:UserSid.Value,'S-1-5-18','S-1-5-32-544')
    foreach ($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
        if ($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -notin $allowed) { throw "ACL non privata: $Path (scegli --state-dir dedicata)." }
    }
}
function Initialize-State {
    if (-not $script:StateDir) {
        $sha=[Security.Cryptography.SHA256]::Create()
        try { $hash=[BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Root.ToUpperInvariant()))).Replace('-','').Substring(0,16).ToLowerInvariant() } finally { $sha.Dispose() }
        $script:StateDir=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) "TheDescent-$hash"
    }
    if ($script:StateDir -notmatch '^[A-Za-z]:[\\/]') { throw 'La directory di stato deve essere assoluta, su disco locale.' }
    $script:StateDir=[IO.Path]::GetFullPath($script:StateDir)
    if ($script:StateDir -eq [IO.Path]::GetPathRoot($script:StateDir) -or $script:StateDir.TrimEnd('\') -eq $Root.TrimEnd('\')) { throw 'Usa una directory di stato dedicata, non la root o il progetto.' }
    Assert-PlainPath $script:StateDir $true
    if (-not (Test-Path -LiteralPath $script:StateDir)) {
        [IO.Directory]::CreateDirectory($script:StateDir) | Out-Null
        $acl=New-Object Security.AccessControl.DirectorySecurity
        $acl.SetOwner($script:UserSid)
        $acl.SetAccessRuleProtection($true,$false)
        foreach ($sid in @($script:UserSid.Value,'S-1-5-18','S-1-5-32-544') | Select-Object -Unique) {
            $identity=[Security.Principal.SecurityIdentifier]::new($sid)
            $rule=[Security.AccessControl.FileSystemAccessRule]::new($identity,[Security.AccessControl.FileSystemRights]::FullControl,([Security.AccessControl.InheritanceFlags]::ContainerInherit -bor [Security.AccessControl.InheritanceFlags]::ObjectInherit),[Security.AccessControl.PropagationFlags]::None,[Security.AccessControl.AccessControlType]::Allow)
            $acl.AddAccessRule($rule)
        }
        Set-Acl -LiteralPath $script:StateDir -AclObject $acl
    }
    Assert-PrivateAcl $script:StateDir
    foreach ($name in @('runner.lock','vite.json','vite.stdout.log','vite.stderr.log','deps.log','build.log','install.log','audit.log','browser.log')) {
        $path=Join-Path $script:StateDir $name; Assert-PlainPath $path $false
        if (Test-Path -LiteralPath $path) { Assert-PrivateAcl $path }
    }
    $script:Meta=Join-Path $script:StateDir 'vite.json'
    $script:Stdout=Join-Path $script:StateDir 'vite.stdout.log'
    $script:Stderr=Join-Path $script:StateDir 'vite.stderr.log'
}
function Write-Metadata($Record) { $Record | ConvertTo-Json -Compress | Set-Content -LiteralPath $Meta -Encoding UTF8 }
function Process-Record([int]$ProcessId) {
    try {
        $proc=Get-Process -Id $ProcessId -ErrorAction Stop
        $cim=Get-CimInstance Win32_Process -Filter "ProcessId=$ProcessId" -ErrorAction Stop
        if (-not $cim) { return $null }
        $owner=Invoke-CimMethod -InputObject $cim -MethodName GetOwnerSid -ErrorAction Stop
        if ($owner.ReturnValue -ne 0 -or $owner.Sid -ne $script:UserSid.Value) { return $null }
        return [pscustomobject]@{ processId=$ProcessId; ticks=[string]$proc.StartTime.ToUniversalTime().Ticks; exe=$proc.Path }
    } catch { return $null }
}
function Read-Server {
    if (-not (Test-Path -LiteralPath $Meta)) { return $null }
    try {
        $record=Get-Content -LiteralPath $Meta -Raw | ConvertFrom-Json
        if ($record.root -ne $Root -or $record.owner -ne $script:UserSid.Value) { return $null }
        $p=Integer-Option $record.processId 1 2147483647 'PID'
        $actual=Process-Record $p
        if (-not $actual -or $actual.ticks -ne [string]$record.ticks -or $actual.exe -ne $record.exe) { return $null }
        $null=Integer-Option $record.port 1024 65535 'Porta registrata'
        $address=$null
        if ([string]$record.bindHost -notmatch '^[0-9a-fA-F:.]+$' -or -not [Net.IPAddress]::TryParse([string]$record.bindHost,[ref]$address)) { return $null }
        return $record
    } catch { return $null }
}
function Server-Url($Record) {
    $address=[string]$Record.bindHost
    if ($address -eq '0.0.0.0') { $address='127.0.0.1' }
    if ($address -eq '::') { $address='::1' }
    if ($address.Contains(':')) { $address='['+$address+']' }
    return ('http://{0}:{1}/' -f $address,$Record.port)
}
function Get-Listeners([int]$Number) { return @(Get-NetTCPConnection -State Listen -LocalPort $Number -ErrorAction SilentlyContinue) }
function Get-Tree([int]$ProcessId) {
    $all=@(Get-CimInstance Win32_Process -Property ProcessId,ParentProcessId,CreationDate)
    $ids=New-Object 'System.Collections.Generic.HashSet[int]'; $null=$ids.Add($ProcessId)
    $start=@($all | Where-Object ProcessId -eq $ProcessId | Select-Object -First 1)
    if (-not $start.Count) { return @() }
    do {
        $changed=$false
        foreach ($p in $all) {
            if ($ids.Contains([int]$p.ParentProcessId) -and $p.CreationDate -ge $start[0].CreationDate) {
                if ($ids.Add([int]$p.ProcessId)) { $changed=$true }
            }
        }
    } while ($changed)
    return @($all | Where-Object { $ids.Contains([int]$_.ProcessId) })
}
function Test-OwnedListener($Record) {
    $fresh=Read-Server
    if (-not $fresh -or $fresh.processId -ne $Record.processId -or $fresh.ticks -ne $Record.ticks) { return $false }
    $tree=@(Get-Tree ([int]$Record.processId))
    $ids=@($tree | ForEach-Object { [int]$_.ProcessId })
    $address=[string]$Record.bindHost
    $matches=@(Get-Listeners ([int]$Record.port) | Where-Object { $_.LocalAddress -eq $address -or ($address -eq '127.0.0.1' -and $_.LocalAddress -eq '0.0.0.0') -or ($address -eq '::1' -and $_.LocalAddress -eq '::') })
    return ($matches.Count -gt 0 -and @($matches | Where-Object { [int]$_.OwningProcess -notin $ids }).Count -eq 0)
}
function Http-Probe([string]$Url) {
    $watch=[Diagnostics.Stopwatch]::StartNew(); $response=$null
    try {
        $response=$script:Client.GetAsync($Url,[Net.Http.HttpCompletionOption]::ResponseHeadersRead).GetAwaiter().GetResult()
        return [pscustomobject]@{ code=[int]$response.StatusCode; ms=$watch.Elapsed.TotalMilliseconds }
    } catch { return [pscustomobject]@{ code=0; ms=$watch.Elapsed.TotalMilliseconds } }
    finally { if ($response) { $response.Dispose() } }
}
function Test-Port([int]$Number) {
    $listener=$null
    try {
        $listener=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Parse($BindHost),$Number)
        $listener.ExclusiveAddressUse=$true; $listener.Start(); return 'OK'
    } catch {
        $e=$_.Exception.GetBaseException()
        if ($e -is [Net.Sockets.SocketException]) { return [string]$e.SocketErrorCode }
        return [string]$e.Message
    } finally { if ($listener) { $listener.Stop() } }
}
function Port-Owner([int]$Number) {
    $listeners=@(Get-Listeners $Number)
    foreach ($listener in $listeners) {
        $p=Get-Process -Id $listener.OwningProcess -ErrorAction SilentlyContinue
        Row 'Listener' (('{0}:{1} / PID {2} / {3}' -f $listener.LocalAddress,$Number,$listener.OwningProcess,$p.ProcessName)) warn
    }
    if (-not $listeners.Count) { Warn 'Listener non identificabile: porta riservata, permessi o race.' }
}
function Select-Port {
    $reason=Test-Port $script:Port
    if ($reason -eq 'OK') { Good "Porta $script:Port disponibile."; return }
    Warn "Bind ${BindHost}:$script:Port non disponibile ($reason)."; Port-Owner $script:Port
    # Windows may return AccessDenied for excluded/reserved port ranges.
    if ($reason -notin @('AddressAlreadyInUse','AccessDenied')) { throw "Errore di bind: $reason. Verifica l'indirizzo di rete." }
    if ($PortPolicy -eq 'errore') { throw 'Porta non disponibile. Usa --port o --porta-occupata auto.' }
    if ($PortPolicy -eq 'chiedi') {
        if ([Console]::IsInputRedirected) { throw 'La modalità chiedi richiede input interattivo.' }
        Say '  [1] Cerca porta libera   [2] Scegli porta   [3] Annulla' accent
        switch (Read-Host '  Scelta') {
            '1' {}
            '2' { $chosen=Integer-Option (Read-Host '  Porta') 1024 65535 'Porta'; if ((Test-Port $chosen) -ne 'OK') { throw 'Porta selezionata non disponibile.' }; $script:Port=$chosen; Good "Porta scelta: $chosen"; return }
            default { throw 'Avvio annullato.' }
        }
    }
    $initial=$script:Port
    for ($candidate=$initial+1; $candidate -le [Math]::Min(65535,$initial+$PortRange); $candidate++) {
        $reason=Test-Port $candidate
        if ($reason -eq 'OK') { $script:Port=$candidate; Good "Porta alternativa: $initial -> $candidate (nessun processo arrestato)."; return }
        if ($reason -notin @('AddressAlreadyInUse','AccessDenied')) { throw "Errore di bind sulla porta ${candidate}: $reason" }
    }
    throw "Nessuna porta disponibile dopo $initial (range $PortRange)."
}
function Stop-Server {
    $record=Read-Server
    if (-not $record) { Warn 'Nessun processo del runner verificabile. Nessun processo terminato.'; return }
    $processId=[int]$record.processId
    Info "Arresto albero Vite (PID $processId)..."
    # Revalidate immediately before taskkill. No kill-by-port or kill-by-name.
    $fresh=Read-Server
    if (-not $fresh -or $fresh.processId -ne $processId -or $fresh.ticks -ne $record.ticks) { throw 'Identità del processo cambiata; arresto annullato.' }
    $watch=[Diagnostics.Stopwatch]::StartNew()
    $killer=Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\taskkill.exe') -ArgumentList @('/PID',"$processId",'/T','/F') -WindowStyle Hidden -PassThru
    if (-not $killer.WaitForExit($StopTimeout*1000)) { throw 'Timeout taskkill; metadati conservati.' }
    while ((Read-Server) -and $watch.Elapsed.TotalSeconds -lt $StopTimeout) { Start-Sleep -Milliseconds 150 }
    if (Read-Server) { throw 'Arresto non confermato; metadati conservati.' }
    if ($killer.ExitCode -ne 0) { Warn "taskkill ha restituito exit $($killer.ExitCode); processo principale non più verificabile." }
    if (@(Get-Listeners ([int]$record.port)).Count) { Warn 'La porta ha ancora un listener; nessun ulteriore processo verrà terminato.' }
    Remove-Item -LiteralPath $Meta -Force; Good 'Processo principale arrestato.'
}
function Server-Summary($Record) {
    Section '::' 'Server / Runtime'
    $p=Get-Process -Id ([int]$Record.processId) -ErrorAction Stop
    Row 'Stato' 'PROCESSO ATTIVO' good; Row 'PID' $Record.processId
    Row 'Uptime' ((New-TimeSpan -Start $p.StartTime -End (Get-Date)).ToString('d\.hh\:mm\:ss'))
    Row 'RAM processo' ('{0:0.0} MiB' -f ($p.WorkingSet64/1MB))
    $tree=@(Get-Tree ([int]$Record.processId)); $total=0L
    foreach ($child in $tree) { $cp=Get-Process -Id $child.ProcessId -ErrorAction SilentlyContinue; if ($cp) { $total+=$cp.WorkingSet64 } }
    Row 'Albero processi' ('{0} processi / {1:0.0} MiB working set (somma)' -f $tree.Count,($total/1MB))
    $url=Server-Url $Record; Row 'Bind' ("{0}:{1}" -f $Record.bindHost,$Record.port); Row 'URL locale' $url accent
    $probe=Http-Probe $url
    if ($probe.code -ge 200 -and $probe.code -lt 300 -and (Test-OwnedListener $Record)) { Row 'Health HTTP' "$($probe.code) OK / listener verificato" good; Row 'Risposta HTTP' ('{0:0.0} ms' -f $probe.ms) }
    else { Row 'Health HTTP' "$($probe.code) / non verificato" warn }
    Row 'Log stdout' $Stdout; Row 'Log stderr' $Stderr; Row 'Stato runner' $StateDir
    Row 'Log live' '.\scripts\avvia.cmd --log' accent; Row 'Riavvia' '.\scripts\avvia.cmd --riavvia' accent; Row 'Arresta' '.\scripts\avvia.cmd --ferma' accent
}

function Resolve-Browser {
    $names=@{
        chromium=@('chromium.exe','chrome.exe'); chrome=@('chrome.exe'); 'google-chrome'=@('chrome.exe');
        brave=@('brave.exe'); firefox=@('firefox.exe'); librewolf=@('librewolf.exe');
        vivaldi=@('vivaldi.exe'); edge=@('msedge.exe'); 'microsoft-edge'=@('msedge.exe')
    }
    $folders=@{
        chromium=@('Chromium\Application\chrome.exe','Chromium\Application\chromium.exe');
        chrome=@('Google\Chrome\Application\chrome.exe'); 'google-chrome'=@('Google\Chrome\Application\chrome.exe');
        brave=@('BraveSoftware\Brave-Browser\Application\brave.exe'); firefox=@('Mozilla Firefox\firefox.exe');
        librewolf=@('LibreWolf\librewolf.exe'); vivaldi=@('Vivaldi\Application\vivaldi.exe');
        edge=@('Microsoft\Edge\Application\msedge.exe'); 'microsoft-edge'=@('Microsoft\Edge\Application\msedge.exe')
    }
    if ($BrowserChoice -eq 'default') { return [pscustomobject]@{ label='Browser predefinito'; path=$null } }
    if ([IO.Path]::IsPathRooted($BrowserChoice)) {
        if ([IO.Path]::GetExtension($BrowserChoice) -ne '.exe' -or -not (Test-Path -LiteralPath $BrowserChoice -PathType Leaf)) { return $null }
        return [pscustomobject]@{ label=[IO.Path]::GetFileName($BrowserChoice); path=$BrowserChoice }
    }
    $choices=@($BrowserChoice); if ($BrowserChoice -eq 'auto') { $choices=@('chromium','chrome','brave','firefox','librewolf','vivaldi','edge') }
    foreach ($choice in $choices) {
        if (-not $names.ContainsKey($choice)) {
            if ($choice -notmatch '^[a-zA-Z0-9._-]+$') { continue }
            $exe=$choice; if (-not $exe.EndsWith('.exe')) { $exe+='.exe' }
            $command=Get-Command $exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($command) { return [pscustomobject]@{ label=$choice; path=$command.Source } }
            continue
        }
        foreach ($base in @($env:LOCALAPPDATA,$env:ProgramFiles,${env:ProgramFiles(x86)}) | Where-Object { $_ }) {
            foreach ($rel in $folders[$choice]) {
                $candidate=Join-Path $base $rel
                if (Test-Path -LiteralPath $candidate -PathType Leaf) { return [pscustomobject]@{ label=$choice; path=$candidate } }
            }
        }
        foreach ($exe in $names[$choice]) {
            # Chromium can use chrome.exe, but do not mislabel Google Chrome from PATH/registry.
            if ($choice -eq 'chromium' -and $exe -eq 'chrome.exe') { continue }
            $command=Get-Command $exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($command) { return [pscustomobject]@{ label=$choice; path=$command.Source } }
            foreach ($key in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths','HKLM:\Software\Microsoft\Windows\CurrentVersion\App Paths','HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths')) {
                try {
                    $entry=Get-Item -LiteralPath (Join-Path $key $exe) -ErrorAction Stop
                    $candidate=[Environment]::ExpandEnvironmentVariables([string]$entry.GetValue('')).Trim('"')
                    if ($candidate -and [IO.Path]::IsPathRooted($candidate) -and [IO.Path]::GetExtension($candidate) -eq '.exe' -and (Test-Path -LiteralPath $candidate -PathType Leaf)) { return [pscustomobject]@{ label=$choice; path=$candidate } }
                } catch {}
            }
        }
    }
    if ($BrowserChoice -eq 'auto') { return [pscustomobject]@{ label='Browser predefinito'; path=$null } }
    return $null
}
function Open-Preview($Record) {
    Section '::' 'Browser / Preview'
    if (-not $OpenBrowser) { Row 'Apertura' 'Disabilitata (--senza-browser)' muted; return }
    if ($script:Elevated) { Warn 'Apertura browser saltata: sessione elevata.'; return }
    if (-not [Environment]::UserInteractive -or (Get-Process -Id $PID).SessionId -eq 0) { Warn 'Sessione grafica non rilevata.'; return }
    $url=Server-Url $Record; Row 'URL' $url accent
    $probe=Http-Probe $url
    if ($probe.code -lt 200 -or $probe.code -ge 300 -or -not (Test-OwnedListener $Record)) { Warn 'Endpoint non pronto o listener non verificato: apertura annullata.'; return }
    $browser=Resolve-Browser
    if (-not $browser) { Warn "Browser non trovato: $BrowserChoice. Apri manualmente l'URL."; return }
    Row 'Browser' $browser.label
    try {
        if ($browser.path) { Start-Process -FilePath $browser.path -ArgumentList @($url) -ErrorAction Stop }
        else { Start-Process -FilePath $url -ErrorAction Stop }
        Good 'Richiesta di apertura inviata al browser.'
        ('{0:o} | {1} | {2}' -f (Get-Date),$browser.label,$url) | Add-Content -LiteralPath (Join-Path $StateDir 'browser.log') -Encoding UTF8
    } catch { Warn ('Apertura non riuscita; il server resta attivo: '+$_.Exception.Message) }
}
function Invoke-NpmLog([string[]]$NpmArgs,[string]$LogPath) {
    # Windows PowerShell 5.1 can turn native stderr into ErrorRecords.
    $ErrorActionPreference='Continue'
    $PSNativeCommandUseErrorActionPreference=$false
    & $script:NpmExe @NpmArgs 2>&1 | ForEach-Object { $_.ToString() } | Out-File -LiteralPath $LogPath -Encoding utf8 -ErrorAction Stop
    return [int]$LASTEXITCODE
}
function Run-Logged([string]$Label,[string]$LogPath,[string[]]$NpmArgs) {
    $watch=[Diagnostics.Stopwatch]::StartNew(); Info "$Label..."
    $code=Invoke-NpmLog $NpmArgs $LogPath
    if ($code -ne 0) { Get-Content -LiteralPath $LogPath -Tail 35 | ForEach-Object { Say ('    '+$_) muted }; throw "$Label fallita (exit $code). Log: $LogPath" }
    Good "$Label OK ($(Seconds $watch))"
    if ($VerboseLogs) { Get-Content -LiteralPath $LogPath -Tail 12 | ForEach-Object { Say ('    '+$_) muted } }
}
function Check-ProjectAcl([string]$Path,[bool]$Secret=$false) {
    if (-not (Test-Path -LiteralPath $Path)) { return }
    try {
        $acl=Get-Acl -LiteralPath $Path
        $broad=@('S-1-1-0','S-1-5-11','S-1-5-32-545','S-1-5-32-546')
        $writeMask=[Security.AccessControl.FileSystemRights]::WriteData -bor [Security.AccessControl.FileSystemRights]::AppendData -bor [Security.AccessControl.FileSystemRights]::ChangePermissions -bor [Security.AccessControl.FileSystemRights]::TakeOwnership -bor [Security.AccessControl.FileSystemRights]::Delete
        $readMask=[Security.AccessControl.FileSystemRights]::ReadData
        foreach ($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
            if ($rule.AccessControlType -eq 'Allow' -and $rule.IdentityReference.Value -in $broad) {
                if (($rule.FileSystemRights -band $writeMask) -or ($Secret -and ($rule.FileSystemRights -band $readMask))) { Warn "ACL potenzialmente troppo permissiva: $Path"; return }
            }
        }
    } catch { Warn "Impossibile verificare ACL: $Path" }
}
function Security-Checks {
    Section '02' 'Security / Preflight'
    if ($script:Elevated) { Warn 'Esecuzione amministratore autorizzata esplicitamente.' } else { Good 'Esecuzione senza privilegi amministrativi.' }
    if ([Net.IPAddress]::IsLoopback([Net.IPAddress]::Parse($BindHost))) { Good 'Bind limitato al loopback.' }
    else { if (-not $AllowRemote) { throw 'Bind non loopback: autorizza esplicitamente con --lan.' }; Warn 'Server dev esposto alla rete. Non usare come server di produzione.' }
    Good 'Porta >=1024; ACL della directory di stato verificate.'
    if (-not $script:Manifest.scripts.dev -or -not $script:Lockfile.lockfileVersion) { throw 'Manifest o lockfile non valido; script dev richiesto.' }
    if ($Build -and -not $script:Manifest.scripts.build) { throw 'Script build mancante.' }
    Good 'Manifest e lockfile JSON leggibili; script npm richiesti presenti.'
    Check-ProjectAcl $Root; Check-ProjectAcl (Join-Path $Root 'package.json'); Check-ProjectAcl (Join-Path $Root 'package-lock.json')
    foreach ($name in @('.env','.env.local','.env.development','.env.development.local')) { Check-ProjectAcl (Join-Path $Root $name) $true }
    if ($IgnoreScripts) { Row 'Lifecycle npm ci' 'Disabilitati (non riguarda npm run)' good }
    else { Row 'Lifecycle npm ci' 'Abilitati (codice di terze parti)' warn }
    if ($Audit -ne 'off') {
        Info 'Audit npm sul lockfile (richiede rete)...'
        $path=Join-Path $StateDir 'audit.log'; $code=Invoke-NpmLog @('audit','--package-lock-only','--audit-level=high','--fetch-retries=0','--fetch-timeout=15000') $path
        if ($code -eq 0) { Good 'npm audit: soglia high/critical non superata.' }
        else { Warn "Audit con vulnerabilità o errore di rete. Log: $path"; Get-Content -LiteralPath $path -Tail 15 | ForEach-Object { Say ('    '+$_) muted }; if ($Audit -eq 'strict') { throw 'Audit strict non superato.' } }
    } else { Row 'Audit dipendenze' 'Non richiesto (--audit / --audit-strict)' warn }
}
function Follow-Logs {
    $files=@($Stdout,$Stderr); $streams=@{}; $readers=@{}
    try {
        if (-not (Test-Path -LiteralPath $Stdout) -and -not (Test-Path -LiteralPath $Stderr)) { throw 'Log Vite non ancora disponibili.' }
        Info 'Log live stdout/stderr (Ctrl+C per uscire; riapri dopo un riavvio).'
        foreach ($file in $files) {
            if (-not (Test-Path -LiteralPath $file)) { continue }
            $streams[$file]=[IO.File]::Open($file,[IO.FileMode]::Open,[IO.FileAccess]::Read,([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
            $readers[$file]=[IO.StreamReader]::new($streams[$file],[Text.Encoding]::UTF8,$true)
            $lines=New-Object 'System.Collections.Generic.Queue[string]'
            while (-not $readers[$file].EndOfStream) { $lines.Enqueue($readers[$file].ReadLine()); if ($lines.Count -gt 50) { $null=$lines.Dequeue() } }
            foreach ($line in $lines) { Say ('  ['+[IO.Path]::GetFileName($file)+'] '+$line) muted }
        }
        while ($true) {
            foreach ($file in $files) {
                if (-not $readers.ContainsKey($file)) { continue }
                while (-not $readers[$file].EndOfStream) { Say ('  ['+[IO.Path]::GetFileName($file)+'] '+$readers[$file].ReadLine()) $(if ($file -eq $Stderr) {'warn'} else {'value'}) }
            }
            Start-Sleep -Milliseconds 250
        }
    } finally { foreach ($reader in $readers.Values) { $reader.Dispose() }; foreach ($stream in $streams.Values) { $stream.Dispose() } }
}
function Start-Vite {
    $npmCli=Join-Path (Split-Path -Parent $script:NpmExe) 'node_modules\npm\bin\npm-cli.js'
    if (Test-Path -LiteralPath $npmCli -PathType Leaf) {
        $program=$script:NodeExe
        $arguments='"'+$npmCli+'" run dev -- --host '+$BindHost+' --port '+$script:Port+' --strictPort'
    } else {
        # cmd.exe fallback for version-manager shims. No shell metacharacters in host/port;
        # reject expansion-sensitive npm paths rather than constructing unsafe commands.
        if ($script:NpmExe -match '[%!?&|<>^"\r\n]') { throw 'Percorso npm non compatibile con il fallback cmd.exe.' }
        $program=Join-Path $env:SystemRoot 'System32\cmd.exe'
        $arguments='/d /s /c ""'+$script:NpmExe+'" run dev -- --host '+$BindHost+' --port '+$script:Port+' --strictPort"'
    }
    $p=Start-Process -FilePath $program -ArgumentList $arguments -WorkingDirectory $Root -WindowStyle Hidden -RedirectStandardOutput $Stdout -RedirectStandardError $Stderr -PassThru
    $actual=$null
    for ($i=0;$i -lt 15;$i++) { $actual=Process-Record $p.Id; if ($actual -or $p.HasExited) { break }; Start-Sleep -Milliseconds 100 }
    if (-not $actual -or -not $actual.exe) { throw "Impossibile verificare identità del processo PID $($p.Id). Controlla i log; nessun processo non verificato sarà terminato." }
    $record=[pscustomobject]@{ processId=$actual.processId; ticks=$actual.ticks; exe=$actual.exe; owner=$script:UserSid.Value; root=$Root; bindHost=$BindHost; port=$script:Port }
    Write-Metadata $record
    return $record
}

try {
    if ($env:OS -ne 'Windows_NT') { throw 'Questo runner richiede Windows 10/11.' }
    if ($Root -notmatch '^[A-Za-z]:[\\/]') { throw 'Usa una directory locale per il progetto (non UNC).' }
    $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
    $script:UserSid=$identity.User
    $principal=[Security.Principal.WindowsPrincipal]::new($identity)
    $script:Elevated=$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    Banner
    if ($script:Elevated -and -not $AllowAdmin) { throw 'Esecuzione amministratore rifiutata. Usa un terminale normale (--consenti-admin solo se necessario).' }
    Initialize-State
    if ($Mode -eq 'logs') { Follow-Logs; exit 0 }
    try { $Lock=[IO.File]::Open((Join-Path $StateDir 'runner.lock'),[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None) } catch { throw 'Un altro comando del runner è in esecuzione o il lock non è accessibile.' }
    if (-not (Get-Command Get-NetTCPConnection -ErrorAction SilentlyContinue)) { throw 'Get-NetTCPConnection non disponibile. Richiesto Windows 10/11 con modulo NetTCPIP.' }
    Add-Type -AssemblyName System.Net.Http
    $handler=New-Object Net.Http.HttpClientHandler; $handler.UseProxy=$false; $handler.AllowAutoRedirect=$false
    $script:Client=[Net.Http.HttpClient]::new($handler); $script:Client.Timeout=[TimeSpan]::FromSeconds(2)
    if ($Mode -eq 'status') { $record=Read-Server; if ($record) { Server-Summary $record } else { Row 'Stato' 'NON ATTIVO / NON VERIFICATO' warn }; exit 0 }
    if ($Mode -eq 'stop') { Stop-Server; exit 0 }
    Set-Location -LiteralPath $Root
    Section '01' 'Environment'
    $node=Get-Command node.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $npm=Get-Command npm.cmd -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $node -or -not $npm) { throw 'Node.js o npm.cmd non trovato nel PATH.' }
    $script:NodeExe=$node.Source; $script:NpmExe=$npm.Source
    foreach ($name in @('package.json','package-lock.json')) { if (-not (Test-Path -LiteralPath (Join-Path $Root $name) -PathType Leaf)) { throw "$name mancante." } }
    $script:Manifest=Get-Content -LiteralPath (Join-Path $Root 'package.json') -Raw | ConvertFrom-Json
    $script:Lockfile=Get-Content -LiteralPath (Join-Path $Root 'package-lock.json') -Raw | ConvertFrom-Json
    $nodeVersion=(& $script:NodeExe --version | Select-Object -First 1)
    if ($LASTEXITCODE -ne 0 -or $nodeVersion -notmatch '^v(\d+)\.(\d+)\.') { throw 'Impossibile determinare versione Node.js.' }
    if ([int]$Matches[1] -lt 22 -or ([int]$Matches[1] -eq 22 -and [int]$Matches[2] -lt 12)) { throw 'Node.js non soddisfa il requisito del runner (22.12+).' }
    $npmVersion=(& $script:NpmExe --version | Select-Object -First 1)
    if ($LASTEXITCODE -ne 0) { throw 'npm non funzionante.' }
    Row 'Progetto' "$($Manifest.name) @ $($Manifest.version)"; Row 'Directory' $Root
    Row 'Sistema' ([Environment]::OSVersion.VersionString); Row 'PowerShell' $PSVersionTable.PSVersion
    Row 'Node.js' $nodeVersion accent; Row 'npm' "v$npmVersion" accent
    Row 'Modalità' 'Development / Vite'; Row 'Build' $(if ($Build) {'attiva'} else {'saltata'})
    Row 'Installazione' $(if ($Install) {'automatica'} else {'disabilitata'})
    Row 'Porta richiesta' $Port accent; Row 'Politica porta' $PortPolicy; Row 'Colore' "$ColorMode / $Palette"
    Row 'Browser' $(if ($OpenBrowser) {"$BrowserChoice / auto-open"} else {'disabilitato'})
    Row 'Utente' $identity.Name; Row 'CPU logiche' ([Environment]::ProcessorCount)
    try { $disk=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($Root)); Row 'Spazio libero' ('{0:0.00} GiB' -f ($disk.AvailableFreeSpace/1GB)) } catch {}
    Row 'Timeout HTTP' "${Timeout}s"; Good 'Ambiente verificato.'
    Security-Checks
    $depsLog=Join-Path $StateDir 'deps.log'
    if ($Mode -eq 'check') {
        Section '03' 'Port / Diagnostics'
        $reason=Test-Port $Port; if ($reason -eq 'OK') { Good "Porta $Port disponibile." } else { Warn "Porta ${Port}: $reason"; Port-Owner $Port }
        if ((Invoke-NpmLog @('ls','--depth=0') $depsLog) -eq 0) { Good 'Dipendenze coerenti.' } else { Warn "Dipendenze mancanti o incoerenti: $depsLog" }
        exit 0
    }
    if ($Mode -eq 'restart') { Stop-Server }
    $record=Read-Server
    if ($record) { Info 'Server già attivo; nessun nuovo processo avviato.'; Server-Summary $record; Open-Preview $record; exit 0 }
    if (Test-Path -LiteralPath $Meta) {
        # Never overwrite a record with an unverified, still-live PID.
        try { $old=Get-Content -LiteralPath $Meta -Raw | ConvertFrom-Json; $oldPid=Integer-Option $old.processId 1 2147483647 'PID' } catch { throw "Metadati non leggibili. Verifica manualmente $Meta." }
        if ($old.root -ne $Root -or $old.owner -ne $script:UserSid.Value) { throw 'Metadati appartenenti a un altro progetto/utente; usa una directory di stato diversa.' }
        if (Get-Process -Id $oldPid -ErrorAction SilentlyContinue) { throw "PID $oldPid ancora attivo ma non verificato. Nessun processo arrestato; verifica $Meta." }
        Remove-Item -LiteralPath $Meta -Force
    }
    Section '03' 'Port / Allocation'; Select-Port
    Section '04' 'Dependencies'
    if ($Reinstall -or -not (Test-Path -LiteralPath (Join-Path $Root 'node_modules') -PathType Container) -or (Invoke-NpmLog @('ls','--depth=0') $depsLog) -ne 0) {
        if (-not $Install) { throw 'Dipendenze assenti/incoerenti. Rimuovi --senza-install.' }
        $installArgs=@('ci','--no-audit','--no-fund'); if ($IgnoreScripts) { $installArgs+='--ignore-scripts' }
        Run-Logged 'Installazione npm ci' (Join-Path $StateDir 'install.log') $installArgs
        if ((Invoke-NpmLog @('ls','--depth=0') $depsLog) -ne 0) { throw "Dipendenze incoerenti. Log: $depsLog" }
    } else { Good 'Dipendenze già installate e coerenti.' }
    $runtimeCount=0; $devCount=0
    if ($Manifest.dependencies) { $runtimeCount=@($Manifest.dependencies.PSObject.Properties).Count }
    if ($Manifest.devDependencies) { $devCount=@($Manifest.devDependencies.PSObject.Properties).Count }
    Row 'Dipendenze' "$runtimeCount runtime"; Row 'Dev dependencies' "$devCount dichiarate"
    foreach ($package in @('vite','typescript','three','gsap')) {
        $packageFile=Join-Path $Root "node_modules\$package\package.json"
        if (Test-Path -LiteralPath $packageFile) { $v=(Get-Content -LiteralPath $packageFile -Raw | ConvertFrom-Json).version; Row $package "v$v" accent }
    }
    Row 'Log verifica' $depsLog
    Section '05' 'Production build'
    if ($Build) {
        $buildLog=Join-Path $StateDir 'build.log'; Run-Logged 'Build di produzione' $buildLog @('run','build')
        if (Test-Path -LiteralPath (Join-Path $Root 'dist') -PathType Container) {
            $files=@(Get-ChildItem -LiteralPath (Join-Path $Root 'dist') -Recurse -File -Force)
            $size=($files | Measure-Object Length -Sum).Sum
            Row 'Output standard' 'dist/'; Row 'Dimensione disco' ('{0:0.0} KiB' -f ($size/1KB)); Row 'File generati' $files.Count
        }
        Row 'Log build' $buildLog
    } else { Row 'Stato' 'SKIPPED / --senza-build' warn }
    Section '06' 'Launch / Health check'; Select-Port
    $record=Start-Vite; Info "Vite in avvio (PID $($record.processId))..."
    $url=Server-Url $record; $launch=[Diagnostics.Stopwatch]::StartNew(); $ready=$false
    try {
        while ($launch.Elapsed.TotalSeconds -lt $Timeout) {
            if (-not (Read-Server)) { break }
            $probe=Http-Probe $url
            if ($probe.code -ge 200 -and $probe.code -lt 300 -and (Test-OwnedListener $record)) { $ready=$true; break }
            Start-Sleep -Milliseconds 250
        }
        if (-not $ready) { throw 'Il server non ha superato il controllo HTTP o non è più attivo.' }
    } catch {
        Warn $_.Exception.Message
        foreach ($file in @($Stdout,$Stderr)) { if (Test-Path -LiteralPath $file) { Get-Content -LiteralPath $file -Tail 25 | ForEach-Object { Say ('    '+$_) muted } } }
        Stop-Server; throw "Avvio fallito. Log: $StateDir"
    }
    Good "Endpoint HTTP pronto ($(Seconds $launch))."
    Server-Summary $record; Open-Preview $record
    Write-Host ''; Box-Rule '╭' '╮'; Box-Line 'READY / DEVELOPMENT SERVER' good; Box-Line $url accent; Box-Line "Total startup: $(Seconds $Timer)" muted; Box-Rule '╰' '╯'; Write-Host ''
} catch {
    Say ('  ×  '+$_.Exception.Message) bad
    $ExitCode=1
} finally {
    if ($Client) { $Client.Dispose() }
    if ($Lock) { $Lock.Dispose() }
}
exit $ExitCode
