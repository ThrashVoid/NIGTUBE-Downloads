# The window on real Windows: it opens as it was left, comes back from the taskbar maximized if it
# was, and goes in and out of full screen without a title bar of an older Windows showing.
param([string]$Exe, [switch]$OnlyWatch)
$ErrorActionPreference = "Stop"
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Collections.Generic; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices; using System.Diagnostics; using System.Threading;
public static class W {
  [StructLayout(LayoutKind.Sequential)] public struct R { public int L, T, Rt, B; public override string ToString() { return L + "," + T + " " + (Rt - L) + "x" + (B - T); } }
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out R r);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string t);
  public static IntPtr Ours() { return FindWindow("Window Class", "SkewPlay"); }
  [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int hh, bool p);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
  [DllImport("user32.dll")] public static extern IntPtr PostMessage(IntPtr h, int m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, int f, IntPtr e);
  public static R Rect(IntPtr h) { R r; GetWindowRect(h, out r); return r; }
  public static bool Caption(IntPtr h) { return (GetWindowLong(h, -16) & 0xC00000) == 0xC00000; }
  // Presses F11 and keeps every picture of the top of the screen that differs from the one before.
  public static List<Bitmap> Watch(int width, int ms, byte key) {
    var seen = new List<Bitmap>(); long last = -1; bool pressed = false; var t = Stopwatch.StartNew();
    while (t.ElapsedMilliseconds < ms) {
      var b = new Bitmap(width, 44, PixelFormat.Format24bppRgb);
      using (var g = Graphics.FromImage(b)) g.CopyFromScreen(0, 0, 0, 0, b.Size);
      long sum = 17; for (int y = 1; y < 44; y += 3) for (int x = 2; x < width; x += 5) sum = sum * 31 + b.GetPixel(x, y).ToArgb();
      if (sum != last) { seen.Add(b); last = sum; }
      if (!pressed && t.ElapsedMilliseconds > 60) { pressed = true; keybd_event(key, 0, 0, IntPtr.Zero); keybd_event(key, 0, 2, IntPtr.Zero); }
    }
    return seen;
  }
}
'@
Add-Type -AssemblyName System.Windows.Forms
$screen = [System.Windows.Forms.Screen]::PrimaryScreen
"Screen $($screen.Bounds.Width)x$($screen.Bounds.Height), without the taskbar $($screen.WorkingArea.Width)x$($screen.WorkingArea.Height)"
$settings = "$env:LOCALAPPDATA\NIGTUBE-Rust\appearance.json"
$bad = @()
function Check($what, $ok, $seen) { "$(if ($ok) { 'ok  ' } else { 'FAIL' }) $what ($seen)"; if (!$ok) { $script:bad += $what } }
function Open {
  $script:app = Start-Process $Exe -PassThru
  foreach ($i in 1..60) { Start-Sleep -Milliseconds 500; if ([W]::Ours() -ne [IntPtr]::Zero -and [W]::IsWindowVisible([W]::Ours())) { break } }
  Start-Sleep 5; $script:h = [W]::Ours()
}
function Leave { Stop-Process $script:app -Force; $script:app.WaitForExit(); Start-Sleep 1 }

