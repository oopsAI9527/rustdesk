param()
$ErrorActionPreference = 'Stop'; $ProgressPreference = 'SilentlyContinue'
$out = "$PWD\out"; New-Item -ItemType Directory -Force $out | Out-Null; $env:OUT = $out
$sysRoot = 'C:\Windows\ServiceProfiles\LocalService\AppData\Roaming\RustDesk'
$env:RD_PW = 'Rd' + [guid]::NewGuid().ToString('N').Substring(0, 16)
Write-Output "::add-mask::$env:RD_PW"
$utf8 = New-Object System.Text.UTF8Encoding($false)
function Configure([string]$approve, [string]$twofa) {
  foreach ($cfg in "$sysRoot\config", "$env:APPDATA\RustDesk\config") {
    New-Item -ItemType Directory -Force $cfg | Out-Null
    [IO.File]::WriteAllText("$cfg\RustDesk.toml", "password = '$env:RD_PW'`n", $utf8)
    $o = "[options]`ndirect-server = 'Y'`ncustom-rendezvous-server = '127.0.0.1'`nverification-method = 'use-permanent-password'`napprove-mode = '$approve'`nenable-lan-discovery = 'N'`n"
    if ($twofa) { $o += "2fa = '$twofa'`n" }
    [IO.File]::WriteAllText("$cfg\RustDesk2.toml", $o, $utf8)
  }
}
function WaitPort { $d = (Get-Date).AddSeconds(120); while ((Get-Date) -lt $d -and -not (Get-NetTCPConnection -LocalPort 21118 -State Listen -ErrorAction SilentlyContinue)) { Start-Sleep 1 }; Start-Sleep 5 }
function Reconfigure([string]$approve, [string]$twofa) {
  Stop-Service RustDesk; Get-Process rustdesk -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2
  Configure $approve $twofa; Start-Service RustDesk; WaitPort
}
Configure 'password' ''
$ErrorActionPreference = 'Continue'
for ($i = 1; $i -le 4; $i++) {
  foreach ($b in 'master', 'term') {
    Get-Process rustdesk -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 3
    Start-Process "$PWD\native-$b\rustdesk.exe" -ArgumentList '--server'; WaitPort
    "=== round $i, $b, librustdesk $((Get-FileHash "$PWD\native-$b\librustdesk.dll").Hash.Substring(0,12))"
    python e2e\t\cases.py "startup(10)" "wedge('leave')" 2>&1
  }
}
exit 0
