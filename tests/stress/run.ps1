# run.ps1 -Exe x.exe -Args "a b" -Runs 20 -TimeoutMs 30000 : runs repeatedly, summarises exit codes/hangs/outputs.
param([string]$Exe,[string]$ArgLine="",[int]$Runs=20,[int]$TimeoutMs=30000,[string]$Label="")
$codes=@{}; $outs=@{}; $hang=0
for($r=0;$r -lt $Runs;$r++){
  $psi=New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName=(Resolve-Path $Exe).Path; $psi.Arguments=$ArgLine
  $psi.RedirectStandardOutput=$true; $psi.RedirectStandardError=$true; $psi.UseShellExecute=$false; $psi.CreateNoWindow=$true
  $p=[System.Diagnostics.Process]::Start($psi)
  $so=$p.StandardOutput.ReadToEndAsync(); $se=$p.StandardError.ReadToEndAsync()
  if(-not $p.WaitForExit($TimeoutMs)){ $p.Kill(); $p.WaitForExit(); $hang++; $k="TIMEOUT" } else { $k=('0x{0:X}' -f $p.ExitCode) }
  $codes[$k]++
  $o=(($so.Result+$se.Result).Trim() -replace '\d+ frames|frames=\d+','frames=N')
  if($o.Length -gt 160){$o=$o.Substring(0,160)}
  $outs["[$k] $o"]++
}
"== $Label $Exe $ArgLine runs=$Runs"
($codes.GetEnumerator()|sort Name|%{"  exit $($_.Name) x$($_.Value)"})
($outs.GetEnumerator()|sort Name|%{"  out $($_.Name) x$($_.Value)"})
