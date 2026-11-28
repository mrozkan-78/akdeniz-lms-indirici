# guncelle_hepsi.ps1 — Yeni moodle_indirici.py'yi hem bulut sunucusuna hem bu
# bilgisayara uygular, ikisini de yeniden başlatır ve durumu durum_sonuc.txt'ye yazar.
# Ayarlar (gizli_ayarlar.json) ve indirme geçmişi DOKUNULMADAN kalır.
# Tüm çıktı guncelle_sonuc.txt dosyasına da yazılır (hata olursa görünsün diye).
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$App  = Split-Path -Parent $Here
Start-Transcript -Path (Join-Path $Here "guncelle_sonuc.txt") -Force | Out-Null
$c = Get-Content (Join-Path $Here "bulut_baglanti.json") -Raw | ConvertFrom-Json
$t = "$($c.user)@$($c.ip)"
$o = @("-i", $c.key, "-o", "StrictHostKeyChecking=accept-new", "-o", "ConnectTimeout=20")
$py = Join-Path $App "moodle_indirici.py"

Write-Host "1) Sunucuya yeni betik gönderiliyor..."
& scp @o $py "${t}:/tmp/moodle_indirici_yeni.py"
if ($LASTEXITCODE -ne 0) { Write-Host "HATA: scp basarisiz (kod $LASTEXITCODE)"; Stop-Transcript; exit 1 }

# Sunucuda: dosya gerçekten yeni sürüm mü kontrol et, sonra yerine koy ve servisi yeniden başlat
& ssh @o $t "grep -q LoginThrottled /tmp/moodle_indirici_yeni.py && cp /tmp/moodle_indirici_yeni.py ~/moodle-indirici/moodle_indirici.py && sudo systemctl restart moodle-indirici && echo SUNUCU_GUNCELLENDI || echo SUNUCU_GUNCELLENEMEDI"

Write-Host "2) Bilgisayardaki görev yeniden başlatılıyor..."
schtasks /End /TN "Moodle Indirici" | Out-Null
Start-Sleep 3
schtasks /Run /TN "Moodle Indirici" | Out-Null

Write-Host "3) İlk giriş için 90 sn bekleniyor, sonra durum yazılacak..."
Start-Sleep 90
& (Join-Path $Here "durum.ps1")
Write-Host "Bitti. Sonuç: bulut\durum_sonuc.txt"
Stop-Transcript | Out-Null
