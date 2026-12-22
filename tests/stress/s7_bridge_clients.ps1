# s7_bridge_clients.ps1: a stalled (slowloris) client vs a legitimate one on the single-client WebSocket bridge.
$exe=(Resolve-Path "$PSScriptRoot\..\..\work\s7.exe").Path
$psi=New-Object System.Diagnostics.ProcessStartInfo; $psi.FileName=$exe; $psi.RedirectStandardOutput=$true; $psi.UseShellExecute=$false; $psi.CreateNoWindow=$true
$p=[System.Diagnostics.Process]::Start($psi); Start-Sleep -Milliseconds 700
$slow=New-Object System.Net.Sockets.TcpClient; $slow.Connect("127.0.0.1",18790)
$b=[Text.Encoding]::ASCII.GetBytes("GET /debug?token=tok HTTP/1.1`r`nHost: 127.0.0.1:18790`r`n"); $slow.GetStream().Write($b,0,$b.Length)   # never finishes the head
Start-Sleep -Milliseconds 500
$sw=[Diagnostics.Stopwatch]::StartNew()
$ok=New-Object System.Net.Sockets.TcpClient; $ok.Connect("127.0.0.1",18790); $ok.ReceiveTimeout=30000
$s=$ok.GetStream(); $key=[Convert]::ToBase64String((1..16|%{[byte]$_}))
$req="GET /debug?token=tok HTTP/1.1`r`nHost: 127.0.0.1:18790`r`nUpgrade: websocket`r`nConnection: Upgrade`r`nSec-WebSocket-Version: 13`r`nSec-WebSocket-Key: $key`r`nOrigin: http://localhost:3000`r`n`r`n"
$b=[Text.Encoding]::ASCII.GetBytes($req); $s.Write($b,0,$b.Length)
$buf=New-Object byte[] 512; $n=$s.Read($buf,0,512); $sw.Stop()
"legit client handshake reply after {0} ms: [{1}]" -f $sw.ElapsedMilliseconds,([Text.Encoding]::ASCII.GetString($buf,0,[Math]::Max(0,[Math]::Min(24,$n))) -replace "`r`n"," ")
$s.Close(); $ok.Close(); $slow.Close()
# unblock remaining serve_once calls so the host can finish
for($i=0;$i -lt 4;$i++){ try{ $c=New-Object System.Net.Sockets.TcpClient; $c.Connect("127.0.0.1",18790); $c.Close() }catch{}; Start-Sleep -Milliseconds 300 }
if(-not $p.WaitForExit(20000)){ $p.Kill(); "host had to be killed (still blocked)" }
$p.StandardOutput.ReadToEnd()
