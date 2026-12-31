# Funcoes compartilhadas: barra de progresso, downloads, winget e Lively (somente ASCII)

# ---------- Barra de progresso ----------
function Write-Bar([string]$Label, [int]$Percent, [string]$Note = '') {
    if ($global:WslProgress) {   # dentro da janela do setup
        $global:WslProgress.Label = $Label; $global:WslProgress.Note = $Note; $global:WslProgress.Percent = $Percent
        return
    }
    $filled = [int][math]::Floor($Percent * 30 / 100)
    $bar = ([string][char]0x2588) * $filled + ([string][char]0x2591) * (30 - $filled)
    Write-Host -NoNewline ("`r  {0,-28} [{1}] {2,3}% {3,-14}" -f $Label, $bar, $Percent, $Note)
}

# Download com porcentagem (no lugar do contador de bytes do Invoke-WebRequest)
function Save-Url([string]$Url, [string]$Dest, [string]$Label, [int64]$Size = 0) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $request = [Net.HttpWebRequest]::Create($Url)
    $request.UserAgent = 'win-setup-leve-installer'
    $response = $request.GetResponse()
    try {
        if ($response.ContentLength -gt 0) { $Size = $response.ContentLength }
        $in = $response.GetResponseStream()
        $out = [IO.File]::Create($Dest)
        try {
            $buffer = New-Object byte[] 262144
            $done = 0L; $last = -1
            while (($read = $in.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $out.Write($buffer, 0, $read)
                $done += $read
                if ($Size -gt 0) {
                    $pct = [int][math]::Min(100, [math]::Floor($done * 100 / $Size))
                    if ($pct -ne $last) { Write-Bar $Label $pct; $last = $pct }
                }
            }
        } finally { $out.Dispose(); $in.Dispose() }
    } finally { $response.Close() }
    Write-Bar $Label 100
    Write-Host ''
}

function Get-ReceivedBytes {
    $sum = 0L
    foreach ($nic in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
        if ($nic.OperationalStatus -eq 'Up' -and $nic.NetworkInterfaceType -ne 'Loopback') { $sum += $nic.GetIPStatistics().BytesReceived }
    }
    $sum
}

# winget sem a saida crua. Ele nao informa o progresso, entao a porcentagem e uma estimativa:
# bytes recebidos pela rede desde o inicio, comparados ao tamanho do instalador.
function Invoke-Winget([string]$Verb, [string]$Id, [string]$Label, [string[]]$Extra = @()) {
    $log = Join-Path $env:TEMP "wsl-winget-$PID.log"
    $arguments = @($Verb, '--id', $Id, '--exact', '--source', 'winget', '--accept-source-agreements', '--disable-interactivity') + $Extra
    if ($Verb -ne 'uninstall') { $arguments += '--accept-package-agreements' }
    $before = Get-ReceivedBytes
    $proc = Start-Process winget -ArgumentList $arguments -NoNewWindow -PassThru -RedirectStandardOutput $log
    $null = $proc.Handle   # necessario para ler o ExitCode depois
    $spin = '|', '/', '-', '\'
    $total = 0L; $pct = 0; $i = 0
    while (-not $proc.HasExited) {
        $note = "$($spin[$i++ % 4]) aguarde"
        if ($total -eq 0) {
            $line = Get-Content $log -ErrorAction SilentlyContinue | Where-Object { $_ -match 'https?://\S+' } | Select-Object -Last 1
            if ($line -and $line -match '(https?://\S+)') {
                try {
                    $head = [Net.HttpWebRequest]::Create($Matches[1]); $head.Method = 'HEAD'; $head.Timeout = 8000
                    $reply = $head.GetResponse(); $total = $reply.ContentLength; $reply.Close()
                } catch { $total = -1L }
            }
        }
        if ($total -gt 0 -and $Verb -ne 'uninstall') {
            $received = (Get-ReceivedBytes) - $before
            $pct = [int][math]::Max($pct, [math]::Min(99, [math]::Floor($received * 100 / $total)))
            $note = "$($spin[$i % 4]) $(if ($pct -ge 99) { 'instalando' } else { 'baixando' })"
        }
        Write-Bar $Label $pct $note
        Start-Sleep -Milliseconds 250
    }
    if ($proc.ExitCode -eq 0) {
        Write-Bar $Label 100 'ok'
        Write-Host $(if ($global:WslProgress) { "  $Label : concluido" } else { '' })
    } else {
        Write-Host ''
        Write-Warning "$Label falhou (codigo $($proc.ExitCode))."
        Get-Content $log -ErrorAction SilentlyContinue | Where-Object { $_.Trim() } | Select-Object -Last 4 | ForEach-Object { Write-Host "    $_" }
    }
    Remove-Item $log -Force -ErrorAction SilentlyContinue
}

# ---------- Lively Wallpaper ----------
function Get-Lively {
    $pkg = Get-AppxPackage -Name '*LivelyWallpaper*' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($pkg) {
        $data = Join-Path $env:LOCALAPPDATA "Packages\$($pkg.PackageFamilyName)\LocalCache\Local\Lively Wallpaper"
        return [PSCustomObject]@{ Exe = Join-Path $pkg.InstallLocation 'Build\Lively.exe'; Data = $data }
    }
    foreach ($dir in (Join-Path $env:LOCALAPPDATA 'Programs\Lively Wallpaper'), "$env:ProgramFiles\Lively Wallpaper") {
        $exe = Join-Path $dir 'Lively.exe'
        if (Test-Path $exe) { return [PSCustomObject]@{ Exe = $exe; Data = Join-Path $env:LOCALAPPDATA 'Lively Wallpaper' } }
    }
}
