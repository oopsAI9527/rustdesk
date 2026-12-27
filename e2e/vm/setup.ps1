param([string]$drive)
$ErrorActionPreference = 'Continue'; $ProgressPreference = 'SilentlyContinue'; $H = 'http://10.0.2.2:8000'
[Net.ServicePointManager]::SecurityProtocol = 'Tls12'
New-Item -ItemType Directory -Force C:\w, C:\res | Out-Null; Start-Transcript C:\res\setup.log | Out-Null
function Put($name, $file) { Copy-Item $file C:\res\put.tmp -Force; try { Invoke-WebRequest -UseBasicParsing -Method Put -InFile C:\res\put.tmp "$H/up/$name" -TimeoutSec 120 | Out-Null } catch { "put: $_" } }
function Say($t) { try { Invoke-WebRequest -UseBasicParsing "$H/say/$t" -TimeoutSec 20 | Out-Null } catch { "say: $_" } }
for ($i = 0; $i -lt 100; $i++) { try { Invoke-WebRequest -UseBasicParsing "$H/say/logon" -TimeoutSec 5 | Out-Null; break } catch { Start-Sleep 3 } }
Add-MpPreference -ExclusionPath C:\w, 'C:\Program Files\RustDesk' -ErrorAction SilentlyContinue
Stop-Service wuauserv -ErrorAction SilentlyContinue
Copy-Item "$drive\*" C:\w -Recurse -Force; Get-ChildItem C:\w -Recurse -File | ForEach-Object { $_.IsReadOnly = $false }
Set-Location C:\w
Start-Process C:\w\vc_redist.x64.exe '/install /quiet /norestart' -Wait
Start-Process C:\w\python.exe.setup.exe '/quiet InstallAllUsers=1 PrependPath=1 Include_test=0' -Wait
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
python -m pip install --disable-pip-version-check -q psutil==7.1.3 grpcio-tools==1.76.0 protobuf==6.33.0 zstandard pillow pynacl 2>&1 | Out-String
python -m grpc_tools.protoc -Iprotos --python_out=e2e/t protos/message.proto
if (Test-Path C:\w\native.zip) { Expand-Archive C:\w\native.zip C:\w\native -Force }
Say 'tools-ready'
if (Test-Path C:\w\native-master.zip) {
  foreach ($b in 'master', 'term') { Expand-Archive "C:\w\native-$b.zip" "C:\w\native-$b" -Force }
  powershell -NoProfile -ExecutionPolicy Bypass -File C:\w\e2e\t\ab.ps1 *> C:\res\console-ab.log
  Put 'console-ab.log' C:\res\console-ab.log; Say 'done'; exit
}
foreach ($part in 'portable', 'term') {
  Get-Process rustdesk -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2
  Remove-Item C:\w\out -Recurse -Force -ErrorAction SilentlyContinue
  powershell -NoProfile -ExecutionPolicy Bypass -File C:\w\e2e\t\win.ps1 -Part $part *> "C:\res\console-$part.log"
  Put "console-$part.log" "C:\res\console-$part.log"
  Compress-Archive C:\w\out\* "C:\res\$part.zip" -Force; Put "$part.zip" "C:\res\$part.zip"; Say "$part-finished"
}
Stop-Transcript | Out-Null; Put 'setup.log' C:\res\setup.log; Say 'done'
