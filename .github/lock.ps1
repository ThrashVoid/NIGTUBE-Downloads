# The words on the lock screen on real Windows: a song of one's own with its words beside it, the
# PC locked, and what Windows is told to show meanwhile. Runs in Windows PowerShell.
param([string]$Exe)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Runtime.WindowsRuntime
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class L { [DllImport("user32.dll")] public static extern bool LockWorkStation(); [DllImport("user32.dll")] public static extern IntPtr OpenInputDesktop(uint f, bool i, uint a); }'
$null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
function Wait-For($op, $type) { $t = $asTask.MakeGenericMethod($type).Invoke($null, @($op)); if (!$t.Wait(5000)) { throw "no answer" }; $t.Result }
$manager = Wait-For ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])
function Seen { foreach ($s in $manager.GetSessions()) { $p = Wait-For ($s.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties]); return "$($p.Title) | $($p.Artist)" } }

Get-Process skewplay -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1
$dir = "$env:USERPROFILE\Music\try"; New-Item -ItemType Directory -Force $dir | Out-Null
$rate = 8000; $n = $rate * 60
$w = New-Object IO.BinaryWriter ([IO.File]::Create("$dir\Song.wav"))
$w.Write([Text.Encoding]::ASCII.GetBytes("RIFF")); $w.Write([int](36 + $n * 2)); $w.Write([Text.Encoding]::ASCII.GetBytes("WAVEfmt ")); $w.Write([int]16); $w.Write([int16]1); $w.Write([int16]1); $w.Write([int]$rate); $w.Write([int]($rate * 2)); $w.Write([int16]2); $w.Write([int16]16); $w.Write([Text.Encoding]::ASCII.GetBytes("data")); $w.Write([int]($n * 2)); $w.Write((New-Object byte[] ($n * 2))); $w.Close()
(1..19 | ForEach-Object { "[00:{0:00}.00]Words number {1}" -f ($_ * 3), $_ }) -join "`n" | Set-Content "$dir\Song.lrc" -Encoding ASCII
$data = "$env:LOCALAPPDATA\NIGTUBE-Rust"; New-Item -ItemType Directory -Force $data | Out-Null
$id = "file:$dir\Song.wav"
$utf8 = New-Object Text.UTF8Encoding $false
[IO.File]::WriteAllText("$data\queue.json", (@{ tracks = @(@{ id = $id; title = "The song"; artist = "Someone"; image = ""; album = ""; seconds = 60 }); cursor = 0; shuffle = $false; repeat = "Off"; history = @(); bag = @() } | ConvertTo-Json -Depth 5), $utf8)
[IO.File]::WriteAllText("$data\last-played.json", (@{ id = $id; position = 10.0; duration = 60.0 } | ConvertTo-Json), $utf8)
$app = Start-Process $Exe -PassThru
Start-Sleep 15
$before = Seen; "Unlocked: $before"
$session = $manager.GetSessions() | Select-Object -First 1
if (!$session) { throw "SkewPlay has no media controls" }
"Play: $(Wait-For ($session.TryPlayAsync()) ([bool]))"; Start-Sleep 2
$locked = [L]::LockWorkStation(); "Lock: $locked"; Start-Sleep 3
"Desktop for input can be opened: $([L]::OpenInputDesktop(0, $false, 1) -ne [IntPtr]::Zero); lock app: $([bool](Get-Process LockApp, LogonUI -ErrorAction SilentlyContinue))"
$all = @(); foreach ($i in 1..24) { $now = Seen; if ($all[-1] -ne $now) { $all += $now; "$i  $now" }; Start-Sleep -Milliseconds 500 }
if ($app.HasExited) { throw "SkewPlay closed by itself" }
Stop-Process $app -Force
if ($before -notlike "The song*") { throw "Unlocked, the song's name was not shown" }
if ($locked -and !($all -like "Words number*")) { throw "No words were shown while locked" }
