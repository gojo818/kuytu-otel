# DON'T LET THEM UP

**EN** - A 1-6 player pixel horror game with full crossplay between PC, Android and Meta Quest 3. Survive 5 nights on the night shift of a hotel. Before each night the players split the duties themselves, and one of you can stand inside the elevator as its pilot. Every guest in the lobby looks normal: run 6 tests, decide who gets into the elevator, and flash the ones whose heads burst open on the way up. Guests really talk, you can visit your friends' rooms, and in VR everybody sees your arms move. Languages: English, Türkçe, Deutsch, Español (spoken lines in English and Turkish).

**TR** - PC, mobil ve Meta Quest 3 arasında çapraz oynanan (crossplay), 1-6 kişilik, FNAF tarzı piksel korku ve anomali bulma oyunu (eski adıyla KUYTU OTEL). Godot 4.7 ile yapıldı.

**Download / İndir:** https://askargamer.itch.io/dont-let-them-up

![ekranlar](docs/ekranlar.jpg)

## Oyun
- Her oyuncu kendi odasında oturur; oda sayısı oyuncu sayısı kadardır. Amaç **5 gece** boyunca sabah 06:00'ya dayanmak. Her gece bir öncekinden zordur; ölenler sonraki gece geri döner, kaybedilen gece yeniden oynanabilir.
- **Görevleri oyuncular paylaşır:** her gecenin başında herkes istediği testleri ya da asansörü seçer, boş kalanlar otomatik dağıtılır.
- **Asansör pilotu:** asansörü alan kişi isterse işi odasından kamerayla yapar, isterse kabinin **içinde** durur ve flaşı kendi eliyle çeker. İçeride geç kalan ölür.
- Lobiye gelen her misafir **6 testten** geçer: kayıt karşılaştırma, nabız, göz, ses, ısı, röntgen.
- Asansörü alan oyuncu kimin bineceğini seçer, anomaliyi asansör kamerasıyla **flaş çekerek** ya da eşikteyken **kapıyı kapatarak** yok eder.
- Kaçan anomaliler koridorlardan odalara gelir. Kapı kapatılabilir ama elektrik harcar.
- **Misafirler konuşur** ve soruları sesli yanıtlar; sahte olanlar saçmalar ya da sesi bozulur. Asansörde kafaları açılır: beyin, dişler, saplı gözler.
- **Asansörcü** (kabinde oyuncu pilot yoksa) herkesle asansöre biner. Gece hastalanabilir; kafası açılınca hemen flaş çekilmezse otele dağılır.
- **Odalar:** kapısı açık bir arkadaşının odasına gidebilirsin. Aynı odadakiler telefonsuz, mikrofonla konuşur ve birbirini görür. VR'da baş ve kol hareketlerin karşıdakine aynen yansır; PC ve mobilde el sallanabilir. Testler, asansör ve telefon yalnızca kendi odandadır; canavar açık kapıdan girerse odadaki herkes ölür.
- **Çevirmeli telefon:** kadrandan oda numarasını çevirip arkadaşınla mikrofonla konuş. `0` herkesi arar. Mikrofonu olmayanlar için hazır sözler vardır.

## Kurulum
- **Android:** `DontLetThemUp.apk` dosyasını indirip açın, bilinmeyen kaynaklara izin verin. İlk telefon görüşmesinde mikrofon izni istenir.
- **Meta Quest 3 / 3S / 2 / Pro (VR):** `DontLetThemUp-Quest3.apk`. Meta Horizon telefon uygulamasında geliştirici modunu aç, başlığı USB ile bilgisayara bağla, dosyayı SideQuest ya da `adb install DontLetThemUp-Quest3.apk` ile yükle. Başlıkta **Uygulamalar > Bilinmeyen kaynaklar > Don't Let Them Up VR**.
- **Windows:** `DontLetThemUp.exe`. İmzasız olduğu için SmartScreen uyarısı çıkabilir (Ek bilgi, Yine de çalıştır).

