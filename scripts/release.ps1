# release.ps1 - satu skrip untuk langkah 1-5 rilis:
#   1) Backup D1   2) Jalankan SQL fix   3) npm test   4) Deploy aman   5) Verifikasi pasca-deploy
# Jalankan:  powershell -ExecutionPolicy Bypass -File scripts\release.ps1
# Opsi:      -SkipSql  (lewati langkah 2 bila SQL sudah pernah dijalankan; SQL idempoten jadi aman diulang)
param([switch]$SkipSql)
$ErrorActionPreference = "Stop"
Set-Location (Split-Path $PSScriptRoot -Parent)
$live  = "https://presales.bhp-eri.workers.dev"
$stamp = Get-Date -Format "yyyyMMdd-HHmm"
$bak   = "backups\pre-release-$stamp.sql"
New-Item -ItemType Directory -Force backups | Out-Null

function Fail($m) { Write-Host "`nBATAL: $m" -ForegroundColor Red; exit 1 }
function Step($n, $t) { Write-Host "`n[$n/5] $t" -ForegroundColor Cyan }

# Pengaman: source harus memuat fitur rilis ini
$w = Get-Content src\worker.js -Raw; $h = Get-Content src\index.html -Raw
foreach ($k in @(@{t=$w;k="/api/presalesRankMode"}, @{t=$h;k="presalesRankMode"}, @{t=$h;k="openSalesProfile"})) {
  if (-not $k.t.Contains($k.k)) { Fail "Source belum memuat '$($k.k)'. Pastikan src\ sudah versi terbaru." }
}

Step 1 "Backup D1 -> $bak"
npx.cmd wrangler d1 export inventory-aset --remote --output $bak
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $bak) -or (Get-Item $bak).Length -lt 1024) { Fail "Backup gagal/kosong. SQL dan deploy tidak dijalankan." }
Write-Host ("   OK {0:N0} KB" -f ((Get-Item $bak).Length/1KB)) -ForegroundColor Green

Step 2 "SQL fix (normalize-names + sales-directory-fix + sales-team-fix)"
if ($SkipSql) { Write-Host "   Dilewati (-SkipSql)" -ForegroundColor Yellow }
else {
  foreach ($f in "scripts\normalize-names.sql", "scripts\sales-directory-fix.sql", "scripts\sales-team-fix.sql") {
    if (-not (Test-Path $f)) { Fail "$f tidak ada." }
    Write-Host "   Menjalankan $f ..."
    npx.cmd wrangler d1 execute inventory-aset --remote --file $f
    if ($LASTEXITCODE -ne 0) { Fail "$f gagal. Data lama aman di $bak. Deploy dibatalkan." }
  }
  $q = "SELECT COUNT(*) AS resign_ada FROM site_items WHERE id IN ('sl-r24','sl-r25','sl-r26','sl-r27')"
  npx.cmd wrangler d1 execute inventory-aset --remote --command $q
  Write-Host "   Harapan: resign_ada = 4" -ForegroundColor Yellow
}

Step 3 "npm test"
npm.cmd test
if ($LASTEXITCODE -ne 0) { Fail "Test gagal. Deploy dibatalkan (SQL sudah jalan; aman karena idempoten, backup: $bak)." }

Step 4 "Deploy aman (scripts\deploy.ps1)"
powershell -ExecutionPolicy Bypass -File "$PSScriptRoot\deploy.ps1"
if ($LASTEXITCODE -ne 0) { Fail "deploy.ps1 berhenti/rollback (kode $LASTEXITCODE). Lihat pesan di atas." }

Step 5 "Verifikasi pasca-deploy (manual, butuh login)"
Write-Host "   Tekan Ctrl+F5 di tiap halaman. Checklist:" -ForegroundColor Yellow
Write-Host "   a) $live/#/presales/quotations   : 5 baris & total benar; kartu 'Services by Presales' tampil;"
Write-Host "                                     dropdown 'Counting rule' diganti lalu refresh -> pilihan tersimpan"
Write-Host "   b) $live/#/presales/sales        : badge Top 1-3, avatar presales, klik kartu -> profil besar;"
Write-Host "                                     4 sales resign muncul (centang 'Show inactive'), Sophie = nama lengkap"
Write-Host "   c) $live/#/presales/team         : badge Top & angka di kartu presales (hanya Presales Manager)"
Write-Host "   d) Request Monitor               : Export Excel & trend jalan; PS/TPS tidak lagi menjadi penerima request"
Start-Process "$live/?v=$stamp#/presales/quotations"
Write-Host "`nSelesai. Backup: $bak" -ForegroundColor Green
Write-Host "Rollback kode : lihat 'Rollback manual' di output deploy di atas."
Write-Host "Restore data  : docs\RESTORE.md (backup $bak)"