Get-Process skewplay -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 1
Remove-Item $settings -ErrorAction SilentlyContinue
if (!$OnlyWatch) {
Open
Check "the first start is maximized" ([W]::IsZoomed($h)) ([W]::Rect($h))
[void][W]::ShowWindow($h, 9); Start-Sleep 1
$r = [W]::Rect($h)
Check "its own size is smaller than the screen" ((!([W]::IsZoomed($h))) -and ($r.Rt - $r.L) -lt $screen.WorkingArea.Width -and $r.B -le $screen.WorkingArea.Bottom) $r
[void][W]::MoveWindow($h, 40, 30, 930, 600, $true); Start-Sleep 7
$kept = [W]::Rect($h).ToString(); Leave
Open
Check "it opens at its own size and place" ((!([W]::IsZoomed($h))) -and [W]::Rect($h).ToString() -eq $kept) "$([W]::Rect($h)), was $kept"
[void][W]::ShowWindow($h, 3); Start-Sleep 7; Leave
Open
Check "it opens maximized" ([W]::IsZoomed($h)) ([W]::Rect($h))
[void][W]::PostMessage($h, 0x112, [IntPtr]0xF020, [IntPtr]::Zero); Start-Sleep 7
Check "it is minimized" ([W]::IsIconic($h)) (Get-Content $settings -Raw).Substring(0, 0)
$again = Start-Process $Exe -PassThru; Start-Sleep 4
Check "starting it again brings it back maximized" ([W]::IsZoomed($h) -and !([W]::IsIconic($h))) ([W]::Rect($h))
if (!$again.HasExited) { "The second copy is still running"; Stop-Process $again -Force }

} else { Open }
# Full screen and back, also after having been minimized, watching the top of the screen.
$all = @()
foreach ($turn in 1..5) {
  [void][W]::SetForegroundWindow($h); Start-Sleep -Milliseconds 400
  $all += , @("in $turn", [W]::Watch($screen.Bounds.Width, 1500, 0x7A))
  $r = [W]::Rect($h)
  Check "full screen $turn covers the screen, without a title bar" ($r.L -eq 0 -and $r.T -eq 0 -and $r.Rt -eq $screen.Bounds.Width -and $r.B -eq $screen.Bounds.Height -and !([W]::Caption($h))) $r
  $all += , @("out $turn", [W]::Watch($screen.Bounds.Width, 1500, 0x7A))
  $top = [W]::Watch($screen.Bounds.Width, 50, 0)[0].GetPixel(500, 10)
  Check "back $turn the title bar can be seen" ($top.R -gt 200 -and $top.G -gt 200 -and $top.B -gt 200) $top
  Check "back $turn it is maximized with its title bar" ([W]::IsZoomed($h) -and [W]::Caption($h)) ([W]::Rect($h))
}
Leave
if (!$OnlyWatch) {
Open
[void][W]::ShowWindow($h, 9); Start-Sleep 1
Check "under maximized it kept its own size" ([W]::Rect($h).ToString() -eq $kept) "$([W]::Rect($h)), was $kept"
Leave
$json = Get-Content $settings -Raw | ConvertFrom-Json
$json.window = @{ left = 5000; top = 4000; right = 5900; bottom = 4600; maximized = $false }
$json | ConvertTo-Json -Depth 9 -Compress | Set-Content $settings -NoNewline
Open
$r = [W]::Rect($h)
Check "from a screen that is gone it comes back into view" ($r.L -ge -16 -and $r.T -ge -16 -and $r.Rt -le $screen.WorkingArea.Right + 16 -and $r.B -le $screen.WorkingArea.Bottom + 16) $r
Leave
}

# One picture of everything that was seen at the top of the screen, for looking at.
$rows = ($all | ForEach-Object { $_[1].Count } | Measure-Object -Sum).Sum
$sheet = New-Object System.Drawing.Bitmap $screen.Bounds.Width, ($rows * 46)
$g = [System.Drawing.Graphics]::FromImage($sheet); $g.Clear([System.Drawing.Color]::Magenta); $y = 0
$n = 0
$old = 0
foreach ($one in $all) { foreach ($b in $one[1]) { foreach ($at in 6, 10, 14) { $c = $b.GetPixel(500, $at); if ($c.B -gt 180 -and $c.B - $c.R -gt 25) { $old++; break } } } }
Check "no title bar of an older Windows" ($old -eq 0) "$old pictures with one"
foreach ($one in $all) { "$($one[0]): $($one[1].Count) pictures, from row $n"; foreach ($b in $one[1]) { $g.DrawImage($b, 0, $y); $y += 46; $n++ } }
$sheet.Save("$pwd\frames.png")
$small = New-Object System.Drawing.Bitmap $sheet, ([int]($sheet.Width)), $sheet.Height
$codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq "image/jpeg"
$set = New-Object System.Drawing.Imaging.EncoderParameters 1
$set.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 55L
$m = New-Object IO.MemoryStream; $small.Save($m, $codec, $set)
"PICTURE"; $text = [Convert]::ToBase64String($m.ToArray()); for ($i = 0; $i -lt $text.Length; $i += 4000) { "P:" + $text.Substring($i, [Math]::Min(4000, $text.Length - $i)) }
if ($bad -and !$OnlyWatch) { throw "Wrong: $($bad -join '; ')" }
