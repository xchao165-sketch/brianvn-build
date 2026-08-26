$ErrorActionPreference = "Stop"
$token = [IO.File]::ReadAllText((Join-Path $env:TEMP "brianvn_gh_token.txt")).Trim()
$headers = @{ Authorization = "token $token"; "User-Agent" = "brianvn-recovery"; Accept = "application/vnd.github+json" }

$repoName = "brianvn"
$created = $false
foreach ($name in @("brianvn", "brianvn-app", "brianvn-source")) {
    $body = @{ name = $name; private = $true; auto_init = $false; description = "BRIAN VN iOS app source" } | ConvertTo-Json
    try {
        $repo = Invoke-RestMethod -Uri "https://api.github.com/user/repos" -Method Post -Headers $headers -Body $body -ContentType "application/json" -TimeoutSec 30
        Write-Output ("CREATED=" + $repo.full_name)
        $repoName = $name
        $created = $true
        break
    } catch {
        $code = $_.Exception.Response.StatusCode.value__
        if ($code -eq 422) { Write-Output ("NAME_TAKEN=" + $name); continue }
        Write-Output ("CREATE_FAIL=" + $_.Exception.Message)
        exit 1
    }
}
if (-not $created) { Write-Output "NO_REPO_NAME"; exit 1 }

$repo = "gphucthereal/" + $repoName
$dst = Join-Path $env:TEMP "brianvn_repo"
Remove-Item -Recurse -Force $dst -ErrorAction SilentlyContinue
robocopy "C:\Users\WELCOME\Desktop\app\BRIANVN\source" $dst /E /NFL /NDL /NJH /NJS | Out-Null
Push-Location $dst
git init -b main 2>&1 | Out-Null
git add -A
git -c core.autocrlf=false commit -m "BRIAN VN source (paid + trial + nokey test build)" 2>&1 | Out-Null
$token2 = [IO.File]::ReadAllText((Join-Path $env:TEMP "brianvn_gh_token.txt")).Trim()
git remote add origin ("https://gphucthereal:" + $token2 + "@github.com/" + $repo + ".git")
git push -u origin main 2>&1 | ForEach-Object { $_ -replace [regex]::Escape($token2), "***" }
Pop-Location
Write-Output ("REPO=" + $repo)