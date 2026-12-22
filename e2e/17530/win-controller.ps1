# Issue 17530 e2e round 6, Windows controlling side: after a session that ends with Caps Lock on,
# is the NEXT session to the same, not restarted, Mac server affected? Per pair (Input source 1, map mode):
#   A: su3 Return (expect 你), Caps Lock, aaa1 or aaa, then the controller quits with Caps Lock on
#   45 s later, same server process:
#   B: Caps Lock off on the controller. Three probes, each "su3 Return Return"; Zhuyin types 你
#      unless Caps Lock is still on at the Mac, which types su3:
#      1 right after connecting, 2 after a click, 3 after Caps Lock on, a, Caps Lock off
# Two hosts take turns (official 1.5.5 and the nightly), so each one idles long enough to restart
# its server between its pairs.
param([string]$Builds, [string]$Secret, [string]$Out)
$ErrorActionPreference = 'Stop'
$lines = [IO.File]::ReadAllLines($Secret)
$IP = $lines[0]; $KEY = $lines[1]; $PW = $lines[3]
$HostIds = @{ 'r155' = $lines[2]; 'nightly' = $lines[4] }
New-Item -ItemType Directory -Force $Out | Out-Null

function Log([string]$m) {
  $l = "$((Get-Date).ToUniversalTime().ToString('HH:mm:ss.fff')) $m"
  Add-Content -LiteralPath (Join-Path $Out 'timeline.txt') -Value $l
  Write-Host $l
}

Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class E2E {
  [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr extra; }
  [StructLayout(LayoutKind.Sequential)] struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public IntPtr extra; }
  [StructLayout(LayoutKind.Explicit)] struct UNION { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
  [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint type; public UNION u; }
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  delegate bool EnumProc(IntPtr h, IntPtr p);
  [DllImport("user32.dll")] static extern uint SendInput(uint n, INPUT[] inputs, int size);
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern short GetKeyState(int vk);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr p);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);

  public static string Title(IntPtr h) { var sb = new StringBuilder(512); GetWindowText(h, sb, 512); return sb.ToString(); }
  public static IntPtr[] Windows(uint[] pids) {
    var set = new HashSet<uint>(pids);
    var list = new List<IntPtr>();
    EnumWindows((h, p) => {
      uint pid;
      GetWindowThreadProcessId(h, out pid);
      if (set.Contains(pid) && IsWindowVisible(h)) list.Add(h);
      return true;
    }, IntPtr.Zero);
    return list.ToArray();
  }
  public static void Key(ushort scan, bool up) {
    var i = new INPUT[1];
    i[0].type = 1;
    i[0].u.ki.wScan = scan;
    i[0].u.ki.dwFlags = (uint)(0x0008 | (up ? 0x0002 : 0));
    SendInput(1, i, Marshal.SizeOf(typeof(INPUT)));
  }
  public static void Click(int x, int y) {
    SetCursorPos(x, y);
    var i = new INPUT[2];
    i[0].type = 0; i[0].u.mi.dwFlags = 0x0002;
    i[1].type = 0; i[1].u.mi.dwFlags = 0x0004;
    SendInput(2, i, Marshal.SizeOf(typeof(INPUT)));
  }
  public static bool CapsOn() { return (GetKeyState(0x14) & 1) != 0; }
}
'@

$SC = @{ 'a' = 0x1E; 'b' = 0x30; 'c' = 0x2E; 'd' = 0x20; 'e' = 0x12; 's' = 0x1F; 'u' = 0x16
         '1' = 0x02; '2' = 0x03; '3' = 0x04; '4' = 0x05; '8' = 0x09; '-' = 0x0C; '/' = 0x35 }
$RETURN = 0x1C
$CAPS = 0x3A

function Tap([int]$sc) {
  [E2E]::Key($sc, $false); Start-Sleep -Milliseconds 60
  [E2E]::Key($sc, $true); Start-Sleep -Milliseconds 300
}
function Send-Text([string]$s) { foreach ($ch in $s.ToCharArray()) { Tap $SC[[string]$ch] } }
function Toggle-Caps {
  Tap $CAPS; Start-Sleep -Milliseconds 300
  Log "   Caps Lock on the controller: $([E2E]::CapsOn())"
}
function Shot([string]$name) {
  $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object Drawing.Bitmap $b.Width, $b.Height
  $g = [Drawing.Graphics]::FromImage($bmp)
  $g.CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
  $bmp.Save((Join-Path $Out "$name.png"))
  $g.Dispose(); $bmp.Dispose()
}
function Write-Utf8([string]$path, [string]$text) {
  [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding $false))
}
function Stop-RustDesk {
  Get-Process rustdesk -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep 3
}

$root = Join-Path $env:APPDATA 'RustDesk'
function Reset-Config([string]$source) {
  Stop-RustDesk
  Remove-Item -LiteralPath $root -Recurse -Force -ErrorAction SilentlyContinue
  $cfg = Join-Path $root 'config'
  New-Item -ItemType Directory -Force $cfg | Out-Null
  Write-Utf8 (Join-Path $cfg 'RustDesk2.toml') ("[options]`ncustom-rendezvous-server = '${IP}:31116'`nrelay-server = '${IP}:31117'`nkey = '$KEY'`nenable-lan-discovery = 'N'`nenable-check-update = 'N'`n")
  Write-Utf8 (Join-Path $cfg 'RustDesk_default.toml') "[options]`nkeyboard_mode = 'map'`n"
  Write-Utf8 (Join-Path $cfg 'RustDesk_local.toml') "[options]`ninput-source = '$source'`n"
}
function Wait-FirstFrame([int]$seconds) {
  for ($i = 0; $i -lt $seconds; $i++) {
    $hit = Get-ChildItem -LiteralPath $root -Recurse -Filter '*.log' -ErrorAction SilentlyContinue |
      Select-String -SimpleMatch 'Received first video frame' -List
    if ($hit) { return $true }
    Start-Sleep 1
  }
  return $false
}

