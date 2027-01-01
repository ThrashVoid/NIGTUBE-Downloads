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

. "$PSScriptRoot\song.ps1"
$app = Start-Process $Exe -PassThru
Start-Sleep 15
$before = Seen; "Unlocked: $before"
$session = $manager.GetSessions() | Select-Object -First 1
if (!$session) { throw "SkewPlay has no media controls" }
"Play: $(Wait-For ($session.TryPlayAsync()) ([bool]))"; Start-Sleep 2
$locked = [L]::LockWorkStation(); "Lock: $locked"; Start-Sleep 3
"Desktop for input can be opened: $([L]::OpenInputDesktop(0, $false, 1) -ne [IntPtr]::Zero); lock app: $([bool](Get-Process LockApp, LogonUI -ErrorAction SilentlyContinue))"
$all = @(); foreach ($i in 1..24) { $now = Seen; if ($all[-1] -ne $now) { $all += $now; "$i  $now" }; Start-Sleep -Milliseconds 500 }
# No sound card here, so the song may not run by itself: it is moved on, and the words must follow.
foreach ($at in 31, 46) { $null = Wait-For ($session.TryChangePlaybackPositionAsync([long]$at * 10000000)) ([bool]); Start-Sleep 2; $now = Seen; $all += $now; "At $at s: $now" }
if ($app.HasExited) { throw "SkewPlay closed by itself" }
Stop-Process $app -Force
if ($before -notlike "The song*") { throw "Unlocked, the song's name was not shown" }
if ($locked -and !($all -like "Words number*")) { throw "No words were shown while locked" }
if ($locked -and ($all | Where-Object { $_ -like "Words number*" } | Select-Object -Unique).Count -lt 2) { throw "The words did not follow the song" }
