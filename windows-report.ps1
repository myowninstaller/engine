# Tells the site that Windows is ready, gets the chosen files and runs the owner's own command.
# Works on PowerShell 4 (Server 2012 R2) and later. Removes itself at the end.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$drive = $env:SystemDrive
$cfgFile = "$drive\windows-report.cfg"
if (-not (Test-Path $cfgFile)) { schtasks /delete /f /tn WindowsReport | Out-Null; exit }
$mutex = New-Object Threading.Mutex($false, 'Global\WindowsReport')
if (-not $mutex.WaitOne(0)) { exit }
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]3072

$cfg = @{}
$files = @()
foreach ($line in [IO.File]::ReadAllLines($cfgFile)) {
    $i = $line.IndexOf('=')
    if ($i -lt 1) { continue }
    $k = $line.Substring(0, $i); $v = $line.Substring($i + 1)
    if ($k -eq 'file') { $files += $v } else { $cfg[$k] = $v }
}

function Send([int]$n, [string]$stage, [string]$msg, [string]$extra) {
    $body = "src=windows`nn=$n`nstage=$stage`nmsg=$msg`n$extra`n"
    foreach ($try in 1..40) {
        try {
            $null = Invoke-WebRequest -UseBasicParsing -Method Post -Uri $cfg.url -TimeoutSec 20 -ContentType 'text/plain' `
                -Headers @{ Authorization = "Bearer $($cfg.token)" } -Body ([Text.Encoding]::UTF8.GetBytes($body))
            return
        } catch {
            $r = $_.Exception.Response
            if ($r -and [int]$r.StatusCode -ge 400 -and [int]$r.StatusCode -lt 429) { return }
            Start-Sleep -Seconds 15
        }
    }
}

$os = Get-WmiObject Win32_OperatingSystem
Send 1 'windows' "$($os.Caption.Trim()) build $($os.BuildNumber) is installed" ''

$port = [int]$cfg.port
foreach ($try in 1..60) {
    $c = New-Object Net.Sockets.TcpClient
    try { $c.Connect('127.0.0.1', $port); $c.Close(); Send 2 'rdp' '' ''; break } catch { Start-Sleep -Seconds 10 }
}

$desk = [Environment]::GetFolderPath('CommonDesktopDirectory')
$n = 10
foreach ($f in $files) {
    $n++
    $max, $name, $url = $f.Split('|', 3)
    $to = Join-Path $desk $name
    if (Test-Path $to) { continue }
    $tmp = "$drive\Windows\Temp\get-$n.tmp"
    $err = ''
    foreach ($try in 1..3) {
        $err = ''
        try {
            if ([int]$max -gt 0) {
                $q = [Net.WebRequest]::Create($url); $q.Method = 'HEAD'; $q.Timeout = 30000
                $size = 0
                try { $a = $q.GetResponse(); $size = $a.ContentLength; $a.Close() } catch { }
                if ($size -gt [int]$max * 1MB) { $err = "it is larger than $max MB"; break }
            }
            $w = New-Object Net.WebClient
            $w.Headers.Add('User-Agent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)')
            $w.DownloadFile($url, $tmp)
            Move-Item -Force $tmp $to
            break
        } catch { $err = $_.Exception.GetBaseException().Message; Start-Sleep -Seconds 10 }
    }
    Remove-Item -Force -ErrorAction SilentlyContinue $tmp
    if ($err) { Send $n 'files' "Could not get ${name}: $err" "ok=0" } else { Send $n 'files' "$name is on the desktop" "ok=1" }
}

if ($cfg.command) {
    $text = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($cfg.command))
    $ps = $text.StartsWith('#ps1')
    $own = "$drive\Windows\Temp\own-command." + $(if ($ps) { 'ps1' } else { 'cmd' })
    [IO.File]::WriteAllText($own, $text, (New-Object Text.UTF8Encoding($ps)))
    # Once only, also when it restarts Windows itself.
    [IO.File]::WriteAllLines($cfgFile, @([IO.File]::ReadAllLines($cfgFile) | Where-Object { $_ -notlike 'command=*' }))
    $log = "$drive\own-command.log"
    try {
        $run = if ($ps) { "powershell.exe -NoProfile -ExecutionPolicy Bypass -File ""$own""" } else { """$own""" }
        $p = Start-Process -PassThru -WindowStyle Hidden cmd.exe -ArgumentList "/d /s /c ""$run >""$log"" 2>&1"""
        $null = $p.Handle
        if ($p.WaitForExit(3600000)) { $m = "Your own command ended with code $($p.ExitCode), log: $log"; $good = [int]($p.ExitCode -eq 0) } else { $m = "Your own command is still running after an hour, log: $log"; $good = 0 }
        Send 90 'files' $m "ok=$good"
    } catch { Send 90 'files' "Your own command did not start: $($_.Exception.Message)" 'ok=0' }
}
if ($files.Count -or $cfg.command -ne $null) { Send 99 'files' 'Extra files and commands are finished' "state=done" }

schtasks /delete /f /tn WindowsReport | Out-Null
Remove-Item -Force -ErrorAction SilentlyContinue $cfgFile, "$drive\windows-report.ps1"
