# backup-check.ps1 - cek kesehatan backup: Time Travel D1, backup lokal/OneDrive terbaru, jadwal.
# Jalankan dari folder project:  powershell -ExecutionPolicy Bypass -File scripts\backup-check.ps1
$ErrorActionPreference = "Continue"
Set-Location (Split-Path $PSScriptRoot -Parent)
function Row($ok, $m) { if ($ok) { Write-Host ("[OK]   " + $m) -ForegroundColor Green } else { Write-Host ("[PERLU] " + $m) -ForegroundColor Yellow } }

Write-Host "`n1. Time Travel D1 (pemulihan ke titik waktu, bawaan Cloudflare, 30 hari)" -ForegroundColor Cyan
$tt = (npx.cmd wrangler d1 time-travel info inventory-aset 2>&1 | Out-String)
Row ($tt -match "bookmark|Bookmark") "Time Travel aktif"
($tt -split "`n" | Select-Object -First 6) | ForEach-Object { "   " + $_.Trim() }

Write-Host "`n2. Backup file terbaru" -ForegroundColor Cyan
$loc = Get-ChildItem backups -Filter "inventory-aset-*.sql" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($loc) { $age = [int]((Get-Date) - $loc.LastWriteTime).TotalHours; Row ($age -le 36) ("Lokal: {0} ({1} jam lalu, {2:N0} KB)" -f $loc.Name, $age, ($loc.Length/1KB)) } else { Row $false "Belum ada backup berkala di backups\" }
$base = if ($env:OneDriveCommercial) { $env:OneDriveCommercial } else { $env:OneDrive }
if ($base) {
  $od = Get-ChildItem (Join-Path $base "Backup-Presales-ERI") -Filter "inventory-aset-*.sql" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if ($od) { Row $true ("OneDrive: {0} ({1:N0} KB)" -f $od.Name, ($od.Length/1KB)) } else { Row $false "Belum ada salinan di OneDrive\Backup-Presales-ERI" }
} else { Row $false "OneDrive tidak terdeteksi di komputer ini" }

Write-Host "`n3. Jadwal Task Scheduler" -ForegroundColor Cyan
foreach ($n in "Backup Presales ERI D1 (harian)", "Backup Presales ERI D1") {
  $t = Get-ScheduledTask -TaskName $n -ErrorAction SilentlyContinue
  if ($t) { $i = $t | Get-ScheduledTaskInfo; Row $true ("{0}: terakhir {1}, berikutnya {2}, hasil terakhir {3}" -f $n, $i.LastRunTime, $i.NextRunTime, $i.LastTaskResult) }
}
if (-not (Get-ScheduledTask -TaskName "Backup Presales ERI D1*" -ErrorAction SilentlyContinue)) { Row $false "Belum ada jadwal. Jalankan scripts\setup-backup-daily.ps1" }

Write-Host "`n4. Log terakhir" -ForegroundColor Cyan
if (Test-Path backups\backup-log.txt) { Get-Content backups\backup-log.txt -Tail 5 | ForEach-Object { "   " + $_ } } else { "   (belum ada log)" }
