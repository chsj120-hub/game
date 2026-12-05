# Gemini 에서 내려받은 이미지(다운로드 폴더, 최근 90분)를 assets/concept/anchors/_inbox 로 복사
$src = Join-Path $env:USERPROFILE 'Downloads'
$dst = Join-Path $PSScriptRoot '..\..\assets\concept\anchors\_inbox'
New-Item -ItemType Directory -Force $dst | Out-Null
$files = Get-ChildItem $src -File | Where-Object { $_.LastWriteTime -gt (Get-Date).AddMinutes(-90) -and $_.Extension -match 'png|jpg|jpeg|webp' } | Sort-Object LastWriteTime
$i = 0
foreach ($f in $files) {
    $i++
    $name = '{0:D2}_{1}' -f $i, $f.Name
    Copy-Item $f.FullName (Join-Path $dst $name) -Force
    Write-Output ("{0}  {1:N0} bytes  {2}" -f $name, $f.Length, $f.LastWriteTime)
}
Write-Output "copied $i files to $dst"