$script:Center = $null
function Open-Session([string]$hostTag, [string]$variant, [string]$tag) {
  Reset-Config 'Input source 1'
  $exe = Join-Path $Builds "rustdesk-windows-x86_64-$variant\rustdesk.exe"
  Log "== $tag ($variant -> $hostTag): connect"
  Start-Process -FilePath $exe -ArgumentList @('--connect', $HostIds[$hostTag], '--password', $PW) | Out-Null
  $frame = Wait-FirstFrame 90
  Log "   first video frame: $frame"
  Start-Sleep 5
  $pids = @(Get-Process rustdesk -ErrorAction SilentlyContinue | ForEach-Object { [uint32]$_.Id })
  $best = [IntPtr]::Zero; $area = 0; $rect = $null
  foreach ($h in [E2E]::Windows($pids)) {
    $r = New-Object E2E+RECT
    [void][E2E]::GetWindowRect($h, [ref]$r)
    $a = ($r.R - $r.L) * ($r.B - $r.T)
    if ($a -gt $area) { $area = $a; $best = $h; $rect = $r }
  }
  if ($best -eq [IntPtr]::Zero) { throw "no session window" }
  [void][E2E]::SetForegroundWindow($best)
  Start-Sleep 1
  $script:Center = @([int](($rect.L + $rect.R) / 2), [int](($rect.T + $rect.B) / 2))
  [E2E]::Click($script:Center[0], $script:Center[1])
  Start-Sleep 2
  Log "   session window in front: $([E2E]::GetForegroundWindow() -eq $best)"
  return $frame
}
function Close-Session([string]$tag) {
  Start-Sleep 3
  Shot $tag
  Stop-RustDesk
  Copy-Item -LiteralPath (Join-Path $root 'log') -Destination (Join-Path $Out "$tag-log") -Recurse -Force -ErrorAction SilentlyContinue
  Log "== $tag`: closed"
}
function Probe([string]$what) {
  Log "   probe $what`: su3 Return Return"
  Send-Text 'su3'; Tap $RETURN; Tap $RETURN
  Start-Sleep 2
}

function Run-End([string]$hostTag, [string]$variant, [string]$last, [string]$tag) {
  [void](Open-Session $hostTag $variant $tag)
  if ([E2E]::CapsOn()) { Toggle-Caps }
  Probe 'clean start'
  Toggle-Caps
  Log "   $last, then quit with Caps Lock on"
  Send-Text $last
  Close-Session $tag
  Toggle-Caps
}
function Run-Next([string]$hostTag, [string]$variant, [string]$tag) {
  [void](Open-Session $hostTag $variant $tag)
  if ([E2E]::CapsOn()) { Toggle-Caps }
  Log "   Caps Lock on the controller: $([E2E]::CapsOn())"
  Tap $RETURN
  Probe '1 after connecting'
  [E2E]::Click($script:Center[0], $script:Center[1]); Start-Sleep 1
  Probe '2 after a click'
  Toggle-Caps
  Send-Text 'a'
  Toggle-Caps
  Probe '3 after Caps Lock on, a, Caps Lock off'
  Close-Session $tag
}

foreach ($v in 'pr', 'base') {
  $dll = Join-Path $Builds "rustdesk-windows-x86_64-$v\librustdesk.dll"
  Log "build $v`: librustdesk.dll sha256 $((Get-FileHash $dll -Algorithm SHA256).Hash.Substring(0, 16))"
}

# pr = master with #17552, base = the same tree with src/keyboard.rs from before it.
$Pairs = @(
  @('pr', 'aaa1'),
  @('base', 'aaa1'),
  @('base', 'aaa'),
  @('pr', 'aaa')
)
$Idle = 215   # the host restarts 150 s after its last session closed
$lastClose = @{ 'r155' = [DateTime]::MinValue; 'nightly' = [DateTime]::MinValue }
$n = 0
foreach ($p in $Pairs) {
  foreach ($hostTag in 'r155', 'nightly') {
    $n++
    $wait = $Idle - ([DateTime]::UtcNow - $lastClose[$hostTag]).TotalSeconds
    if ($wait -gt 0) { Log "waiting $([int]$wait) s for $hostTag to restart its server"; Start-Sleep ([int]$wait) }
    $name = "$n-$hostTag-$($p[0])-end-$($p[1])"
    try { Run-End $hostTag $p[0] $p[1] "$name-A" } catch { Log "!! $name-A failed: $_" }
    Log "-- 45 s, the host keeps its server running"
    Start-Sleep 45
    try { Run-Next $hostTag $p[0] "$name-B" } catch { Log "!! $name-B failed: $_" }
    $lastClose[$hostTag] = [DateTime]::UtcNow
  }
}
