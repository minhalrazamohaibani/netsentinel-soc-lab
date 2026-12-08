$last = ""
while ($true) {
  try {
    $r = Invoke-WebRequest -UseBasicParsing -Uri ("http://10.10.1.10:8000/trigger.txt?x=" + (Get-Random)) -TimeoutSec 5
    $c = $r.Content
    if ($c -is [byte[]]) { $c = [System.Text.Encoding]::ASCII.GetString($c) }
    $t = $c.Trim()
    if ($t -ne "" -and $t -ne $last) {
      $last = $t
      $tag = ($t -split ' ')[0]
      Write-Host ("running " + $tag)
      & C:\f.ps1 $tag
    }
  } catch { }
  Start-Sleep -Milliseconds 700
}