## Birlikte oynama
| Mod | Nasıl |
|---|---|
| Çevrimiçi | Biri **Oda kur** der, 6 haneli kodu paylaşır; diğerleri **Odaya katıl** ile girer. |
| Yerel ağ | Aynı Wi-Fi'da oda otomatik listelenir ya da IP yazılır. |
| Tek başına | Bütün işler sende. |

Çevrimiçi mod herkese açık ücretsiz MQTT aktarıcılarını (EMQX, HiveMQ) kullanır; ayrı bir oyun sunucusu yoktur. Bunlar test amaçlı hizmetlerdir, kesintisizlik garantisi vermez. Bağlantı TLS ile kurulur, veri ve ses ayrıca oda koduyla şifrelenir; ancak kod kısa olduğu için bunu gizli konuşmalar için güvenli saymayın. Kendi sunucunuz için (ör. WebSocket açık mosquitto) **Ayar > Özel MQTT sunucusu** alanını herkeste aynı doldurun. Hile koruması yoktur.

Bütün oyuncularda **aynı sürüm** olmalı (1.2 ile 1.1 birlikte oynamaz).

## Ayarlar
- **Dil:** ana menünün altındaki düğmeler. İlk açılışta cihazın dili seçilir.
- **Çevre çözünürlüğü:** `644 px` (644 satır, ekranı doldurur, varsayılan), `788x644` (tam bu boyut, yanlarda siyah şerit), `360 px`, `240 px` (yavaş telefonlar için). VR kendi çözünürlüğünü kullanır.

## Kontroller
**PC:** fare kenarda ya da sürükleyerek bakış, Boşluk kapı, 1 kamera, 2 testler, 3 asansör, 4 telefon, 5 odalar, 6 odana dön, G el salla, M mikrofon, F flaş, C asansör kapısı, Esc menü, F11 tam ekran
**Mobil:** sürükle bakış, masadaki cihazlara ya da alttaki düğmelere dokun

**Quest (oturarak):** tetik işaretlediğini kullanır, A/X kapı, B/Y geri, yan tuş flaş (asansör ekranındayken ya da kabinin içindeyken), çubuk 30° dönüş, çubuğa basınca ortalama, sol menü tuşu duraklatma. Kod yazarken havada klavye açılır.

![VR](docs/vr.jpg)

## Geliştirme
```
python3 tools/gen_audio.py      # bütün sesleri sıfırdan sentezler
python3 tools/gen_textures.py   # piksel dokuları üretir
python3 tools/gen_chars.py      # karakterleri ve simgeyi çizer (64 piksel genişlik)
python3 tools/gen_lines.py      # konuşma metinleri; ardından tools/gen_speech.py seslendirir
python3 tools/gen_ui.py         # arayüz çevirileri; tools/check_lang.py eksikleri bulur
tools/make_ad.sh en yatay a.mp4 # reklam videosu (tr/en, yatay/dikey)
tools/make_short.sh a.mp4 b.mp4  # aynı videonun 15 saniyelik kurgusu
tests/run.sh                    # tek kişilik + iki süreçli MQTT ve LAN testleri (mosquitto gerekir)
tools/build.sh                  # APK + EXE
tools/build_quest.sh            # Quest APK'sı (gerekenler dosyanın başında)
godot -- --vrsim                # VR arayüzünü başlıksız açar
```
Karakterler `tools/gen_chars.py` ile hesaplanarak çizilir, `chars/` klasörüne yazılır. `kuytu.keystore` imza anahtarıdır ve depoya konmaz; güncellemelerin telefonda üstüne kurulabilmesi için aynı anahtar gerekir.

Yazı tipi: VT323 (SIL OFL, `fonts/OFL.txt`).

Konuşmalar [Piper](https://github.com/rhasspy/piper) ses modelleriyle üretildi. Kullanılan modellerin ses verisi CC0 ya da kamu malıdır: Türkçe `fahrettin`, `fettah`; İngilizce `norman`, `joe`, `john`, `bryce`, `kristin`, `ljspeech`. Konuşan karakterler gerçek kişiler değildir.
