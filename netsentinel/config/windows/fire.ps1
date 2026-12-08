param($t)
1..10 | ForEach-Object { cmd /c "echo NSRUN=$t ID=$_" | Out-Null; Start-Sleep 1 }
