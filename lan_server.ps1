param(
  [int]$Port = 8080,
  [switch]$CopyLink
)
$ErrorActionPreference = 'Continue'
$root = [IO.Path]::GetFullPath($PSScriptRoot).TrimEnd('\')

$mime = @{
  '.html' = 'text/html; charset=utf-8'
  '.htm'  = 'text/html; charset=utf-8'
  '.js'   = 'application/javascript; charset=utf-8'
  '.css'  = 'text/css; charset=utf-8'
  '.json' = 'application/json; charset=utf-8'
  '.png'  = 'image/png'
  '.jpg'  = 'image/jpeg'
  '.jpeg' = 'image/jpeg'
  '.gif'  = 'image/gif'
  '.svg'  = 'image/svg+xml'
  '.ico'  = 'image/x-icon'
  '.webp' = 'image/webp'
  '.woff2'= 'font/woff2'
}

function Get-LanShareState {
  param([int]$ListenPort)
  $upAdapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
    $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Virtual|Loopback|VPN|Hyper-V|Bluetooth'
  })
  $upNames = @($upAdapters | Select-Object -ExpandProperty Name)
  $wifiNames = @($upAdapters | Where-Object { $_.Name -like 'Wi-Fi*' -or $_.InterfaceDescription -match 'Wi-Fi|Wireless|802\.11' } | Select-Object -ExpandProperty Name)

  $allIPv4 = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object {
    $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and
    ($upNames.Count -eq 0 -or $upNames -contains $_.InterfaceAlias)
  })

  $wifiIpObj = $allIPv4 | Where-Object { $wifiNames -contains $_.InterfaceAlias } | Select-Object -First 1
  if (-not $wifiIpObj) {
    $wifiIpObj = $allIPv4 | Where-Object { $_.InterfaceAlias -like 'Wi-Fi*' } | Select-Object -First 1
  }
  $orderedIps = @()
  if ($wifiIpObj) { $orderedIps += $wifiIpObj.IPAddress }
  foreach ($item in $allIPv4) {
    if ($orderedIps -notcontains $item.IPAddress) { $orderedIps += $item.IPAddress }
  }
  $primaryIp = if ($orderedIps.Count -gt 0) { $orderedIps[0] } else { '127.0.0.1' }
  $wifiIp = if ($wifiIpObj) { $wifiIpObj.IPAddress } else { $primaryIp }

  $ssid = ''
  try {
    $wlan = (netsh wlan show interfaces 2>$null | Out-String)
    if ($wlan -match 'SSID\s*:\s*([^\r\n]+)') { $ssid = $Matches[1].Trim() }
  } catch {}

  $fwOk = $false
  try {
    $fwRaw = (netsh advfirewall firewall show rule name=all dir=in 2>$null | Out-String)
    $fwRules = $fwRaw -split "(?=\r?\nRule Name:)"
    $fwOk = [bool]($fwRules | Where-Object {
      $_ -match "(?im)Enabled:\s*Yes" -and $_ -match "(?im)Action:\s*Allow" -and $_ -match "(?im)LocalPort:\s*.*\b$ListenPort\b"
    } | Select-Object -First 1)
  } catch {}

  $base = "http://${wifiIp}:${ListenPort}"
  return @{
    port         = $ListenPort
    computerName = $env:COMPUTERNAME
    wifiSsid     = $ssid
    wifiIp       = $wifiIp
    ips          = @($orderedIps)
    firewallOk   = $fwOk
    urlDefault   = "$base/simulation.html?mode=new"
    urlNew       = "$base/simulation.html?mode=new"
    urlOld       = "$base/simulation.html?mode=old"
    urlCompare   = "$base/simulation.html?mode=compare"
    urlIndex     = "$base/index.html"
    urlReport    = "$base/brm_report.html"
  }
}

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $Port)
try {
  $listener.Start(128)
} catch {
  Write-Host "Cong $Port dang duoc su dung hoac bi chiem: $($_.Exception.Message)" -ForegroundColor Yellow
  exit 1
}

$shared = [hashtable]::Synchronized(@{
  Port        = $Port
  LanJson     = (Get-LanShareState -ListenPort $Port | ConvertTo-Json -Compress)
  LanAt       = [DateTime]::UtcNow
})

