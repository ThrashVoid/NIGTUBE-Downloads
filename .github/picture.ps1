# What Windows' own lock screen does when its picture changes while the PC is locked. Windows PowerShell.
$ErrorActionPreference = "Continue"
$dir = "C:\pic"; New-Item $dir -ItemType Directory -Force | Out-Null
icacls $dir /grant "*S-1-1-0:(OI)(CI)F" | Out-Null
Add-Type -AssemblyName System.Drawing, System.Runtime.WindowsRuntime
"Windows $([Environment]::OSVersion.Version), $(Get-ItemPropertyValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' DisplayVersion), session $((Get-Process -Id $PID).SessionId), $env:USERNAME"
Invoke-WebRequest https://live.sysinternals.com/PsExec64.exe -OutFile $dir\psexec.exe -UseBasicParsing
foreach ($i in 0..9) {
  $b = New-Object Drawing.Bitmap 1920, 1080; $g = [Drawing.Graphics]::FromImage($b)
  $g.Clear([Drawing.Color]::FromArgb(255, (40 + 20 * $i), (200 - 20 * $i), (($i * 90) % 256)))
  $g.DrawString("$i", (New-Object Drawing.Font 'Arial', 400), [Drawing.Brushes]::White, 700, 250); $g.Dispose()
  $b.Save("$dir\$i.jpg", [Drawing.Imaging.ImageFormat]::Jpeg); $b.Dispose()
}
@'
param($where)
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
$until = (Get-Date).AddSeconds(42); $n = 0
"started in $((Get-Process -Id $PID).SessionId) $(Get-Date -f HH:mm:ss.fff)" | Out-File C:\pic\cam-$where.log
while ((Get-Date) -lt $until) {
  $s = [Windows.Forms.Screen]::PrimaryScreen.Bounds
  $b = New-Object Drawing.Bitmap $s.Width, $s.Height; $g = [Drawing.Graphics]::FromImage($b)
  try { $g.CopyFromScreen(0, 0, 0, 0, $b.Size) } catch { "$_" | Out-File C:\pic\cam-$where.log -Append }
  $p = $b.GetPixel(20, [int]($s.Height / 2))
  "$(Get-Date -f HH:mm:ss.fff) $($p.R) $($p.G) $($p.B)" | Out-File C:\pic\cam-$where.log -Append
  if ($n % 9 -eq 0) { $t = New-Object Drawing.Bitmap $b, 480, 360; $t.Save("C:\pic\shot-$where-$('{0:d3}' -f $n).jpg", [Drawing.Imaging.ImageFormat]::Jpeg); $t.Dispose() }
  $g.Dispose(); $b.Dispose(); $n++; Start-Sleep -Milliseconds 120
}
'@ | Out-File $dir\cam.ps1 -Encoding utf8
$null = [Windows.System.UserProfile.LockScreen, Windows.System.UserProfile, ContentType = WindowsRuntime]
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
$m = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 }
$op = $m | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
$act = $m | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' } | Select-Object -First 1
function Put($path) {
  $w = [Diagnostics.Stopwatch]::StartNew()
  $t = $op.MakeGenericMethod([Windows.Storage.StorageFile]).Invoke($null, @([Windows.Storage.StorageFile]::GetFileFromPathAsync($path))); $null = $t.Wait(5000)
  $a = $act.Invoke($null, @([Windows.System.UserProfile.LockScreen]::SetImageFileAsync($t.Result)))
  $ok = $false; try { $ok = $a.Wait(8000) } catch { "failed: $($_.Exception.InnerException.InnerException)" }
  "$(Get-Date -f HH:mm:ss.fff) put $(Split-Path $path -Leaf): $ok in $($w.ElapsedMilliseconds) ms, now $([Windows.System.UserProfile.LockScreen]::OriginalImageFile)"
}
Put "$dir\0.jpg"
Add-Type -TypeDefinition 'using System.Runtime.InteropServices; public static class L { [DllImport("user32.dll")] public static extern bool LockWorkStation(); }'
"lock: $([L]::LockWorkStation()) $(Get-Date -f HH:mm:ss.fff)"
Start-Sleep 2
$sid = (Get-Process -Id $PID).SessionId
foreach ($where in @('-x', 'secure'), @('', 'default')) {
  Start-Process $dir\psexec.exe -ArgumentList "-accepteula -nobanner -s $($where[0]) -i $sid -d powershell.exe -WindowStyle Hidden -NoProfile -ExecutionPolicy Bypass -File C:\pic\cam.ps1 $($where[1])" -Wait -RedirectStandardError $dir\ps.log -NoNewWindow
}
Start-Sleep 10
foreach ($i in 1..4) { Put "$dir\$i.jpg"; Start-Sleep 4 }
function Load { foreach ($p in Get-Process) { try { "$($p.Name)#$($p.Id)=$([int]$p.TotalProcessorTime.TotalMilliseconds)" } catch {} } }
$was = @{}; Load | ForEach-Object { $k, $v = $_ -split '='; $was[$k] = [int]$v }
$w = [Diagnostics.Stopwatch]::StartNew(); $n = 0
while ($w.ElapsedMilliseconds -lt 10000) { $null = Put "$dir\$($n % 10).jpg"; $n++ }
"as fast as it goes: $n pictures in $($w.ElapsedMilliseconds) ms"
Load | ForEach-Object { $k, $v = $_ -split '='; if ([int]$v - $was[$k] -gt 200) { "  $k used $([int]$v - $was[$k]) ms" } }
Put "$dir\5.jpg"
Get-ChildItem C:\ProgramData\Microsoft\Windows\SystemData -Recurse -Force -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum | ForEach-Object { "kept by Windows: $($_.Count) files, $($_.Sum) bytes" }
Start-Sleep 8
Get-Process LockApp, LogonUI -ErrorAction SilentlyContinue | Format-Table Name, Id, SessionId, CPU
foreach ($where in 'secure', 'default') { "--- $where"; $last = ''; Get-Content $dir\cam-$where.log | ForEach-Object { $now = ($_ -split ' ', 2)[1]; if ($now -ne $last) { $_; $last = $now } } | Select-Object -First 140 }
Get-ChildItem $dir\shot-*.jpg | Select-Object -First 60 | ForEach-Object {
  "PICTURE $($_.BaseName)"; $t = [Convert]::ToBase64String([IO.File]::ReadAllBytes($_.FullName)); for ($k = 0; $k -lt $t.Length; $k += 4000) { "P:" + $t.Substring($k, [Math]::Min(4000, $t.Length - $k)) }
}
