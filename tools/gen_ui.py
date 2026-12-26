"""Arayüz çevirileri: Türkçe | English | Deutsch | Español -> lang/ui.json"""
import json, os
T = r"""
KAYIT|RECORD|AKTE|REGISTRO
NABIZ|PULSE|PULS|PULSO
GÖZ|EYE|AUGE|OJO
SES|VOICE|STIMME|VOZ
ISI|HEAT|WÄRME|CALOR
RÖNTGEN|X-RAY|RÖNTGEN|RAYOS X
Lobiye bir misafir geldi|A guest has entered the lobby|Ein Gast ist in der Lobby|Ha llegado un huésped al vestíbulo
Asansöre biniyor...|Boarding the elevator...|Steigt in den Aufzug...|Subiendo al ascensor...
Kovulan misafir ANOMALİYDİ. İyi iş!|The guest you turned away was an ANOMALY. Good job!|Der abgewiesene Gast war eine ANOMALIE. Gut gemacht!|El huésped expulsado era una ANOMALÍA. ¡Bien hecho!
Temiz bir misafiri kovdunuz.  -1 yıldız|You turned away a clean guest.  -1 star|Ein sauberer Gast wurde abgewiesen.  -1 Stern|Echaste a un huésped limpio.  -1 estrella
Misafir beklemekten sıkılıp gitti.  -1 yıldız|The guest got tired of waiting and left.  -1 star|Der Gast wollte nicht länger warten.  -1 Stern|El huésped se cansó de esperar.  -1 estrella
Bekletilen şey içeri sızdı!|The thing you kept waiting slipped inside!|Das wartende Ding ist hineingeschlüpft!|¡La cosa que esperaba se ha colado!
ANOMALİ OTELDE! Kapılara dikkat!|ANOMALY IN THE HOTEL! Watch your doors!|ANOMALIE IM HOTEL! Achtet auf die Türen!|¡ANOMALÍA EN EL HOTEL! ¡Ojo con las puertas!
ASANSÖRCÜ|OPERATOR|LIFTBOY|ASCENSORISTA
Misafir odasına yerleşti|The guest has checked in|Der Gast hat eingecheckt|El huésped ya está en su habitación
ANOMALİ YOK EDİLDİ!|ANOMALY DESTROYED!|ANOMALIE VERNICHTET!|¡ANOMALÍA DESTRUIDA!
Flaş temiz bir misafiri kaçırdı.  -1 yıldız|The flash scared off a clean guest.  -1 star|Der Blitz hat einen sauberen Gast verjagt.  -1 Stern|El flash espantó a un huésped limpio.  -1 estrella
Kapı MASUM bir misafiri ezdi.  -2 yıldız|The door crushed an INNOCENT guest.  -2 stars|Die Tür hat einen UNSCHULDIGEN zerquetscht.  -2 Sterne|La puerta aplastó a un INOCENTE.  -2 estrellas
ODANIN ELEKTRİĞİ BİTTİ|THE ROOM IS OUT OF POWER|DAS ZIMMER HAT KEINEN STROM MEHR|LA HABITACIÓN SE QUEDÓ SIN LUZ
%s (ODA %d) ÖLDÜ. Görevleri dağıtıldı.|%s (ROOM %d) DIED. Their duties were reassigned.|%s (ZIMMER %d) IST TOT. Aufgaben neu verteilt.|%s (HABITACIÓN %d) HA MUERTO. Tareas repartidas.
%s odaya geldi|%s came into the room|%s ist ins Zimmer gekommen|%s ha entrado en la habitación
Koridorda BİR ŞEY var. Şimdi çıkamazsın!|SOMETHING is in the hallway. You can't go now!|ETWAS ist im Flur. Du kannst jetzt nicht raus!|HAY ALGO en el pasillo. ¡No puedes salir!
O odanın kapısı kapalı. Açmasını iste.|That room's door is closed. Ask them to open it.|Die Tür dort ist zu. Bitte um Einlass.|Esa puerta está cerrada. Pide que la abran.
Asansörcü iyi değil, şimdi bindiremezsin!|The operator is unwell. Nobody can board now!|Dem Liftboy geht es schlecht. Niemand darf einsteigen!|El ascensorista está mal. ¡Nadie puede subir!
Asansörcü başını tutuyor...|The operator is holding his head...|Der Liftboy hält sich den Kopf...|El ascensorista se agarra la cabeza...
ASANSÖRCÜNÜN KAFASI AÇILDI! FLAŞ ÇEK!|THE OPERATOR'S HEAD SPLIT OPEN! USE THE FLASH!|DER KOPF DES LIFTBOYS IST AUFGEPLATZT! BLITZ!|¡SE ABRIÓ LA CABEZA DEL ASCENSORISTA! ¡FLASH!
Asansörcü otele dağıldı! Kapılara dikkat!|The operator is loose in the hotel! Watch your doors!|Der Liftboy läuft frei herum! Achtet auf die Türen!|¡El ascensorista anda suelto! ¡Ojo con las puertas!
ASANSÖRCÜ YOK EDİLDİ!|OPERATOR DESTROYED!|LIFTBOY VERNICHTET!|¡ASCENSORISTA DESTRUIDO!
Yeni asansörcü işbaşı yaptı|A new operator has started the shift|Ein neuer Liftboy tritt die Schicht an|Ha llegado un nuevo ascensorista
Odana döndün|You are back in your room|Du bist zurück in deinem Zimmer|Has vuelto a tu habitación
%s: ODA %d|%s: ROOM %d|%s: ZIMMER %d|%s: HABITACIÓN %d
ÖLDÜN. Kameralardan izleyebilirsin.|YOU DIED. You can watch through the cameras.|DU BIST TOT. Du kannst über die Kameras zusehen.|HAS MUERTO. Puedes mirar por las cámaras.
LOBİ|LOBBY|LOBBY|VESTÍBULO
ASANSÖR|ELEVATOR|AUFZUG|ASCENSOR
SOL KORİDOR|LEFT HALLWAY|LINKER FLUR|PASILLO IZQ.
SAĞ KORİDOR|RIGHT HALLWAY|RECHTER FLUR|PASILLO DER.
MERDİVEN|STAIRS|TREPPE|ESCALERA
ÇAMAŞIRHANE|LAUNDRY|WÄSCHEREI|LAVANDERÍA
GRAND HOTEL|GRAND HOTEL|GRAND HOTEL|GRAND HOTEL
ODA %d|ROOM %d|ZIMMER %d|HAB. %d
KAT 3|FLOOR 3|ETAGE 3|PISO 3
KAPI|DOOR|TÜR|PUERTA
Boşluk|Space|Leer|Espacio
KAMERA|CAMERA|KAMERA|CÁMARA
TESTLER|TESTS|TESTS|PRUEBAS
TELEFON|PHONE|TELEFON|TELÉFONO
ODALAR|ROOMS|ZIMMER|CUARTOS
ODANA DÖN|GO BACK|ZURÜCK|VOLVER
EL SALLA|WAVE|WINKEN|SALUDAR
MİKROFON|MIC|MIKRO|MICRO
Bunun için kendi odanda olmalısın|You must be in your own room for that|Dafür musst du in deinem Zimmer sein|Para eso debes estar en tu habitación
KAPI: KAPALI|DOOR: CLOSED|TÜR: ZU|PUERTA: CERRADA
KAPI: AÇIK|DOOR: OPEN|TÜR: OFFEN|PUERTA: ABIERTA
IŞIK TUT|SHINE LIGHT|LICHT|ILUMINAR
SORU SOR|ASK|FRAGEN|PREGUNTAR
TARA|SCAN|SCANNEN|ESCANEAR
TEMİZ|CLEAN|SAUBER|LIMPIO
ANOMALİ|ANOMALY|ANOMALIE|ANOMALÍA
temiz|clean|sauber|limpio
ASANSÖRE AL|LET THEM UP|EINSTEIGEN|DEJAR SUBIR
KOV|TURN AWAY|ABWEISEN|ECHAR
FLAŞ ÇEK [F]|FLASH [F]|BLITZ [F]|FLASH [F]
KAPIYI KAPAT [C]|SLAM DOOR [C]|TÜR ZU [C]|CERRAR [C]
AHİZEYİ KALDIR|PICK UP|ABHEBEN|DESCOLGAR
KAPAT|HANG UP|AUFLEGEN|COLGAR
MİKROFON: |MIC: |MIKRO: |MICRO: 
KAPALI|OFF|AUS|APAGADO
AÇIK|ON|AN|ENCENDIDO
Misafir %d   Anomali %d|Guests %d   Anomalies %d|Gäste %d   Anomalien %d|Huéspedes %d   Anomalías %d
GÜÇ|POWER|STROM|LUZ
TELEFON ÇALIYOR: %s|PHONE RINGING: %s|TELEFON KLINGELT: %s|SUENA EL TELÉFONO: %s
TELEFONDA: |ON THE LINE: |AM TELEFON: |AL TELÉFONO: 
YANINDA: |WITH YOU: |BEI DIR: |CONTIGO: 
mikrofon kapalı|mic off|Mikro aus|micro apagado
ÖLDÜN - İZLİYORSUN|DEAD - SPECTATING|TOT - ZUSCHAUER|MUERTO - MIRANDO
BU GECENİN GÖREVLERİ|TONIGHT'S DUTIES|AUFGABEN DIESER NACHT|TAREAS DE ESTA NOCHE
Sabah 6'ya kadar dayanın|Survive until 6 AM|Haltet bis 6 Uhr durch|Sobrevivid hasta las 6
BÜTÜN TESTLER|ALL TESTS|ALLE TESTS|TODAS LAS PRUEBAS
ÖLÜ|DEAD|TOT|MUERTO
ODA %d - %s|ROOM %d - %s|ZIMMER %d - %s|HAB. %d - %s
ASANSÖR KAMERASI|ELEVATOR CAMERA|AUFZUGKAMERA|CÁMARA DEL ASCENSOR
TEST SONUÇLARI (ODA)|TEST RESULTS (ROOM)|ERGEBNISSE (ZIMMER)|RESULTADOS (HAB.)
Misafir bekleniyor...|Waiting for a guest...|Warten auf einen Gast...|Esperando a un huésped...
Misafir geliyor...|A guest is coming...|Ein Gast kommt...|Llega un huésped...
Sabır: %d sn|Patience: %d s|Geduld: %d s|Paciencia: %d s
BİNİYOR! Eşikteyken kapıyı\nkapatırsan ezilir.|BOARDING! Slam the door on\nthe threshold to crush it.|STEIGT EIN! Tür an der\nSchwelle zu = zerquetscht.|¡SUBE! Cierra la puerta en\nel umbral para aplastarlo.
YUKARI ÇIKIYOR...\nAnomaliyse FLAŞ çek!|GOING UP...\nIf it's an anomaly, FLASH!|FÄHRT HOCH...\nBei Anomalie: BLITZ!|SUBIENDO...\n¡Si es anomalía, FLASH!
Misafir gidiyor.|The guest is leaving.|Der Gast geht.|El huésped se va.
Asansörcü hasta!\nKafasına dikkat et.|The operator is sick!\nWatch his head.|Der Liftboy ist krank!\nAchte auf seinen Kopf.|¡El ascensorista enferma!\nVigila su cabeza.
ASANSÖRCÜ DÖNÜŞTÜ!\nHEMEN FLAŞ ÇEK!|THE OPERATOR TURNED!\nFLASH NOW!|LIFTBOY VERWANDELT!\nSOFORT BLITZEN!|¡SE HA TRANSFORMADO!\n¡FLASH YA!
Flaş: |Flash: |Blitz: |Flash: 
HAZIR|READY|BEREIT|LISTO
%d sn|%d s|%d s|%d s
EŞİKTE!|ON THE THRESHOLD!|AN DER SCHWELLE!|¡EN EL UMBRAL!
TEST: |TEST: |TEST: |PRUEBA: 
Lobide test edilecek misafir yok|No guest to test in the lobby|Kein Gast zum Testen in der Lobby|No hay huésped que examinar
Sabır %d sn|Patience %d s|Geduld %d s|Paciencia %d s
KARAR: |VERDICT: |URTEIL: |VEREDICTO: 
OTEL KAYDI: |HOTEL RECORD: |HOTELAKTE: |REGISTRO: 
LOBİDEKİ|IN THE LOBBY|IN DER LOBBY|EN EL VESTÍBULO
ATIŞ: %s /dk      normal: 60-95, düzenli|RATE: %s bpm      normal: 60-95, regular|PULS: %s /min      normal: 60-95, regelmäßig|RITMO: %s ppm      normal: 60-95, regular
Işık tutunca göz bebeği yuvarlak kalmalı ve KÜÇÜLMELİ|In the light the pupil must stay round and SHRINK|Im Licht muss die Pupille rund bleiben und SCHRUMPFEN|Con luz, la pupila debe seguir redonda y ENCOGERSE
Adınız nedir?|What is your name?|Wie heißen Sie?|¿Cómo se llama?
Kaç gece kalacaksınız?|How many nights are you staying?|Wie viele Nächte bleiben Sie?|¿Cuántas noches se queda?
Yolculuk nasıldı?|How was your trip?|Wie war die Reise?|¿Qué tal el viaje?
Bavulunuzda ne var?|What's in your luggage?|Was ist in Ihrem Koffer?|¿Qué lleva en la maleta?
Soru sor ve sesi dinle|Ask a question and listen to the voice|Stelle eine Frage und höre auf die Stimme|Haz una pregunta y escucha la voz
Temiz ses: yumuşak dalga, altı üstüyle aynı|Clean voice: smooth wave, top and bottom match|Saubere Stimme: weiche Welle, oben wie unten|Voz limpia: onda suave, arriba igual que abajo
SICAK|HOT|HEISS|CALIENTE
SOĞUK|COLD|KALT|FRÍO
Temiz misafirin|A clean guest's|Brust und Kopf|En un huésped limpio
göğsü ve başı|chest and head|sauberer Gäste|pecho y cabeza
SICAK olmalı|must be HOT|müssen HEISS sein|están CALIENTES
TARA'ya bas|Press SCAN|SCANNEN drücken|Pulsa ESCANEAR
1 kafatası,|1 skull,|1 Schädel,|1 cráneo,
1 omurga,|1 spine,|1 Wirbelsäule,|1 columna,
kısa parmaklar,|short fingers,|kurze Finger,|dedos cortos,
karında kemik YOK|NO bones in the belly|KEINE Knochen im Bauch|SIN huesos en el vientre
kapı kapalı|door closed|Tür zu|puerta cerrada
kapı açık|door open|Tür offen|puerta abierta
Kapısı açık odalara gidebilirsin. Aynı odada mikrofonla konuşulur.|You can visit rooms with an open door. Talk by mic in the same room.|Du kannst Zimmer mit offener Tür besuchen. Im selben Zimmer per Mikro reden.|Puedes visitar cuartos con la puerta abierta. Allí se habla por micro.
ODA|ROOM|ZIMMER|HAB.
ODA REHBERİ|ROOM DIRECTORY|ZIMMERVERZEICHNIS|DIRECTORIO
0  SANTRAL (herkesi arar)|0  SWITCHBOARD (calls all)|0  ZENTRALE (ruft alle an)|0  CENTRALITA (llama a todos)
Hatta:|On the line:|In der Leitung:|En línea:
Mikrofonun|Your mic|Dein Mikro|Tu micro
Numarayı tut, durdurucuya kadar çevir ve bırak|Grab a number, turn it to the stop and let go|Ziffer greifen, bis zum Anschlag drehen, loslassen|Agarra un número, gíralo hasta el tope y suelta
 arıyor!| is calling!| ruft an!| te llama
DON'T LET THEM UP|DON'T LET THEM UP|DON'T LET THEM UP|DON'T LET THEM UP
Her misafir göründüğü kişi değildir.|Not every guest is who they seem.|Nicht jeder Gast ist, wer er scheint.|No todos los huéspedes son quienes parecen.
Adın|Your name|Dein Name|Tu nombre
ODA KUR (ÇEVRİMİÇİ)|HOST GAME (ONLINE)|SPIEL ERSTELLEN (ONLINE)|CREAR PARTIDA (ONLINE)
ODAYA KATIL (KOD)|JOIN WITH CODE|MIT CODE BEITRETEN|UNIRSE CON CÓDIGO
YEREL AĞ (WI-FI)|LOCAL NETWORK (WI-FI)|LOKALES NETZ (WLAN)|RED LOCAL (WIFI)
TEK BAŞINA|PLAY ALONE|ALLEIN SPIELEN|JUGAR SOLO
NASIL OYNANIR|HOW TO PLAY|ANLEITUNG|CÓMO JUGAR
AYAR|SETTINGS|OPTIONEN|AJUSTES
Bağlanılıyor...|Connecting...|Verbinde...|Conectando...
VAZGEÇ|CANCEL|ABBRECHEN|CANCELAR
ODA KODU|ROOM CODE|RAUMCODE|CÓDIGO DE SALA
6 haneli kod|6-digit code|6-stelliger Code|código de 6 cifras
KATIL|JOIN|BEITRETEN|UNIRSE
GERİ|BACK|ZURÜCK|ATRÁS
YEREL AĞ|LOCAL NETWORK|LOKALES NETZWERK|RED LOCAL
Aynı Wi-Fi'daki PC ve telefonlar birlikte oynar.|PCs and phones on the same Wi-Fi play together.|PCs und Handys im selben WLAN spielen zusammen.|PC y móviles en la misma wifi juegan juntos.
ODA KUR|HOST GAME|SPIEL ERSTELLEN|CREAR PARTIDA
Bulunan odalar:|Rooms found:|Gefundene Räume:|Salas encontradas:
ya da IP: 192.168.1.20|or IP: 192.168.1.20|oder IP: 192.168.1.20|o IP: 192.168.1.20
BAĞLAN|CONNECT|VERBINDEN|CONECTAR
ODA ADRESİ (IP)|ROOM ADDRESS (IP)|RAUMADRESSE (IP)|DIRECCIÓN (IP)
KOPYALA|COPY|KOPIEREN|COPIAR
OYUNU BAŞLAT|START GAME|SPIEL STARTEN|EMPEZAR
Kurucunun başlatması bekleniyor...|Waiting for the host to start...|Warten auf den Spielleiter...|Esperando a que empiece el anfitrión...
ODADAN ÇIK|LEAVE ROOM|RAUM VERLASSEN|SALIR DE LA SALA
OYUNCULAR  %d/%d|PLAYERS  %d/%d|SPIELER  %d/%d|JUGADORES  %d/%d
  (kurucu)|  (host)|  (Leiter)|  (anfitrión)
Tetik: işaretlediğini kullan   A/X: kapı   B/Y: geri   Yan tuş: flaş   Çubuk: dön, basınca ortala|Trigger: use what you point at   A/X: door   B/Y: back   Grip: flash   Stick: turn, press to recenter|Trigger: benutzen   A/X: Tür   B/Y: zurück   Griff: Blitz   Stick: drehen, drücken zum Zentrieren|Gatillo: usar   A/X: puerta   B/Y: atrás   Agarre: flash   Stick: girar, pulsar para centrar
Sürükle: etrafa bak   Dokun: masadaki cihazlar ya da alttaki düğmeler|Drag: look around   Tap: devices on the desk or the buttons below|Ziehen: umsehen   Tippen: Geräte auf dem Tisch oder Tasten unten|Arrastra: mirar   Toca: aparatos de la mesa o botones de abajo
Fare kenarda/sürükle: bak   Boşluk: kapı   1-4: cihazlar   5: odalar   6: odana dön   G: el salla   M: mikrofon   F: flaş   C: asansör kapısı|Mouse at edge/drag: look   Space: door   1-4: devices   5: rooms   6: go back   G: wave   M: mic   F: flash   C: elevator door|Maus am Rand/ziehen: umsehen   Leer: Tür   1-4: Geräte   5: Zimmer   6: zurück   G: winken   M: Mikro   F: Blitz   C: Aufzugtür|Ratón al borde/arrastrar: mirar   Espacio: puerta   1-4: aparatos   5: cuartos   6: volver   G: saludar   M: micro   F: flash   C: ascensor
Ses|Volume|Lautstärke|Volumen
Dönüş hızı|Look speed|Blicktempo|Velocidad de giro
Parlaklık|Brightness|Helligkeit|Brillo
Çevre çözünürlüğü: |World resolution: |Auflösung der Umgebung: |Resolución del entorno: 
AYARLAR|SETTINGS|EINSTELLUNGEN|AJUSTES
Tam ekran / pencere|Fullscreen / window|Vollbild / Fenster|Pantalla completa / ventana
Özel MQTT sunucusu (isteğe bağlı, herkeste aynı olmalı):|Custom MQTT server (optional, must match for everyone):|Eigener MQTT-Server (optional, bei allen gleich):|Servidor MQTT propio (opcional, igual para todos):
wss://sunucu:port/mqtt|wss://server:port/mqtt|wss://server:port/mqtt|wss://servidor:puerto/mqtt
SABAH OLDU. HAYATTASINIZ!|IT IS MORNING. YOU SURVIVED!|ES IST MORGEN. IHR LEBT!|HA AMANECIDO. ¡SEGUÍS VIVOS!
OTEL ARTIK ONLARIN|THE HOTEL IS THEIRS NOW|DAS HOTEL GEHÖRT JETZT IHNEN|EL HOTEL AHORA ES SUYO
OTEL KAPATILDI. KOVULDUNUZ.|HOTEL SHUT DOWN. YOU'RE FIRED.|HOTEL GESCHLOSSEN. IHR SEID GEFEUERT.|HOTEL CERRADO. ESTÁIS DESPEDIDOS.
Saat 0%d:00   Misafir %d   Yok edilen anomali %d   Hayatta %d/%d|Time 0%d:00   Guests %d   Anomalies destroyed %d   Alive %d/%d|Uhr 0%d:00   Gäste %d   Anomalien vernichtet %d   Am Leben %d/%d|Hora 0%d:00   Huéspedes %d   Anomalías destruidas %d   Vivos %d/%d
TEKRAR DENE|TRY AGAIN|NOCHMAL|REINTENTAR
MENÜ|MENU|MENÜ|MENÚ
ODAYA DÖN|BACK TO LOBBY|ZURÜCK ZUM RAUM|VOLVER A LA SALA
Kurucu odaya dönünce devam edilecek|Waiting for the host to return to the room|Weiter, sobald der Leiter zurückkehrt|Seguirá cuando vuelva el anfitrión
AYRIL|LEAVE|VERLASSEN|SALIR
DURAKLATILDI|PAUSED|PAUSE|PAUSA
MENÜ (oyun sürüyor!)|MENU (game is still running!)|MENÜ (Spiel läuft weiter!)|MENÚ (¡la partida sigue!)
DEVAM|RESUME|WEITER|SEGUIR
OYUNDAN ÇIK|QUIT GAME|SPIEL VERLASSEN|SALIR DEL JUEGO
Çevrimiçi aktarıcıya bağlanılamadı. İnternetini kontrol et ya da Yerel Ağ modunu dene.|Could not reach the online relay. Check your internet or try Local Network.|Online-Server nicht erreichbar. Prüfe dein Internet oder nutze das lokale Netz.|No se pudo conectar. Revisa tu internet o prueba la red local.
Oda açılıyor...|Creating room...|Raum wird erstellt...|Creando sala...
Oda kodu geçersiz.|Invalid room code.|Ungültiger Raumcode.|Código no válido.
Odaya bağlanılıyor...|Joining room...|Raum wird betreten...|Entrando en la sala...
Yerel oda açılamadı (port %d kullanımda olabilir).|Could not open a local room (port %d may be in use).|Lokaler Raum nicht möglich (Port %d evtl. belegt).|No se pudo abrir la sala local (puerto %d en uso?).
Adrese bağlanılamadı.|Could not connect to that address.|Adresse nicht erreichbar.|No se pudo conectar a esa dirección.
Bağlantı koptu.|Connection lost.|Verbindung verloren.|Conexión perdida.
Çevrimiçi aktarıcıya bağlanılamadı.|Could not reach the online relay.|Online-Server nicht erreichbar.|No se pudo conectar al servidor.
Oda bulunamadı. Kodu ve bağlantını kontrol et.|Room not found. Check the code and your connection.|Raum nicht gefunden. Prüfe Code und Verbindung.|Sala no encontrada. Revisa el código y la conexión.
Oda kurucusuyla bağlantı koptu.|Lost connection to the host.|Verbindung zum Leiter verloren.|Se perdió la conexión con el anfitrión.
Oyun sürümleri farklı.|Game versions do not match.|Unterschiedliche Spielversionen.|Las versiones del juego no coinciden.
Bu odada oyun başlamış. Bitince tekrar dene.|That game has already started. Try again later.|Das Spiel läuft schon. Versuche es später.|La partida ya empezó. Inténtalo luego.
Oda dolu.|The room is full.|Der Raum ist voll.|La sala está llena.
Odadan çıkarıldın.|You were removed from the room.|Du wurdest entfernt.|Te han sacado de la sala.
Kurucu odayı kapattı.|The host closed the room.|Der Leiter hat den Raum geschlossen.|El anfitrión cerró la sala.
Sen|You|Du|Tú
Alo?|Hello?|Hallo?|¿Hola?
BU ANOMALİ!|IT'S AN ANOMALY!|EINE ANOMALIE!|¡ES UNA ANOMALÍA!
Bu temiz.|This one is clean.|Der ist sauber.|Este está limpio.
KAPINI KAPAT!|CLOSE YOUR DOOR!|MACH DIE TÜR ZU!|¡CIERRA TU PUERTA!
Bana geliyor!|It's coming for me!|Es kommt zu mir!|¡Viene a por mí!
Asansöre al.|Let them up.|Lass ihn hoch.|Déjalo subir.
Kov onu!|Turn it away!|Wirf ihn raus!|¡Échalo!
Tamam.|Okay.|Okay.|Vale.
Bu otelde senden başka kimse yok.|There is no one in this hotel but you.|In diesem Hotel ist niemand außer dir.|En este hotel no hay nadie más que tú.
Arkana bakma.|Don't look behind you.|Dreh dich nicht um.|No mires atrás.
Altıncı misafir hâlâ içeride.|The sixth guest is still inside.|Der sechste Gast ist noch drin.|El sexto huésped sigue dentro.
Kapıyı neden kapattın?|Why did you close the door?|Warum hast du die Tür zugemacht?|¿Por qué cerraste la puerta?
Ben de o odada kalmıştım.|I stayed in that room too.|Ich war auch in diesem Zimmer.|Yo también dormí en esa habitación.
Aradığınız oda cevap vermiyor...|The room you are calling does not answer...|Das Zimmer antwortet nicht...|La habitación no contesta...
Kendi odanı arıyorsun. ...Biri açtı.|You are calling your own room. ...Someone picked up.|Du rufst dein eigenes Zimmer an. ...Jemand hebt ab.|Llamas a tu propia habitación. ...Alguien contestó.
Çalıyor: |Ringing: |Es klingelt: |Llamando: 
HERKES|EVERYONE|ALLE|TODOS
Meşgul...|Busy...|Besetzt...|Comunica...
Cevapsız arama: |Missed call: |Verpasster Anruf: |Llamada perdida: 
Karşı taraf kapattı.|They hung up.|Aufgelegt.|Han colgado.
Cevap yok.|No answer.|Keine Antwort.|No contestan.
Hat kesildi.|The line went dead.|Die Leitung ist tot.|Se cortó la línea.
İŞ ADAMI|BUSINESSMAN|GESCHÄFTSMANN|EJECUTIVO
TURİST|TOURIST|TOURIST|TURISTA
TEYZE|OLD LADY|ALTE DAME|ANCIANA
AŞÇI|COOK|KOCH|COCINERO
PALYAÇO|CLOWN|CLOWN|PAYASO
ÖĞRENCİ|STUDENT|STUDENT|ESTUDIANTE
DOKTOR|DOCTOR|ARZT|DOCTOR
RAHİBE|NUN|NONNE|MONJA
VEBA DOKTORU|PLAGUE DOCTOR|PESTDOKTOR|DOCTOR DE LA PESTE
GELİN|BRIDE|BRAUT|NOVIA
TAMİRCİ|REPAIRMAN|HANDWERKER|TÉCNICO
FENERCİ|LIGHTHOUSE KEEPER|LEUCHTTURMWÄRTER|FARERO
SİL|DEL|LÖ|BORR
TAMAM|OK|OK|OK
%d. GECE BİTTİ. Yeni vardiya için görev seçin.|NIGHT %d IS OVER. Pick duties for the next shift.|NACHT %d IST VORBEI. Wählt Aufgaben für die nächste Schicht.|NOCHE %d SUPERADA. Elegid tareas para el próximo turno.
Asansör kapısında BİR ŞEY var! Flaş çek ya da kapıyı kapat.|SOMETHING is at the elevator door! Flash it or close the door.|ETWAS steht vor dem Aufzug! Blitzen oder Tür zu.|¡HAY ALGO en la puerta del ascensor! Usa el flash o ciérrala.
Işıktan kaçtı!|It fled from the light!|Es floh vor dem Licht!|¡Huyó de la luz!
ASANSÖRDESİN. Misafirin kafası açılırsa hemen FLAŞ ÇEK!|YOU ARE IN THE ELEVATOR. If the guest's head opens, FLASH at once!|DU BIST IM AUFZUG. Öffnet sich der Kopf des Gastes, sofort BLITZEN!|ESTÁS EN EL ASCENSOR. Si se abre la cabeza del huésped, ¡FLASH!
FLAŞ|FLASH|BLITZ|FLASH
BOŞ|FREE|FREI|LIBRE
PİLOT: ASANSÖRÜN İÇİNDE|PILOT: IN THE ELEVATOR|PILOT: IM AUFZUG|PILOTO: DENTRO
PİLOT: ODADAN KAMERAYLA|PILOT: BY CAMERA|PILOT: PER KAMERA|PILOTO: POR CÁMARA
BOŞLARI DAĞIT|FILL FREE JOBS|REST VERTEILEN|REPARTIR LIBRES
HAZIR, BEKLENİYOR...|READY, WAITING...|BEREIT, WARTE...|LISTO, ESPERANDO...
HAZIRIM|I'M READY|ICH BIN BEREIT|ESTOY LISTO
GECE %d / %d  -  GÖREVİNİ SEÇ|NIGHT %d / %d  -  PICK YOUR DUTIES|NACHT %d / %d  -  WÄHLE DEINE AUFGABEN|NOCHE %d / %d  -  ELIGE TUS TAREAS
Boş işe dokun al, kendi işine dokun bırak. Boş kalanlar otomatik dağıtılır.|Tap a free job to take it, tap yours to drop it. Free jobs are handed out automatically.|Freie Aufgabe antippen: nehmen. Eigene antippen: abgeben. Der Rest wird verteilt.|Toca una tarea libre para cogerla y la tuya para dejarla. El resto se reparte solo.
OYUNCULAR|PLAYERS|SPIELER|JUGADORES
Başlamasına: %d sn|Starts in: %d s|Start in: %d s|Empieza en: %d s
Pilot misafirle baş başadır. Kafası açılırsa FLAŞ ÇEK, yoksa ölürsün!|The pilot is alone with the guest. If its head opens, FLASH or you die!|Der Pilot ist mit dem Gast allein. Kopf offen? BLITZEN, sonst stirbst du!|El piloto está a solas con el huésped. Si se abre su cabeza, ¡FLASH o mueres!
Asansörü alan, kimin yukarı çıkacağını seçer.|Whoever takes the elevator decides who goes up.|Wer den Aufzug nimmt, entscheidet, wer hochfährt.|Quien lleva el ascensor decide quién sube.
Gece %d/5   Misafir %d   Anomali %d|Night %d/5   Guests %d   Anomalies %d|Nacht %d/5   Gäste %d   Anomalien %d|Noche %d/5   Huéspedes %d   Anomalías %d
GECE %d GÖREVLERİ|NIGHT %d DUTIES|AUFGABEN NACHT %d|TAREAS, NOCHE %d
ASANSÖR PİLOTU|ELEVATOR PILOT|AUFZUGPILOT|PILOTO DEL ASCENSOR
5 GECE BİTTİ. HAYATTASINIZ!|5 NIGHTS OVER. YOU SURVIVED!|5 NÄCHTE VORBEI. IHR LEBT!|5 NOCHES SUPERADAS. ¡SEGUÍS VIVOS!
GECE %d|NIGHT %d|NACHT %d|NOCHE %d
BU GECEYİ TEKRAR OYNA|REPLAY THIS NIGHT|NACHT WIEDERHOLEN|REPETIR ESTA NOCHE
BAŞTAN BAŞLA|START OVER|VON VORN|EMPEZAR DE CERO
"""
D = {}
for l in T.strip("\n").split("\n"):
    p = [x.replace("\\n", "\n") for x in l.split("|")]; assert len(p) == 4, l; D[p[0]] = p[1:]
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
import re
H = [s.encode().decode("unicode_escape").encode("latin1").decode("utf8") for s in re.findall(r'var t := "((?:[^"\\]|\\.)*)"', open(R + "/scripts/main.gd").read()) if s.startswith("5 gece")]
D[H[0]] = [
"Survive 5 nights. Each night runs from 00:00 to 06:00 and is harder than the last.\n\nDUTIES: before each night everyone picks the tests they want, or the ELEVATOR. Free jobs are handed out automatically.\nEvery guest in the lobby goes through 6 tests. If even one test shows an anomaly, the guest is fake.\n\nELEVATOR: decides who goes up. Play it by camera from your room, or as the pilot INSIDE THE ELEVATOR.\nWhen a fake guest's head opens, FLASH, or SLAM THE DOOR on the threshold. If you are inside and too slow, you die.\nHurting innocents costs stars.\n\nAnomalies that get in come to your door. When you hear knocking, CLOSE it, but a closed door drains your power.\nPHONE: dial a room number and talk. 0 calls everyone.   ROOMS: visit a friend whose door is open.\nThe dead return the next night. If everyone dies, the night is lost.",
"Überlebt 5 Nächte. Jede dauert von 00:00 bis 06:00 und ist schwerer als die letzte.\n\nAUFGABEN: Vor jeder Nacht wählt jeder seine Tests oder den AUFZUG. Der Rest wird automatisch verteilt.\nJeder Gast in der Lobby durchläuft 6 Tests. Zeigt nur einer eine Anomalie, ist der Gast falsch.\n\nAUFZUG: entscheidet, wer hochfährt. Per Kamera aus dem Zimmer oder als Pilot IM AUFZUG.\nÖffnet sich der Kopf eines falschen Gastes: BLITZEN, oder an der Schwelle TÜR ZU. Bist du drin und zu langsam, stirbst du.\nUnschuldige kosten Sterne.\n\nEntkommene Anomalien kommen an deine Tür. Klopft es, TÜR ZU, aber eine geschlossene Tür frisst Strom.\nTELEFON: Zimmernummer wählen und reden. 0 ruft alle an.   ZIMMER: Besuche Freunde mit offener Tür.\nTote kehren in der nächsten Nacht zurück. Sterben alle, ist die Nacht verloren.",
"Sobrevivid 5 noches. Cada una va de 00:00 a 06:00 y es más difícil que la anterior.\n\nTAREAS: antes de cada noche cada uno elige sus pruebas o el ASCENSOR. Las libres se reparten solas.\nCada huésped del vestíbulo pasa 6 pruebas. Si una sola da anomalía, el huésped es falso.\n\nASCENSOR: decide quién sube. Se juega por cámara desde el cuarto o como piloto DENTRO DEL ASCENSOR.\nSi se abre la cabeza de un huésped falso, usa el FLASH o CIERRA LA PUERTA en el umbral. Si estás dentro y tardas, mueres.\nHerir inocentes cuesta estrellas.\n\nLas anomalías que entran llegan a tu puerta. Si llaman, CIÉRRALA, pero cerrada gasta tu luz.\nTELÉFONO: marca un número y habla. El 0 llama a todos.   CUARTOS: visita a un amigo con la puerta abierta.\nLos muertos vuelven la noche siguiente. Si mueren todos, la noche se pierde."]
json.dump(D, open(R + "/lang/ui.json", "w"), ensure_ascii=False, indent=0)
