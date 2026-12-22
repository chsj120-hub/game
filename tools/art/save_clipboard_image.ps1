# 클립보드의 이미지를 PNG 로 저장 (Gemini [이미지 복사] → 이 스크립트)
# 사용: powershell -ExecutionPolicy Bypass -File tools\art\save_clipboard_image.ps1 assets\concept\anchors\_inbox\name.png
param([string]$Out)
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$img = $null
for ($i = 0; $i -lt 10 -and $null -eq $img; $i++) {   # 다른 프로그램이 클립보드를 잡고 있으면 잠시 뒤 다시 시도
    try { $img = [System.Windows.Forms.Clipboard]::GetImage() } catch { Start-Sleep -Milliseconds 400 }
}
if ($null -eq $img) { Write-Output "NO_IMAGE"; exit 1 }
$full = [System.IO.Path]::GetFullPath($Out)
New-Item -ItemType Directory -Force ([System.IO.Path]::GetDirectoryName($full)) | Out-Null
$img.Save($full, [System.Drawing.Imaging.ImageFormat]::Png)
Write-Output ("SAVED {0} {1}x{2}" -f $full, $img.Width, $img.Height)
