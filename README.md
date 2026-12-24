# KUYTU OTEL

PC, mobil ve Meta Quest 3 arasında çapraz oynanan (crossplay), 1-6 kişilik, FNAF tarzı piksel korku ve anomali bulma oyunu. Godot 4.7 ile yapıldı.

![ekranlar](docs/ekranlar.png)

## Oyun
- Her oyuncu kendi odasında oturur; oda sayısı oyuncu sayısı kadardır. Amaç sabah 06:00'ya dayanmak.
- Lobiye gelen her misafir **6 testten** geçer: kayıt karşılaştırma, nabız, göz, ses, ısı, röntgen. Testler gecenin başında oyunculara dağıtılır.
- 3 ve üzeri kişide birine **0 test** düşer. O kişi **asansörü** yönetir: kimin bineceğini seçer, anomaliyi asansör kamerasıyla **flaş çekerek** ya da eşikteyken **kapıyı kapatarak** yok eder.
- Kaçan anomaliler koridorlardan odalara gelir. Kapı kapatılabilir ama elektrik harcar.
- **Çevirmeli telefon:** kadrandan oda numarasını çevirip arkadaşınla mikrofonla konuş. `0` herkesi arar. Mikrofonu olmayanlar için hazır sözler vardır.

## Kurulum
- **Android:** `KUYTU.apk` dosyasını indirip açın, bilinmeyen kaynaklara izin verin. İlk telefon görüşmesinde mikrofon izni istenir.
- **Meta Quest 3 / 3S / 2 / Pro (VR):** `KUYTU-Quest3.apk`. Meta Horizon telefon uygulamasında geliştirici modunu aç, başlığı USB ile bilgisayara bağla, dosyayı SideQuest ya da `adb install KUYTU-Quest3.apk` ile yükle. Başlıkta **Uygulamalar > Bilinmeyen kaynaklar > KUYTU OTEL VR**.
- **Windows:** `KUYTU.exe`. İmzasız olduğu için SmartScreen uyarısı çıkabilir (Ek bilgi, Yine de çalıştır).

## Birlikte oynama
| Mod | Nasıl |
|---|---|
| Çevrimiçi | Biri **Oda kur** der, 6 haneli kodu paylaşır; diğerleri **Odaya katıl** ile girer. |
| Yerel ağ | Aynı Wi-Fi'da oda otomatik listelenir ya da IP yazılır. |
| Tek başına | Bütün işler sende. |

Çevrimiçi mod herkese açık ücretsiz MQTT aktarıcılarını (EMQX, HiveMQ) kullanır; ayrı bir oyun sunucusu yoktur. Bunlar test amaçlı hizmetlerdir, kesintisizlik garantisi vermez. Bağlantı TLS ile kurulur, veri ve ses ayrıca oda koduyla şifrelenir; ancak kod kısa olduğu için bunu gizli konuşmalar için güvenli saymayın. Kendi sunucunuz için (ör. WebSocket açık mosquitto) **Ayar > Özel MQTT sunucusu** alanını herkeste aynı doldurun. Hile koruması yoktur.

## Kontroller
**PC:** fare kenarda ya da sürükleyerek bakış, Boşluk kapı, 1 kamera, 2 testler, 3 asansör, 4 telefon, F flaş, C asansör kapısı, Esc menü, F11 tam ekran
**Mobil:** sürükle bakış, masadaki cihazlara ya da alttaki düğmelere dokun

**Quest (oturarak):** tetik işaretlediğini kullanır, A/X kapı, B/Y geri, yan tuş flaş (asansör ekranındayken), çubuk 30° dönüş, çubuğa basınca ortalama, sol menü tuşu duraklatma. Kod yazarken havada klavye açılır.

![VR](docs/vr.png)

## Geliştirme
```
python3 tools/gen_audio.py      # bütün sesleri sıfırdan sentezler
python3 tools/gen_textures.py   # piksel dokuları üretir
tests/run.sh                    # tek kişilik + iki süreçli MQTT ve LAN testleri (mosquitto gerekir)
tools/build.sh                  # APK + EXE
tools/build_quest.sh            # Quest APK'sı (gerekenler dosyanın başında)
godot -- --vrsim                # VR arayüzünü başlıksız açar
```
Karakterler `scripts/pix.gd` içinde piksel piksel çizilir. `kuytu.keystore` imza anahtarıdır ve depoya konmaz; güncellemelerin telefonda üstüne kurulabilmesi için aynı anahtar gerekir.

Yazı tipi: VT323 (SIL OFL, `fonts/OFL.txt`).
