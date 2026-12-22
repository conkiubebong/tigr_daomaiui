$ErrorActionPreference="Continue"
Set-Location $PSScriptRoot\..\..
$log="work\final_matrix.log"; Remove-Item $log -ErrorAction SilentlyContinue
function L($x){ $x | Tee-Object -Append $log | Out-Null }
foreach($n in 8,32,128){ L (.\tests\stress\run.ps1 -Exe work\s6.exe -ArgLine "$n 1000 64" -Runs 20 -TimeoutMs 60000 -Label cmdq) }
foreach($m in "raw","obj","wheel","after"){ foreach($n in 8,32,128){ L (.\tests\stress\run.ps1 -Exe work\s2.exe -ArgLine "$m $n 500" -Runs 20 -TimeoutMs 90000 -Label win32) } }
foreach($c in 8,32,64){ for($r=0;$r -lt 3;$r++){ L ("--- s3 debug-server clients=$c rep=$r"); L (powershell -NoProfile -File tests\stress\s3_clients.ps1 -Clients $c -Seconds 8 -Port (18770+$r)) } }
L "ALL DONE"
