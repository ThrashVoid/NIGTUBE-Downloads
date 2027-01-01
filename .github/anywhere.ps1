# Lyrics on the desktop and shortcuts in any app, on real Windows. Runs in Windows PowerShell.
param([string]$Exe)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Runtime.WindowsRuntime
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class L { [DllImport("user32.dll")] public static extern bool LockWorkStation(); [DllImport("user32.dll")] public static extern IntPtr OpenInputDesktop(uint f, bool i, uint a); }'
$null = [Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager, Windows.Media.Control, ContentType = WindowsRuntime]
$asTask = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
function Wait-For($op, $type) { $t = $asTask.MakeGenericMethod($type).Invoke($null, @($op)); if (!$t.Wait(5000)) { throw "no answer" }; $t.Result }
$manager = Wait-For ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager]::RequestAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager])
function Seen { foreach ($s in $manager.GetSessions()) { $p = Wait-For ($s.TryGetMediaPropertiesAsync()) ([Windows.Media.Control.GlobalSystemMediaTransportControlsSessionMediaProperties]); return "$($p.Title) | $($p.Artist)" } }

Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class A {
  [StructLayout(LayoutKind.Sequential)] public struct R { public int l, t, r, b; }
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern IntPtr WindowFromPoint(long p);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, UIntPtr x);
  public static void Press(byte k) { foreach (byte b in new byte[]{0x11,0x12,k}) keybd_event(b,0,0,UIntPtr.Zero); System.Threading.Thread.Sleep(60); foreach (byte b in new byte[]{k,0x12,0x11}) keybd_event(b,0,2,UIntPtr.Zero); System.Threading.Thread.Sleep(900); } }'
$null = [A]::SetProcessDPIAware()
. "$PSScriptRoot\song.ps1"
$old = "$data\appearance.json"; $p = if (Test-Path $old) { Get-Content $old -Raw | ConvertFrom-Json } else { New-Object PSObject }
foreach ($k in "desktopLyrics", "hotkeys") { $p | Add-Member -Force NoteProperty $k $true }
[IO.File]::WriteAllText($old, ($p | ConvertTo-Json -Depth 9), $utf8)
[IO.File]::WriteAllText("$data\remote.json", '{"on":true,"phones":[]}', $utf8)
$env:SKEWPLAY_TRACE_FILE = "$pwd\trace.txt"
$app = Start-Process $Exe -PassThru; Start-Sleep 15
[IO.File]::WriteAllText("$dir\other.ps1", 'Add-Type -AssemblyName System.Windows.Forms; $f = New-Object Windows.Forms.Form; $f.Text = "Another app"; $f.WindowState = "Maximized"; $f.BackColor = "White"; $f.TopMost = $true; $f.Add_Shown({ $f.Activate(); $f.TopMost = $false }); [Windows.Forms.Application]::Run($f)')
$form = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "$dir\other.ps1"
Start-Sleep 5
$session = $manager.GetSessions() | Select-Object -First 1
function Visible { $h = [A]::FindWindow("SkewPlayLyrics", [NullString]::Value); ($h -ne [IntPtr]::Zero) -and [A]::IsWindowVisible($h) }
function Go($s) { $null = Wait-For ($session.TryChangePlaybackPositionAsync([long]$s * 10000000)) ([bool]); Start-Sleep -Milliseconds 1200 }
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Picture($name) { $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; [Drawing.Graphics]::FromImage($m).CopyFromScreen(0, 0, 0, 0, $b.Size); $s = New-Object IO.MemoryStream; $m.Save($s, [Drawing.Imaging.ImageFormat]::Jpeg); "PICTURE $name"; $t = [Convert]::ToBase64String($s.ToArray()); for ($i = 0; $i -lt $t.Length; $i += 4000) { "P:" + $t.Substring($i, [Math]::Min(4000, $t.Length - $i)) } }
"Play: $(Wait-For ($session.TryPlayAsync()) ([bool]))"
$bad = @()
Go 31; $v = Visible; Go 32; if (!$v) { "Not at once" }; $v = Visible; "Over another app, at 31 s: $v"; if (!$v) { $bad += "no lyrics on the desktop" }
$h = [A]::FindWindow("SkewPlayLyrics", [NullString]::Value); $r = New-Object A+R; $null = [A]::GetWindowRect($h, [ref]$r); "Where: $($r.l) $($r.t) $($r.r) $($r.b)"
Picture "lyrics"
$x = [int](($r.l + $r.r) / 2); $y = [int](($r.t + $r.b) / 2); $under = [A]::WindowFromPoint(([long]$y -shl 32) -bor [long]$x)
"A click there reaches another window: $($under -ne $h)"; if ($under -eq $h) { $bad += "it takes the clicks" }
[A]::Press(0x4C); Go 34; $v = Visible; "After Ctrl Alt L: $v"; if ($v) { $bad += "Ctrl Alt L did not hide them" }
[A]::Press(0x4C); Go 37; $v = Visible; "After Ctrl Alt L again: $v"; if (!$v) { $bad += "Ctrl Alt L did not bring them back" }
function Card { $h = [A]::FindWindow("SkewPlayCard", [NullString]::Value); ($h -ne [IntPtr]::Zero) -and [A]::IsWindowVisible($h) }
$front = [A]::GetForegroundWindow()
[A]::Press(0x47); $v = Card; "Ctrl Alt G shows the song's card: $v"; if (!$v) { $bad += "no card over another app" }
Picture "card"
$same = [A]::GetForegroundWindow() -eq $front; "The other app keeps the keys: $same"; if (!$same) { $bad += "the card takes the keys" }
[A]::Press(0x47); Start-Sleep 1; $v = Card; "After Ctrl Alt G again: $v"; if ($v) { $bad += "the card stayed" }
[A]::Press(0x4D); Start-Sleep 1; $app.Refresh(); $front = [A]::GetForegroundWindow() -eq $app.MainWindowHandle; "Ctrl Alt M brings SkewPlay up: $front"; if (!$front) { $bad += "Ctrl Alt M did not bring the window up" }
Go 40; $v = Visible; "Over SkewPlay itself: $v"; if ($v) { $bad += "they cover SkewPlay's own window" }
Picture "window"
try { $page = Invoke-WebRequest -UseBasicParsing http://127.0.0.1:47860/ -TimeoutSec 5; "The phone remote's page: $($page.StatusCode), $($page.Content.Length) letters" } catch { $bad += "the phone remote did not answer: $_" }
Select-String -Path trace.txt -Pattern "overlay" -ErrorAction SilentlyContinue | Select-Object -First 5 | ForEach-Object { $_.Line }
$gone = $app.HasExited; Stop-Process $form, $app -Force -ErrorAction SilentlyContinue
if ($gone) { $bad += "SkewPlay closed by itself" }
if ($bad) { throw ($bad -join "; ") }
