# s3_clients.ps1: start s3.exe (debug-server host) and hit it from many concurrent TCP clients.
param([int]$Clients=32,[int]$Seconds=8,[int]$Port=18765,[string]$Token="tok")
$exe=(Resolve-Path "$PSScriptRoot\..\..\work\s3.exe").Path
$psi=New-Object System.Diagnostics.ProcessStartInfo; $psi.FileName=$exe; $psi.Arguments="$Port $Token $Seconds"
$psi.RedirectStandardOutput=$true; $psi.RedirectStandardError=$true; $psi.UseShellExecute=$false; $psi.CreateNoWindow=$true
$p=[System.Diagnostics.Process]::Start($psi); $so=$p.StandardOutput.ReadToEndAsync(); $se=$p.StandardError.ReadToEndAsync()
Start-Sleep -Milliseconds 700
$work={
  param($Port,$Token,$Seconds,$id)
  $stat=@{ok=0;http_other=0;fail=0;slow=0;kinds=0}
  $end=(Get-Date).AddSeconds($Seconds-1.5)
  $rnd=New-Object System.Random($id)
  while((Get-Date) -lt $end){
    $k=$rnd.Next(0,9); $stat.kinds++
    try{
      $c=New-Object System.Net.Sockets.TcpClient; $c.ReceiveTimeout=3000; $c.SendTimeout=3000
      $c.Connect("127.0.0.1",$Port); $s=$c.GetStream()
      $hh="127.0.0.1:$Port"; $auth="Authorization: Bearer $Token`r`n"
      switch($k){
        0{$req="GET /health HTTP/1.1`r`nHost: $hh`r`n$auth`r`n"}
        1{$req="GET /snapshot HTTP/1.1`r`nHost: $hh`r`n$auth`r`n"}
        2{$req="GET /accessibility-tree HTTP/1.1`r`nHost: $hh`r`n$auth`r`n"}
        3{$req="GET /screenshot?x=0&y=0&w=64&h=64 HTTP/1.1`r`nHost: $hh`r`n$auth`r`n"}
        4{$b="act$id"; $req="POST /action HTTP/1.1`r`nHost: $hh`r`n${auth}Content-Length: $($b.Length)`r`n`r`n$b"}
        5{$req="GET /snapshot HTTP/1.1`r`nHost: evil.example`r`n$auth`r`n"}
        6{$req="GARBAGE`0`0`r`n`r`n"}
        7{$req=("A"*9000)}            # oversize head
        8{$req="GET /snapshot HTTP/1.1`r`nHost: $hh`r`n"; $stat.slow++}   # incomplete head: never finishes
      }
      $bytes=[Text.Encoding]::ASCII.GetBytes($req); $s.Write($bytes,0,$bytes.Length)
      $buf=New-Object byte[] 65536; $tot=0; $first=""
      while($true){ try{$n=$s.Read($buf,0,$buf.Length)}catch{break}; if($n -le 0){break}; if($tot -eq 0){$first=[Text.Encoding]::ASCII.GetString($buf,0,[Math]::Min(12,$n))}; $tot+=$n }
      if($first -like "HTTP/1.1 2*"){$stat.ok++}elseif($first -ne ""){$stat.http_other++}else{ if($k -ge 6){$stat.http_other++}else{$stat.fail++} }
      $c.Close()
    }catch{ $stat.fail++ }
  }
  $stat
}
$pool=[runspacefactory]::CreateRunspacePool(1,$Clients); $pool.Open(); $jobs=@()
for($i=0;$i -lt $Clients;$i++){ $ps=[powershell]::Create(); $ps.RunspacePool=$pool; [void]$ps.AddScript($work).AddArgument($Port).AddArgument($Token).AddArgument($Seconds).AddArgument($i); $jobs+=[pscustomobject]@{ps=$ps;h=$ps.BeginInvoke()} }
$tot=@{ok=0;http_other=0;fail=0;slow=0;kinds=0}
foreach($j in $jobs){ $r=$j.ps.EndInvoke($j.h); foreach($k in $tot.Keys.Clone()){ $tot[$k]+=$r[0][$k] } }
$pool.Close()
$hang=$false; if(-not $p.WaitForExit(($Seconds+15)*1000)){ $p.Kill(); $hang=$true }
"clients=$Clients ok=$($tot.ok) http_other(4xx/garbage-closed)=$($tot.http_other) fail(no reply)=$($tot.fail) slowloris_sent=$($tot.slow) requests=$($tot.kinds)"
"host exit=0x{0:X} hang={1} stdout=[{2}] stderr=[{3}]" -f $(if($hang){-1}else{$p.ExitCode}),$hang,($so.Result.Trim() -replace "`r?`n"," | "),$se.Result.Trim()

