# Saxtakar Rəssam

3-10 nəfərlik onlayn rəsm və blef oyunu. Godot 4.8 ilə yazılıb.

**Yüklə:** [son versiya](https://github.com/natig777/ressam-oyunu/releases/latest), `RessamOyunu.exe` (Windows).

## Qaydalar

1. Hamıya eyni gizli söz verilir, bir nəfərdən başqa. O, **saxtakardır** və yalnız mövzunu bilir.
2. Hamı öz kağızında 2 dəqiqə çəkir. `Space` başını qaldırıb masaya baxmaq üçündür.
3. Saxtakar turda 3 dəfə başqasının kağızına **boylana** bilər. Bu vaxt onun bədəni həmin tərəfə əyilir və hamı bunu görə bilər.
4. Boylananı görsən, ona klikləyib **Tutdum!** de (boylanma bitəndən sonra 5 saniyə vaxtın var). Düz tapsan, tur dərhal bitir və saxtakar uduzur. Sübutsuz ittiham −1 xaldır və turda bir haqqın var.
5. Tutulmasa, şəkillər açılır, müzakirə və səsvermə olur. Ən çox səsi saxtakar alsa, sözü 6 variantdan tapmaq üçün bir şansı qalır.

Xallar: rəssamlar qalib gəlsə hərəsinə +1 (tutana əlavə +1), saxtakar qalib gəlsə +3.

## Birlikdə oynamaq

- **LAN:** biri *Oyun qur* basır, digərləri oyunu siyahıda görür.
- **ZeroTier:** hamı eyni ZeroTier şəbəkəsinə qoşulur. Oyun siyahıda görünməsə, hostun lobbidə yazılan ZeroTier ünvanını əl ilə yaz.
- Host Windows Firewall soruşanda icazə verməlidir (UDP 24545 və 24546).
- Hamıda eyni versiya olmalıdır.

## Yeni versiya buraxmaq

```powershell
.\yayimla.ps1 1.0.1 "Nə dəyişdi"
```

Skript oyunu yığır, push edir və release yaradır. Oyunçular menyuda **Güncəllə** düyməsini görür. Sadə `git push` kifayət deyil, oyun release-lərə baxır.
Godot-un öz versiyası dəyişsə, oyunçular yeni EXE yükləməlidir, çünki güncəlləmə yalnız oyun faylını (PCK) dəyişir.

## Sınaq

`GODOT=<godot console exe> bash test/run.sh` 4 prosesli tam oyunu avtomatik oynayır.
