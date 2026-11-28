# github_guncelle.ps1 - Projedeki degisiklikleri GitHub'a guvenli sekilde gonderir.
# GITHUB_GUNCELLE.bat ile calistirilir. Sonuc github_sonuc.txt dosyasina yazilir.
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $Here
Start-Transcript -Path (Join-Path $Here "github_guncelle_sonuc.txt") -Force | Out-Null
foreach ($d in "C:\Program Files\Git\cmd", "C:\Program Files\GitHub CLI") { if (Test-Path $d) { $env:Path = "$d;$env:Path" } }

function Bitir($kod) { Stop-Transcript | Out-Null; exit $kod }

Write-Host "==> 1/4 GitHub ile senkron kontrolu"
& git fetch -q origin main
$geride = (& git rev-list --count HEAD..origin/main).Trim()
if ($geride -ne "0") { Write-Host "DURDURULDU: GitHub'da bilgisayarda olmayan $geride commit var." -ForegroundColor Red; Bitir 1 }

Write-Host "==> 2/4 Degisiklikler hazirlaniyor"
& git add -A
& git reset -q -- commit_mesaji.txt 2>$null
& git diff --cached --name-only | ForEach-Object { Write-Host "      $_" }

Write-Host "==> 3/4 Guvenlik kontrolu"
$bad = @(& git diff --cached --name-only) + @(& git ls-files) | Where-Object { $_ -match '(^|/)gizli_ayarlar\.json$|bulut_baglanti\.json$|moodle_oturum\.json$|\.key$|\.pem$|\.db$|\.log$|^tarayici_profili/|_sonuc\.txt$|son_giris\.txt$' }
if ($bad) { Write-Host "DURDURULDU: Gizli dosyalar depoya girecekti:" -ForegroundColor Red; $bad | Sort-Object -Unique; & git reset -q; Bitir 1 }
& git grep --cached -q -E "[0-9]{8,10}:[A-Za-z0-9_-]{35}"
if ($LASTEXITCODE -eq 0) { Write-Host "DURDURULDU: Token'a benzeyen deger var." -ForegroundColor Red; & git reset -q; Bitir 1 }
Write-Host "    Temiz." -ForegroundColor Green

& git diff --cached --quiet
if ($LASTEXITCODE -eq 0) { Write-Host "Gonderilecek degisiklik yok."; "OK degisiklik yok" | Out-File (Join-Path $Here "github_sonuc.txt") -Encoding utf8; Bitir 0 }

$msg = @"
Gereksiz Moodle girislerini engelle

Bulut sunucusu her 15 dakikalik turda yeniden giris yapiyordu (gunde ~90
giris ve "hesabiniza giris yapildi" bildirimi). Artik:
- Moodle oturum cerezleri moodle_oturum.json'da saklanir; oturum acikken
  ve yeniden baslatmada tekrar giris yapilmaz.
- Microsoft'a yonlendirme de oturum dusmesi sayilir; PDF gibi dosyalar
  oturum kontrolunde bellege okunmaz.
- Guvenlik siniri: 30 dakikada birden sik giris denenmez (LoginThrottled).
- durum.ps1: giris sayisi, servis yeniden baslatmalari ve kod surumu raporu.
- guncelle_hepsi.ps1: sunucuya giden dosyanin yeni surum oldugunu dogrular.
- .gitignore: oturum cerezi, son giris zamani ve yerel yedekler haric.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01EPgBM5VUbGbzzUJZmcguRM
"@
# commit_mesaji.txt varsa onun icerigi kullanilir (kullanildiktan sonra silinir)
$ozelMesaj = Join-Path $Here "commit_mesaji.txt"
if (Test-Path $ozelMesaj) { $msg = Get-Content $ozelMesaj -Raw -Encoding UTF8; Remove-Item $ozelMesaj -Force; & git reset -q -- commit_mesaji.txt 2>$null }
Write-Host "==> 4/4 Commit ve gonderim"
# Mesaj dosyadan verilir (tirnak/satir sonu PowerShell'de komutu bozmasin)
$msgFile = Join-Path $env:TEMP "moodle_commit_msg.txt"
[IO.File]::WriteAllText($msgFile, ($msg -replace "`r", ""), (New-Object Text.UTF8Encoding $false))
$once = (& git rev-parse --short HEAD).Trim()
& git commit -q -F $msgFile
if ($LASTEXITCODE -ne 0) { Write-Host "DURDURULDU: commit olusturulamadi." -ForegroundColor Red; Bitir 1 }
$h = (& git rev-parse --short HEAD).Trim()
if ($h -eq $once) { Write-Host "DURDURULDU: yeni commit olusmadi." -ForegroundColor Red; Bitir 1 }
& git push origin main
if ($LASTEXITCODE -ne 0) { Write-Host "Gonderme (push) basarisiz." -ForegroundColor Red; Bitir 1 }
$uzak = (& git rev-parse --short origin/main).Trim()
if ($uzak -ne $h) { Write-Host "DURDURULDU: GitHub'daki son commit ($uzak) yeni commit ($h) degil." -ForegroundColor Red; Bitir 1 }
"OK $h https://github.com/mrozkan-78/akdeniz-lms-indirici" | Out-File (Join-Path $Here "github_sonuc.txt") -Encoding utf8
Write-Host "TAMAM: $h gonderildi." -ForegroundColor Green
Bitir 0