$info = Get-LanShareState -ListenPort $Port
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "  BRM UOT LOCAL WI-FI / LAN WEB SERVER (Port $Port - Multi-thread)" -ForegroundColor Cyan
Write-Host "=================================================================" -ForegroundColor Cyan
Write-Host "  Wi-Fi SSID   : $(if ($info.wifiSsid) { $info.wifiSsid } else { 'Local Network' })"
Write-Host "  May nay      : http://localhost:$Port/simulation.html?mode=new"
Write-Host "  MAC DINH MOI : $($info.urlNew)" -ForegroundColor Green
Write-Host "  So sanh 3D   : $($info.urlCompare)" -ForegroundColor Green
Write-Host "  Trang tong   : $($info.urlIndex)" -ForegroundColor Cyan
Write-Host "  Bao cao A4   : $($info.urlReport)" -ForegroundColor Cyan
if ($info.computerName) { Write-Host "  Ten may      : http://$($info.computerName):$Port/simulation.html?mode=new" }
if (-not $info.firewallOk) {
  Write-Host "  [CANH BAO] Chua thay Firewall Allow cong TCP $Port!" -ForegroundColor Yellow
  Write-Host "  -> Neu may khac cung Wi-Fi khong mo duoc, hay chay file: Mo_Tuong_Lua_WiFi_8080.bat (Quyen Admin)." -ForegroundColor Yellow
} else {
  Write-Host "  [OK] Tuong lua Windows da cho phep cong TCP $Port." -ForegroundColor Green
}
Write-Host "  Giu cua so nay mo de cac may/dien thoai cung Wi-Fi xem duoc (Ctrl+C de dung)."

if ($CopyLink) {
  try { Set-Clipboard -Value $info.urlNew; Write-Host "  Da copy link Local Wi-Fi mac dinh (Xe Moi) vao Clipboard: $($info.urlNew)" -ForegroundColor Cyan } catch {}
}

$pool = [RunspaceFactory]::CreateRunspacePool(1, 16)
$pool.Open()

