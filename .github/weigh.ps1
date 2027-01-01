# What SkewPlay uses while it is open, plays, shows lyrics, is minimized, covered by another
# window, and behind the lock screen: the version people have now against the one in this branch.
# The machine has no graphics card, so drawing counts as processor time here.
. "$PSScriptRoot\song.ps1"
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class K {
  [DllImport("user32.dll")] static extern void keybd_event(byte k, byte s, uint f, UIntPtr x);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool LockWorkStation();
  public static void Press(params byte[] all) { foreach (byte b in all) keybd_event(b,0,0,UIntPtr.Zero); System.Threading.Thread.Sleep(60); Array.Reverse(all); foreach (byte b in all) keybd_event(b,0,2,UIntPtr.Zero); System.Threading.Thread.Sleep(600); } }'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Picture($name) { $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object Drawing.Bitmap $b.Width, $b.Height; [Drawing.Graphics]::FromImage($m).CopyFromScreen(0, 0, 0, 0, $b.Size); $s = New-Object IO.MemoryStream; $m.Save($s, [Drawing.Imaging.ImageFormat]::Jpeg); "PICTURE $name"; $t = [Convert]::ToBase64String($s.ToArray()); for ($i = 0; $i -lt $t.Length; $i += 4000) { "P:" + $t.Substring($i, [Math]::Min(4000, $t.Length - $i)) } }
$keep = Get-Content "$data\queue.json" -Raw; $last = Get-Content "$data\last-played.json" -Raw
function Weigh($what) {
  Start-Sleep 5; $app.Refresh(); $a = $app.TotalProcessorTime.TotalSeconds; Start-Sleep 12; $app.Refresh(); $b = $app.TotalProcessorTime.TotalSeconds
  $p = Get-CimInstance Win32_PerfFormattedData_PerfProc_Process | Where-Object { $_.IDProcess -eq $app.Id }
  "RESULT $version {0,-10} {1,6:0.0} % of one core  {2,6:0.0} MB private" -f $what, (($b - $a) / 12 * 100), ($p.WorkingSetPrivate / 1MB)
}
foreach ($version in "before", "after") {
  Get-Process skewplay -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2
  [IO.File]::WriteAllText("$data\queue.json", $keep, $utf8); [IO.File]::WriteAllText("$data\last-played.json", $last, $utf8)
  $setup = if ($version -eq "before") { ".\before.exe" } else { "site\download\SkewPlay-Setup.exe" }
  $s1 = Start-Process $setup /S -PassThru; $null = $s1.WaitForExit(120000); Start-Sleep 4; Get-Process skewplay -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1
  $home1 = "$env:LOCALAPPDATA\Programs\SkewPlay"; Copy-Item mesa\x64\*.dll $home1; $env:GALLIUM_DRIVER = "llvmpipe"
  $app = Start-Process "$home1\SkewPlay.exe" -PassThru; Start-Sleep 20; $app.Refresh(); $null = [K]::SetForegroundWindow($app.MainWindowHandle)
  Weigh "open"
  [K]::Press(0x20); Start-Sleep 2; Weigh "playing"; Picture "$version-playing"
  [K]::Press(0x11, 0x4C); Start-Sleep 2; Weigh "lyrics"; Picture "$version-lyrics"
  $form = Start-Process powershell -PassThru -WindowStyle Hidden -ArgumentList '-NoProfile', '-Command', 'Add-Type -AssemblyName System.Windows.Forms; $f = New-Object Windows.Forms.Form; $f.WindowState = ''Maximized''; $f.TopMost = $true; $f.Add_Shown({ $f.Activate() }); [Windows.Forms.Application]::Run($f)'
  Start-Sleep 6; Weigh "covered"; $form | Stop-Process; Start-Sleep 1
  $null = [K]::ShowWindow($app.MainWindowHandle, 6); Weigh "minimized"
  $null = [K]::ShowWindow($app.MainWindowHandle, 9); Start-Sleep 2
}
