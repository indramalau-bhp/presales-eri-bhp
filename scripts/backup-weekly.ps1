# Backup berkala D1 "inventory-aset": export -> verifikasi isi -> salin ke OneDrive -> pangkas file lama.
# Dijalankan oleh Windows Task Scheduler (harian atau mingguan). Log: backups\backup-log.txt
param([string]$Dest = "", [int]$Keep = 8, [int]$KeepPreDeploy = 10)
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root
$log = Join-Path $root "backups\backup-log.txt"
New-Item -ItemType Directory -Force -Path (Split-Path $log) | Out-Null
function Log($m) { Add-Content -Path $log -Value ("{0}  {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $m) }

try {
  Log "Mulai backup"
  & "$PSScriptRoot\backup.ps1"
  $latest = Get-ChildItem (Join-Path $root "backups") -Filter "inventory-aset-*.sql" |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
  if (-not $latest -or $latest.Length -lt 100KB) { throw "File backup tidak ada atau terlalu kecil." }

  # Verifikasi isi: tabel penting harus ada datanya (bukan sekadar file besar)
  $txt = [System.IO.File]::ReadAllText($latest.FullName)
  $need = @('INSERT INTO "customers"', 'INSERT INTO "site_items"', 'INSERT INTO "service_quotations"', 'INSERT INTO "settings"')
  $miss = @($need | Where-Object { -not $txt.Contains($_) })
  if ($miss.Count -gt 0) { throw ("Backup tidak lengkap, tabel kosong/tidak ada: " + ($miss -join ", ")) }
  Log ("OK lokal: {0} ({1:N0} byte), isi terverifikasi" -f $latest.Name, $latest.Length)

  if (-not $Dest) {
    $base = if ($env:OneDriveCommercial) { $env:OneDriveCommercial } else { $env:OneDrive }
    if ($base) { $Dest = Join-Path $base "Backup-Presales-ERI" }
  }
  if ($Dest) {
    New-Item -ItemType Directory -Force -Path $Dest | Out-Null
    Copy-Item $latest.FullName $Dest -Force
    Log "Disalin ke $Dest"
    Get-ChildItem $Dest -Filter "inventory-aset-*.sql" | Sort-Object LastWriteTime -Descending |
      Select-Object -Skip $Keep | Remove-Item -Force
  } else { Log "PERINGATAN: folder OneDrive tidak ditemukan, hanya tersimpan lokal." }

  Get-ChildItem (Join-Path $root "backups") -Filter "inventory-aset-*.sql" | Sort-Object LastWriteTime -Descending |
    Select-Object -Skip $Keep | Remove-Item -Force
  # Backup otomatis sebelum deploy menumpuk (5 MB per file): simpan terbaru saja
  Get-ChildItem (Join-Path $root "backups") -Filter "pre-deploy-*.sql" | Sort-Object LastWriteTime -Descending |
    Select-Object -Skip $KeepPreDeploy | Remove-Item -Force
  Log "Selesai"
} catch {
  Log ("GAGAL: " + $_.Exception.Message)
  exit 1
}
