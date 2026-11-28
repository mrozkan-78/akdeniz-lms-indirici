# durum.ps1 — Bilgisayar ve bulut sunucusunun durumunu durum_sonuc.txt dosyasına yazar.
# Şifre veya token YAZDIRMAZ.
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
$App  = Split-Path -Parent $Here
$out  = New-Object System.Collections.Generic.List[string]
$j = Get-Content (Join-Path $App "gizli_ayarlar.json") -Raw -Encoding UTF8 | ConvertFrom-Json
$out.Add("PC telegram_aktif: " + $(if ($null -eq $j.telegram_aktif) { "(yok = acik)" } else { $j.telegram_aktif }))
$out.Add("PC gorev: " + ((schtasks /Query /TN "Moodle Indirici" /FO LIST | Select-String "Durum|Status") -join " "))
$c = Get-Content (Join-Path $Here "bulut_baglanti.json") -Raw | ConvertFrom-Json
$out.Add("Sunucu: $($c.user)@$($c.ip)")
$remote = @'
export LC_ALL=C.UTF-8
L=~/moodle-indirici/moodle_indirici.log
P=~/moodle-indirici/moodle_indirici.py
echo "SERVIS: $(systemctl is-active moodle-indirici) | $(systemctl show -p NRestarts moodle-indirici) | calisma: $(systemctl show -p ActiveEnterTimestamp --value moodle-indirici)"
echo "KOD: boyut=$(wc -c < $P) ensure_login=$(grep -c 'def ensure_login' $P) sinir=$(grep -c 'LoginThrottled' $P) logged_in=$(grep -c 'self.logged_in' $P) cerez=$(grep -c 'COOKIES_PATH' $P)"
echo "RAM: $(free -m | awk '/Mem/ {print $3"/"$2" MB"}') | DISK: $(df -h ~ | tail -1 | awk '{print $3"/"$2}')"
echo "TOPLAM giris: $(grep -c 'giriş yapıldı' $L) | baslatma: $(grep -c 'başlatıldı' $L) | oturum dustu: $(grep -c 'Oturum süresi dolmuş' $L)"
echo "--- son 7 gun, gunluk giris sayisi ---"
grep 'giriş yapıldı' $L | cut -c2-11 | uniq -c | tail -7
echo "--- son 15 giris/baslatma satiri ---"
grep -E 'giriş yapıldı|başlatıldı|Oturum süresi|HATA' $L | tail -15
echo "--- son 15 log satiri ---"
tail -n 15 $L
echo "--- journal hatalari (son 24 saat) ---"
journalctl -u moodle-indirici --since '24 hours ago' -p warning --no-pager 2>/dev/null | tail -10
'@
$remote = $remote -replace "`r", ""   # Linux'a Windows satır sonu gitmesin
$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($remote))
$r = & ssh -i $c.key -o StrictHostKeyChecking=accept-new -o ConnectTimeout=20 "$($c.user)@$($c.ip)" "echo $b64 | base64 -d | bash" 2>&1
$out.AddRange([string[]]$r)
[IO.File]::WriteAllLines((Join-Path $Here "durum_sonuc.txt"), $out, (New-Object Text.UTF8Encoding $false))
