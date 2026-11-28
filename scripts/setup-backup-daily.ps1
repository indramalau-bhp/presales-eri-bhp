# Pasang backup HARIAN D1 di Windows Task Scheduler (sekali jalan). Menggantikan jadwal mingguan.
# Jalankan dari folder project:  powershell -ExecutionPolicy Bypass -File scripts\setup-backup-daily.ps1
# Opsi: -Time 02:00 -Keep 14 -Dest "D:\Backup\Presales" -SkipTest
param([string]$Time = "02:00", [int]$Keep = 14, [string]$Dest = "", [switch]$SkipTest)
$ErrorActionPreference = "Stop"
$root   = Split-Path $PSScriptRoot -Parent
$script = Join-Path $PSScriptRoot "backup-weekly.ps1"
$log    = Join-Path $root "backups\backup-log.txt"
$name   = "Backup Presales ERI D1 (harian)"
$old    = "Backup Presales ERI D1"

if (-not $SkipTest) {
  Write-Host "[1/3] Uji backup (butuh login wrangler akun indra.malau@berca.co.id)..." -ForegroundColor Cyan
  $t = @("-NoProfile","-ExecutionPolicy","Bypass","-File",$script,"-Keep",$Keep)
  if ($Dest) { $t += @("-Dest",$Dest) }
  & powershell.exe @t
  if ($LASTEXITCODE -ne 0) { Write-Host "Uji backup GAGAL. Lihat: $log" -ForegroundColor Red; exit 1 }
  Write-Host "Uji backup OK." -ForegroundColor Green
}

Write-Host "[2/3] Mendaftarkan jadwal harian jam $Time ..." -ForegroundColor Cyan
if (Get-ScheduledTask -TaskName $old -ErrorAction SilentlyContinue) { Unregister-ScheduledTask -TaskName $old -Confirm:$false; Write-Host "   Jadwal mingguan lama dihapus." }
$arg = "-NoProfile -ExecutionPolicy Bypass -File `"$script`" -Keep $Keep"
if ($Dest) { $arg += " -Dest `"$Dest`"" }
$action   = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $arg -WorkingDirectory $root
$trigger  = New-ScheduledTaskTrigger -Daily -At $Time
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 1)
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings -Description "Backup harian D1 inventory-aset (verifikasi isi, salin ke OneDrive)" -Force | Out-Null

Write-Host "[3/3] Terdaftar:" -ForegroundColor Cyan
Get-ScheduledTask -TaskName $name | Get-ScheduledTaskInfo | Select-Object LastRunTime, NextRunTime | Format-List
Write-Host "Tes sekarang: schtasks /Run /TN `"$name`"   lalu:  Get-Content backups\backup-log.txt -Tail 5" -ForegroundColor Green
