# A silent song with its words beside it, queued in SkewPlay at 10 seconds.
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
