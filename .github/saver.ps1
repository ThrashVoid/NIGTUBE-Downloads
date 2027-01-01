# Full-screen lyrics while the PC rests: SkewPlay as the screen saver, and its shortcut that locks.
param([string]$Exe, [switch]$Lock)
. "$PSScriptRoot\song.ps1"
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class S {
  [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, UIntPtr x);
  [DllImport("user32.dll")] static extern void mouse_event(uint f, int x, int y, uint d, UIntPtr i);
  [DllImport("user32.dll")] static extern bool SystemParametersInfo(uint a, uint b, out bool c, uint d);
  public static bool Running() { bool on; SystemParametersInfo(0x72, 0, out on, 0); return on; }
  public static void Move() { for (int i = 0; i < 6; i++) { mouse_event(1, 25, 15, 0, UIntPtr.Zero); System.Threading.Thread.Sleep(120); } }
  public static void Press(byte k) { foreach (byte b in new byte[]{0x11,0x12,k}) keybd_event(b,0,0,UIntPtr.Zero); System.Threading.Thread.Sleep(60); foreach (byte b in new byte[]{k,0x12,0x11}) keybd_event(b,0,2,UIntPtr.Zero); } }'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Picture($name) { $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; try { [Drawing.Graphics]::FromImage($m).CopyFromScreen(0, 0, 0, 0, $b.Size) } catch { "No picture of ${name}: $_"; return }; $s = New-Object IO.MemoryStream; $m.Save($s, [Drawing.Imaging.ImageFormat]::Jpeg); "PICTURE $name"; $t = [Convert]::ToBase64String($s.ToArray()); for ($i = 0; $i -lt $t.Length; $i += 4000) { "P:" + $t.Substring($i, [Math]::Min(4000, $t.Length - $i)) } }
$old = "$data\appearance.json"; $p = if (Test-Path $old) { Get-Content $old -Raw | ConvertFrom-Json } else { New-Object PSObject }
$p | Add-Member -Force NoteProperty hotkeys $true; [IO.File]::WriteAllText($old, ($p | ConvertTo-Json -Depth 9), $utf8)
$env:SKEWPLAY_TRACE_FILE = "$pwd\saver-trace.txt"
$bad = @()
$app = Start-Process $Exe -PassThru; Start-Sleep 15
"What it wrote down: $(Get-Content "$data\now.json" -Raw)"
$rest = Start-Process $Exe -ArgumentList "/s" -PassThru; Start-Sleep 10; $rest.Refresh()
"Shown as a screen saver: $(!$rest.HasExited), memory $([int]($rest.PrivateMemorySize64 / 1MB)) MB"; if ($rest.HasExited) { $bad += "the lyrics closed by themselves" }
Picture "saver"
[S]::Move(); Start-Sleep 2; "Ends at a move of the mouse: $($rest.HasExited)"; if (!$rest.HasExited) { $bad += "a move of the mouse did not end it"; $rest | Stop-Process -Force }
if ($app.HasExited) { $bad += "the player closed" }
if ($Lock) {
[S]::Press(0x4F)
$came = $false; foreach ($i in 1..20) { Start-Sleep -Milliseconds 400; if ([S]::Running()) { $came = $true; break } }
"Ctrl Alt O starts it through Windows: $came"; if (!$came) { $bad += "Windows did not start it" }
Start-Sleep 6; "SkewPlay runs $(@(Get-Process skewplay).Count) times"; Picture "saver-locked"
Get-Content "$pwd\saver-trace.txt" -ErrorAction SilentlyContinue | Select-String "lock|overlay|hotkey" | Select-Object -First 10
"Registry: " + ((Get-ItemProperty "HKCU:\Control Panel\Desktop").'SCRNSAVE.EXE')
}
Get-Process skewplay -ErrorAction SilentlyContinue | Stop-Process -Force
if ($bad) { throw ($bad -join "; ") }
