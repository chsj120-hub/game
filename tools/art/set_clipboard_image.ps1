# 이미지 파일을 클립보드에 올린다(웹 생성기에 Ctrl+V 로 참조 이미지 붙여넣기용)
# 사용: powershell -STA -ExecutionPolicy Bypass -File tools/art/set_clipboard_image.ps1 <이미지 경로>
param([Parameter(Mandatory = $true)][string]$Path)
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
$full = (Resolve-Path $Path).Path
$img = [System.Drawing.Image]::FromFile($full)
for ($i = 0; $i -lt 10; $i++) {
    try { [System.Windows.Forms.Clipboard]::SetImage($img); Write-Output "CLIP $full $($img.Width)x$($img.Height)"; break }
    catch { Start-Sleep -Milliseconds 300 }
}
$img.Dispose()
