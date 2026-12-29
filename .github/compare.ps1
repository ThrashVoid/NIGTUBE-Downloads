# Opens each music app fresh and signed out, waits a minute, and adds up what all of its processes use.
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
$ErrorActionPreference = "Continue"
function Tree($root) {
  $all = Get-CimInstance Win32_Process; $ids = @($root); do { $n = $ids.Count; $ids = @($ids + ($all | Where-Object { $ids -contains $_.ParentProcessId -and $ids -notcontains $_.ProcessId } | ForEach-Object { $_.ProcessId })) } while ($ids.Count -gt $n); $ids
}
function Shot($name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds; $p = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  $g = [System.Drawing.Graphics]::FromImage($p); $g.CopyFromScreen(0, 0, 0, 0, $p.Size); $p.Save("$pwd\shot-$name.jpg", [System.Drawing.Imaging.ImageFormat]::Jpeg)
  "PICTURE $name"; [Convert]::ToBase64String([IO.File]::ReadAllBytes("$pwd\shot-$name.jpg")) -split '(.{4000})' | Where-Object { $_ } | ForEach-Object { "P:$_" }
}
function Weigh($name, $names, $start, $turn) {
  Get-Process $names -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep 2
  & $start; Start-Sleep 60
  $ids = @(Get-Process $names -ErrorAction SilentlyContinue | ForEach-Object { Tree $_.Id }) | Sort-Object -Unique
  $a = (Get-Process -Id $ids -ErrorAction SilentlyContinue | Measure-Object CPU -Sum).Sum; Start-Sleep 20
  $b = (Get-Process -Id $ids -ErrorAction SilentlyContinue | Measure-Object CPU -Sum).Sum
  $p = Get-CimInstance Win32_PerfFormattedData_PerfProc_Process | Where-Object { $ids -contains $_.IDProcess }
  "RESULT $name turn=$turn processes=$($ids.Count) private_MB=$([math]::Round(($p | Measure-Object WorkingSetPrivate -Sum).Sum / 1MB, 1)) commit_MB=$([math]::Round(($p | Measure-Object PrivateBytes -Sum).Sum / 1MB, 1)) cpu_s_in_20s=$([math]::Round($b - $a, 2))"
  "NAMES $name " + ((Get-Process -Id $ids -ErrorAction SilentlyContinue | Group-Object Name | ForEach-Object { "$($_.Name) x$($_.Count)" }) -join ", ")
  if ($turn -eq 1) { Shot $name }
  Get-Process $names -ErrorAction SilentlyContinue | Stop-Process -Force
}
function Size($name, $dir) { "SIZE $name $([math]::Round((Get-ChildItem $dir -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum / 1MB, 1)) MB on disk" }
$skew = "$env:LOCALAPPDATA\Programs\SkewPlay"
Start-Process site\download\SkewPlay-Setup.exe /S -Wait; Start-Sleep 3; Get-Process skewplay -ErrorAction SilentlyContinue | Stop-Process -Force
Copy-Item mesa\x64\*.dll $skew; $env:GALLIUM_DRIVER = "llvmpipe"
Size SkewPlay $skew
Invoke-WebRequest https://download.scdn.co/SpotifyFullSetupX64.exe -OutFile spotify.exe
Get-AuthenticodeSignature spotify.exe | Format-List Status, @{ n = "Signer"; e = { $_.SignerCertificate.Subject } }
"SIZE Spotify-installer $([math]::Round((Get-Item spotify.exe).Length / 1MB, 1)) MB"
Start-Process .\spotify.exe "/extract `"$pwd\spotify`"" -Wait; Start-Sleep 5
Size Spotify "$pwd\spotify"; "VERSION Spotify $((Get-Item spotify\Spotify.exe).VersionInfo.ProductVersion)"
"CHROMIUM " + ((Get-ChildItem spotify -Filter libcef.dll -ErrorAction SilentlyContinue).VersionInfo.ProductVersion)
$edge = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
"VERSION Edge $((Get-Item $edge).VersionInfo.ProductVersion)"
winget install --id 9PFHDD62MXS1 --source msstore --accept-package-agreements --accept-source-agreements --silent 2>&1 | Select-Object -Last 4
$apple = Get-AppxPackage *AppleMusic*
foreach ($turn in 1..3) {
  Weigh SkewPlay skewplay { Start-Process "$skew\SkewPlay.exe" } $turn
  Weigh Spotify Spotify { Start-Process "$pwd\spotify\Spotify.exe" } $turn
  Weigh YouTubeMusic msedge { Start-Process $edge "--app=https://music.youtube.com --user-data-dir=$pwd\edge$turn --no-first-run --start-maximized" } $turn
  if ($apple) { Weigh AppleMusic AppleMusic { Start-Process "shell:AppsFolder\$($apple.PackageFamilyName)!App" } $turn }
}
