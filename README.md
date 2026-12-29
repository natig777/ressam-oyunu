# Saxtakar Rəssam

3-10 nəfərlik onlayn rəsm və blef oyunu. Godot 4.8 ilə yazılıb.

**Yüklə:** [son versiya](https://github.com/natig777/ressam-oyunu/releases/latest), `RessamOyunu.exe` (Windows).

## Qaydalar

1. Hamıya eyni gizli tapşırıq verilir, bir nəfərdən başqa. O, **saxtakardır** və yalnız mövzunu bilir.
2. Host hər turdan əvvəl çəkmə vaxtını və tapşırığın mənbəyini seçir: **oyundan təsadüfi** və ya **oyunçuların fikri** (rəssamlar ən azı 3 sözlük cümlə yazıb səs verir, saxtakar nə görür, nə səs verir).
3. `Space` başını qaldırıb masaya baxmaq üçündür: ən çox 5 saniyə, sonra 3 saniyə gözləmək lazımdır.
4. Saxtakar turda 3 dəfə başqasının kağızına **boylana** bilər: 3 nəfərlik masada 3 saniyə, 4-6 nəfərlikdə 2, 7 və çoxda 1 saniyə. Bu vaxt bədəni həmin tərəfə əyilir.
5. Boylananı görsən, ona klikləyib **Tutdum!** de (boylanma bitəndən sonra 5 saniyə vaxtın var). Düz tapsan, tur dərhal bitir və saxtakar uduzur. Səhv ittiham −1 xaldır, bunu yalnız saxtakar görür. Turda bir haqqın var.
6. **Şəkli bitirdim** geri qaytarılmır: gözün bağlanır, kağızı qucağına alırsan. Sən heç kimi görmürsən, heç kim də sənin şəklini görmür.
7. Tutulmasa, şəkillər açılır, müzakirə və səsvermə olur. Ən çox səsi saxtakar alsa, tapşırığı 6 variantdan tapmaq üçün bir şansı qalır.

## Saxtakarın gücləri

Saxtakar hər turda 30 gücdən birini təsadüfi alır və bir dəfə işlədir (`Q`). Şanslar: yayğın 40%, normal 30%, nadir 15%, əfsanəvi 10%, ultimate 5%. Siyahı: [scripts/powers.gd](scripts/powers.gd).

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