$handlerScript = {
  param($client, $root, $mime, $shared)
  $client.ReceiveTimeout = 2000
  $client.SendTimeout = 8000
  try {
    $stream = $client.GetStream()
    $reader = New-Object System.IO.StreamReader($stream, [Text.Encoding]::ASCII, $false, 2048, $true)
    $reqLine = $reader.ReadLine()
    if ([string]::IsNullOrWhiteSpace($reqLine)) { return }
    while (($h = $reader.ReadLine()) -ne $null -and $h -ne '') {}
    $parts = $reqLine -split ' '
    $method = if ($parts.Length -ge 1) { $parts[0].ToUpper() } else { 'GET' }
    $rawUrl = if ($parts.Length -ge 2) { $parts[1] } else { '/' }
    $pathOnly = ($rawUrl -split '\?')[0]

    if ($pathOnly -eq '/favicon.ico') {
      $hb = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 204 No Content`r`nConnection: close`r`n`r`n")
      $stream.Write($hb, 0, $hb.Length)
      $stream.Flush()
      return
    }

    if ($pathOnly -eq '/api/lan-info') {
      if (([DateTime]::UtcNow - $shared.LanAt).TotalSeconds -ge 4) {
        $p = [int]$shared.Port
        $upAdapters = @(Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
          $_.Status -eq 'Up' -and $_.InterfaceDescription -notmatch 'Virtual|Loopback|VPN|Hyper-V|Bluetooth'
        })
        $upNames = @($upAdapters | Select-Object -ExpandProperty Name)
        $wifiNames = @($upAdapters | Where-Object { $_.Name -like 'Wi-Fi*' -or $_.InterfaceDescription -match 'Wi-Fi|Wireless|802\.11' } | Select-Object -ExpandProperty Name)
        $allIPv4 = @(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object {
          $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and
          ($upNames.Count -eq 0 -or $upNames -contains $_.InterfaceAlias)
        })
        $wifiIpObj = $allIPv4 | Where-Object { $wifiNames -contains $_.InterfaceAlias } | Select-Object -First 1
        if (-not $wifiIpObj) { $wifiIpObj = $allIPv4 | Where-Object { $_.InterfaceAlias -like 'Wi-Fi*' } | Select-Object -First 1 }
        $orderedIps = @()
        if ($wifiIpObj) { $orderedIps += $wifiIpObj.IPAddress }
        foreach ($item in $allIPv4) { if ($orderedIps -notcontains $item.IPAddress) { $orderedIps += $item.IPAddress } }
        $primaryIp = if ($orderedIps.Count -gt 0) { $orderedIps[0] } else { '127.0.0.1' }
        $wifiIp = if ($wifiIpObj) { $wifiIpObj.IPAddress } else { $primaryIp }
        $ssid = ''
        try { $wlan = (netsh wlan show interfaces 2>$null | Out-String); if ($wlan -match 'SSID\s*:\s*([^\r\n]+)') { $ssid = $Matches[1].Trim() } } catch {}
        $fwOk = $false
        try {
          $fwRaw = (netsh advfirewall firewall show rule name=all dir=in 2>$null | Out-String)
          $fwRules = $fwRaw -split "(?=\r?\nRule Name:)"
          $fwOk = [bool]($fwRules | Where-Object {
            $_ -match "(?im)Enabled:\s*Yes" -and $_ -match "(?im)Action:\s*Allow" -and $_ -match "(?im)LocalPort:\s*.*\b$p\b"
          } | Select-Object -First 1)
        } catch {}
        $base = "http://${wifiIp}:${p}"
        $shared.LanJson = (@{
          port = $p; computerName = $env:COMPUTERNAME; wifiSsid = $ssid; wifiIp = $wifiIp; ips = @($orderedIps)
          firewallOk = $fwOk; urlDefault = "$base/simulation.html?mode=new"
          urlNew = "$base/simulation.html?mode=new"; urlOld = "$base/simulation.html?mode=old"
          urlCompare = "$base/simulation.html?mode=compare"; urlIndex = "$base/index.html"; urlReport = "$base/brm_report.html"
        } | ConvertTo-Json -Compress)
        $shared.LanAt = [DateTime]::UtcNow
      }
      $bytes = [Text.Encoding]::UTF8.GetBytes($shared.LanJson)
      $hdr = "HTTP/1.1 200 OK`r`nContent-Type: application/json; charset=utf-8`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`nCache-Control: no-store`r`n`r`n"
      $hb = [Text.Encoding]::ASCII.GetBytes($hdr)
      $stream.Write($hb, 0, $hb.Length)
      if ($method -eq 'GET' -and $bytes.Length -gt 0) { $stream.Write($bytes, 0, $bytes.Length) }
      $stream.Flush()
      return
    }

    if ($pathOnly -eq '/') {
      $hdr = "HTTP/1.1 302 Found`r`nLocation: /simulation.html?mode=new`r`nContent-Length: 0`r`nConnection: close`r`nCache-Control: no-store`r`n`r`n"
      $hb = [Text.Encoding]::ASCII.GetBytes($hdr)
      $stream.Write($hb, 0, $hb.Length)
      $stream.Flush()
      return
    }

    $rel = [Uri]::UnescapeDataString($pathOnly).TrimStart('/').Replace('/', '\')
    if ([string]::IsNullOrEmpty($rel)) { $rel = 'simulation.html' }
    $full = [IO.Path]::GetFullPath((Join-Path $root $rel))
    $leaf = [IO.Path]::GetFileName($full)
    $safe = $full.StartsWith($root + '\', [StringComparison]::OrdinalIgnoreCase) -and (-not $leaf.StartsWith('~$')) -and (Test-Path $full -PathType Leaf)
    if ($safe -and ($method -eq 'GET' -or $method -eq 'HEAD')) {
      $ext = [IO.Path]::GetExtension($full).ToLower()
      $ct = if ($mime.ContainsKey($ext)) { $mime[$ext] } else { 'application/octet-stream' }
      $bytes = [IO.File]::ReadAllBytes($full)
      $hdr = "HTTP/1.1 200 OK`r`nContent-Type: $ct`r`nContent-Length: $($bytes.Length)`r`nConnection: close`r`nCache-Control: no-cache`r`n`r`n"
      $hb = [Text.Encoding]::ASCII.GetBytes($hdr)
      $stream.Write($hb, 0, $hb.Length)
      if ($method -eq 'GET' -and $bytes.Length -gt 0) { $stream.Write($bytes, 0, $bytes.Length) }
    } else {
      $body = [Text.Encoding]::UTF8.GetBytes("404 Not Found")
      $hdr = "HTTP/1.1 404 Not Found`r`nContent-Type: text/plain; charset=utf-8`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n"
      $hb = [Text.Encoding]::ASCII.GetBytes($hdr)
      $stream.Write($hb, 0, $hb.Length)
      $stream.Write($body, 0, $body.Length)
    }
    $stream.Flush()
  } catch {
    # ignore single client disconnect/timeout
  } finally {
    try { $client.Close() } catch {}
  }
}

$active = [System.Collections.Generic.List[object]]::new()
try {
  while ($true) {
    # Reap completed worker runspaces
    for ($i = $active.Count - 1; $i -ge 0; $i--) {
      if ($active[$i].Async.IsCompleted) {
        try { $active[$i].PS.EndInvoke($active[$i].Async) } catch {}
        $active[$i].PS.Dispose()
        $active.RemoveAt($i)
      }
    }
    if (-not $listener.Pending()) {
      Start-Sleep -Milliseconds 15
      continue
    }
    $client = $listener.AcceptTcpClient()
    $ps = [PowerShell]::Create()
    $ps.RunspacePool = $pool
    [void]$ps.AddScript($handlerScript).AddArgument($client).AddArgument($root).AddArgument($mime).AddArgument($shared)
    $async = $ps.BeginInvoke()
    $active.Add([PSCustomObject]@{ PS = $ps; Async = $async })
  }
} finally {
  foreach ($item in $active) { try { $item.PS.Dispose() } catch {} }
  $pool.Close()
  $pool.Dispose()
  $listener.Stop()
}
