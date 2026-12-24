"""Konuşma metinleri (4 dil) -> lang/lines.json"""
import json, os
Q = "hi a0 a1 a2 a3 bad".split()
T = [
# İŞ ADAMI
["İyi akşamlar. Rezervasyonum vardı, biraz acelem var.|Good evening. I have a reservation, and I'm in a bit of a hurry.|Guten Abend. Ich habe reserviert und bin etwas in Eile.|Buenas noches. Tengo una reserva y algo de prisa.",
 "Adım Kemal. Kartvizitimi vereyim.|The name is Kemal. Here, take my card.|Mein Name ist Kemal. Hier, meine Karte.|Me llamo Kemal. Tome mi tarjeta.",
 "Sadece bir gece. Sabah toplantım var.|Just one night. I have a meeting in the morning.|Nur eine Nacht. Morgen früh habe ich ein Meeting.|Solo una noche. Tengo una reunión por la mañana.",
 "Yol berbattı. Sisten hiçbir şey görünmüyordu.|The drive was awful. I couldn't see a thing in that fog.|Die Fahrt war furchtbar. Im Nebel sah man nichts.|El viaje fue horrible. No se veía nada con la niebla.",
 "Evraklar, bir takım elbise. Neden sordunuz?|Paperwork and a spare suit. Why do you ask?|Unterlagen und ein Anzug. Warum fragen Sie?|Papeles y un traje. ¿Por qué lo pregunta?",
 "Adım... Benim adım... Bu yüzün sahibinin adı neydi?|My name... My name is... What was the owner of this face called?|Mein Name... Wie hieß noch der Besitzer dieses Gesichts?|Mi nombre... ¿Cómo se llamaba el dueño de esta cara?"],
# TURİST
["Selam! Vay canına, burası tam bir perili köşk!|Hi there! Wow, this place looks properly haunted!|Hallo! Wow, das ist ja ein richtiges Spukhaus!|¡Hola! ¡Vaya, esto parece una casa encantada!",
 "Ben Tolga. Selfie çekebilir miyiz?|I'm Tolga. Can we take a selfie?|Ich bin Tolga. Machen wir ein Selfie?|Soy Tolga. ¿Nos hacemos un selfi?",
 "Üç gece, belki dört. Hava güzel olursa tabii.|Three nights, maybe four. If the weather's nice.|Drei Nächte, vielleicht vier. Wenn das Wetter mitspielt.|Tres noches, quizá cuatro. Si hace buen tiempo.",
 "Harikaydı! Yolda tam yüz fotoğraf çektim.|It was great! I took a hundred pictures on the way.|Super! Ich habe unterwegs hundert Fotos gemacht.|¡Genial! Hice cien fotos por el camino.",
 "Güneş kremi ve terlik. Ama galiba yanlış yere geldim.|Sunscreen and flip-flops. I think I came to the wrong place.|Sonnencreme und Badelatschen. Falscher Ort, glaube ich.|Crema solar y chanclas. Creo que me equivoqué de sitio.",
 "Bir fotoğraf çekelim. Derinin altını da göreyim.|Let's take a picture. I want to see what's under your skin.|Machen wir ein Foto. Ich will unter deine Haut sehen.|Hagamos una foto. Quiero ver debajo de tu piel."],
# TEYZE
["Ah evladım, ayaklarım koptu. Bir odanız var mı?|Oh dear, my feet are killing me. Do you have a room?|Ach Kindchen, meine Füße! Haben Sie ein Zimmer?|Ay hijo, qué dolor de pies. ¿Tiene una habitación?",
 "Nermin ben. Herkes Nermin teyze der.|I'm Nermin. Everyone calls me Auntie Nermin.|Ich bin Nermin. Alle sagen Tante Nermin.|Soy Nermin. Todos me llaman tía Nermin.",
 "İki gece kalırım yavrum, torunum gelip alacak.|Two nights, sweetheart. My grandson will pick me up.|Zwei Nächte, mein Schatz. Mein Enkel holt mich ab.|Dos noches, cielo. Mi nieto vendrá a buscarme.",
 "Otobüs çok sarstı evladım. Tansiyonum çıktı.|The bus shook me to pieces, dear. My blood pressure!|Der Bus hat so gerüttelt, Kindchen. Mein Blutdruck!|El autobús me dejó molida, hijo. ¡La tensión!",
 "Yün, şiş, bir de sana kurabiye getirdim.|Wool, needles, and some cookies I baked for you.|Wolle, Nadeln und Kekse für dich.|Lana, agujas y unas galletas para ti.",
 "Torunum... Torunum çok lezzetliydi evladım.|My grandson... My grandson was so delicious, dear.|Mein Enkel... Mein Enkel war so köstlich, Kindchen.|Mi nieto... Mi nieto estaba delicioso, hijo."],
# AŞÇI
["Mutfak nerede? Yeni aşçı benim.|Where's the kitchen? I'm the new cook.|Wo ist die Küche? Ich bin der neue Koch.|¿Dónde está la cocina? Soy el nuevo cocinero.",
 "Hamdi usta derler bana.|They call me Chef Hamdi.|Man nennt mich Meister Hamdi.|Me llaman el maestro Hamdi.",
 "Bütün kış buradayım. Etler bitene kadar.|I'm here all winter. Until the meat runs out.|Den ganzen Winter. Bis das Fleisch alle ist.|Todo el invierno. Hasta que se acabe la carne.",
 "Yolda bir geyik çarptı. Önlük ondan böyle.|I hit a deer on the road. That's why the apron looks like this.|Ein Reh lief mir vors Auto. Daher die Schürze.|Atropellé un ciervo. Por eso el delantal está así.",
 "Bıçaklarım. Kendi bıçağım olmadan çalışmam.|My knives. I never work without my own knives.|Meine Messer. Ohne die arbeite ich nicht.|Mis cuchillos. No trabajo sin ellos.",
 "Bugünün menüsünde sen varsın. Az pişmiş.|Today's special is you. Served rare.|Heute stehst du auf der Karte. Blutig.|El plato del día eres tú. Poco hecho."],
# PALYAÇO
["Hey hey hey! Doğum günü partisi burada mı?|Hey hey hey! Is this where the birthday party is?|Hey hey hey! Ist hier die Geburtstagsfeier?|¡Hey hey hey! ¿Es aquí la fiesta de cumpleaños?",
 "Ponpon! Ama annem bana Selim der.|Pompom! But my mother calls me Selim.|Pompom! Aber meine Mutter nennt mich Selim.|¡Pompón! Pero mi madre me llama Selim.",
 "Bir gece. Sirk yarın yola çıkıyor.|One night. The circus leaves tomorrow.|Eine Nacht. Der Zirkus zieht morgen weiter.|Una noche. El circo se va mañana.",
 "Küçücük bir arabada on iki kişiydik.|There were twelve of us in one tiny car.|Wir waren zu zwölft in einem winzigen Auto.|Íbamos doce en un coche diminuto.",
 "Balon, burun ve yedek ayakkabı.|Balloons, a nose, and spare shoes.|Ballons, eine Nase und Ersatzschuhe.|Globos, una nariz y zapatos de repuesto.",
 "Balonun içinde ne var biliyor musun? Son nefesi.|Do you know what's in the balloon? His last breath.|Weißt du, was im Ballon ist? Sein letzter Atemzug.|¿Sabes qué hay en el globo? Su último aliento."],
# ÖĞRENCİ
["Selam. Burada internet var mı?|Hey. Do you guys have Wi-Fi here?|Hi. Gibt's hier WLAN?|Hola. ¿Hay wifi aquí?",
 "Ben Deniz. Sınavdan kaçıyorum, kimseye söyleme.|I'm Deniz. I'm skipping an exam, don't tell anyone.|Ich bin Deniz. Ich schwänze eine Prüfung, psst.|Soy Deniz. Me escapo de un examen, no lo cuentes.",
 "Param bitene kadar. Yani bir gece.|Until my money runs out. So, one night.|Bis das Geld alle ist. Also eine Nacht.|Hasta que se me acabe el dinero. O sea, una noche.",
 "Otostopla geldim. Şoför hiç konuşmadı, biraz garipti.|I hitchhiked. The driver never said a word. Kinda weird.|Per Anhalter. Der Fahrer sagte kein Wort. Komisch.|Hice autostop. El conductor no dijo nada. Raro.",
 "Kitap, şarj aleti, iki çorap.|Books, a charger, two socks.|Bücher, Ladegerät, zwei Socken.|Libros, un cargador y dos calcetines.",
 "Kulaklıktan bana seslerini dinletiyorlar. Hepsi senin adını söylüyor.|I can hear them in my headphones. They're all saying your name.|Ich höre sie im Kopfhörer. Alle sagen deinen Namen.|Los oigo en los cascos. Todos dicen tu nombre."],
# DOKTOR
["İyi geceler. Beni çağıran siz miydiniz?|Good evening. Was it you who called me?|Guten Abend. Haben Sie mich gerufen?|Buenas noches. ¿Me ha llamado usted?",
 "Doktor Arif. Nöbetten geliyorum.|Doctor Arif. I just finished my shift.|Doktor Arif. Ich komme vom Dienst.|Doctor Arif. Vengo de guardia.",
 "Bir gece. Uyursam belki iki.|One night. Two, if I manage to sleep.|Eine Nacht. Zwei, wenn ich schlafen kann.|Una noche. Dos, si consigo dormir.",
 "Yorucuydu. Ellerim hâlâ titriyor.|Exhausting. My hands are still shaking.|Anstrengend. Meine Hände zittern noch.|Agotador. Todavía me tiemblan las manos.",
 "Stetoskop, reçeteler, bir de sakinleştirici.|A stethoscope, prescriptions, and a sedative.|Stethoskop, Rezepte und ein Beruhigungsmittel.|Un estetoscopio, recetas y un sedante.",
 "Hastam masada uyandı. Şimdi onun içindeyim.|The patient woke up on the table. Now I'm inside him.|Der Patient ist aufgewacht. Jetzt stecke ich in ihm.|El paciente despertó. Ahora estoy dentro de él."],
# RAHİBE
["Huzur sizinle olsun. Bir gece sığınabilir miyim?|Peace be with you. May I take shelter for the night?|Friede sei mit euch. Darf ich hier Zuflucht suchen?|La paz sea contigo. ¿Puedo refugiarme esta noche?",
 "Benim adım Rahibe Meryem.|My name is Sister Miriam.|Schwester Miriam.|Hermana Miriam.",
 "Fırtına dinene kadar, evladım.|Until the storm passes, my child.|Bis der Sturm vorüber ist, mein Kind.|Hasta que pase la tormenta, hijo mío.",
 "Karanlıktı. Mumum hiç sönmedi, şükür.|It was dark. My candle never went out, thankfully.|Es war dunkel. Meine Kerze erlosch zum Glück nie.|Estaba oscuro. Por suerte mi vela no se apagó.",
 "Bir kitap ve biraz ekmek.|A book and some bread.|Ein Buch und etwas Brot.|Un libro y algo de pan.",
 "Dua ettim. Bana aşağıdan cevap verdiler.|I prayed. Something answered me from below.|Ich habe gebetet. Von unten kam eine Antwort.|Recé. Algo me respondió desde abajo."],
# VEBA DOKTORU
["Bu binada hastalık kokusu var.|I smell sickness in this building.|In diesem Haus riecht es nach Krankheit.|Huelo la enfermedad en este edificio.",
 "Adımın önemi yok. Maskeli baloya geldim.|My name doesn't matter. I'm here for the masquerade.|Mein Name ist unwichtig. Ich bin wegen des Maskenballs hier.|Mi nombre no importa. Vengo al baile de máscaras.",
 "Üç gece. Balo bitince giderim.|Three nights. I leave when the ball is over.|Drei Nächte. Nach dem Ball gehe ich.|Tres noches. Me iré cuando acabe el baile.",
 "At arabası bulamadım, taksiyle geldim.|I couldn't find a carriage, so I took a taxi.|Keine Kutsche gefunden, also Taxi.|No encontré carruaje, así que tomé un taxi.",
 "Lavanta, nane ve kuru gül. Maske için.|Lavender, mint, and dried roses. For the mask.|Lavendel, Minze und Rosen. Für die Maske.|Lavanda, menta y rosas secas. Para la máscara.",
 "Bu bir maske değil. Hiçbir zaman maske olmadı.|This is not a mask. It was never a mask.|Das ist keine Maske. Es war nie eine Maske.|Esto no es una máscara. Nunca lo fue."],
# GELİN
["Kocamı gördünüz mü? Buraya geleceğini söylemişti.|Have you seen my husband? He said he'd be here.|Haben Sie meinen Mann gesehen? Er wollte hier sein.|¿Ha visto a mi marido? Dijo que estaría aquí.",
 "Adım Leyla. Bugün evlendim.|My name is Leyla. I got married today.|Ich heiße Leyla. Ich habe heute geheiratet.|Me llamo Leyla. Hoy me he casado.",
 "Balayı için bir hafta ayırtmıştık.|We booked a week for our honeymoon.|Wir haben eine Woche Flitterwochen gebucht.|Reservamos una semana de luna de miel.",
 "Araba yolda kaldı. Gelinliğim mahvoldu.|The car broke down. My dress is ruined.|Das Auto blieb liegen. Mein Kleid ist ruiniert.|El coche se averió. Mi vestido está arruinado.",
 "Sadece çeyizim. Lütfen dikkatli taşıyın.|Just my wedding things. Please be careful with them.|Nur meine Aussteuer. Bitte vorsichtig.|Solo mi ajuar. Con cuidado, por favor.",
 "Onu buldum. Duvarın içinde beni bekliyormuş.|I found him. He was waiting for me inside the wall.|Ich habe ihn gefunden. Er wartete in der Wand.|Lo encontré. Me esperaba dentro de la pared."],
# TAMİRCİ
["Kazan için aramışsınız. Geç kaldım, kusura bakmayın.|You called about the boiler. Sorry I'm late.|Sie riefen wegen des Kessels an. Bin spät dran.|Llamaron por la caldera. Perdón por el retraso.",
 "Ben Rıza. Yirmi yıllık ustayım.|I'm Riza. Twenty years on the job.|Ich bin Riza. Seit zwanzig Jahren im Beruf.|Soy Riza. Veinte años en el oficio.",
 "İş bitince giderim. Bir gece sürer.|I'll leave when it's fixed. Should take a night.|Wenn es fertig ist, gehe ich. Eine Nacht.|Me iré cuando acabe. Será una noche.",
 "Kamyonet zar zor tırmandı yokuşu.|The truck barely made it up the hill.|Der Wagen kam kaum den Berg hoch.|La furgoneta casi no sube la cuesta.",
 "Alet çantam, bir de köfte ekmek.|My tools, and a meatball sandwich.|Mein Werkzeug und ein Frikadellenbrot.|Mis herramientas y un bocadillo.",
 "Boruların içinde insanlar var. Hepsini sıktım.|There are people in the pipes. I tightened them all.|In den Rohren sind Menschen. Ich habe alle festgezogen.|Hay gente en las tuberías. Las apreté todas."],
# FENERCİ
["Deniz kudurdu bu gece. Bir oda ver bana.|The sea has gone mad tonight. Give me a room.|Die See tobt heute Nacht. Gib mir ein Zimmer.|El mar está loco esta noche. Dame una habitación.",
 "Yakup kaptan. Fenerin bekçisiyim.|Captain Yakup. I keep the lighthouse.|Kapitän Yakup. Ich hüte den Leuchtturm.|Capitán Yakup. Cuido el faro.",
 "Fırtına geçsin, giderim.|I'll go when the storm does.|Wenn der Sturm geht, gehe ich.|Me iré cuando pase la tormenta.",
 "Yürüdüm. Fenerim yolu gösterdi.|I walked. My lantern showed me the way.|Ich bin gelaufen. Meine Laterne wies den Weg.|Vine andando. Mi farol me guio.",
 "Halat, tütün, kuru balık.|Rope, tobacco, dried fish.|Seil, Tabak, Trockenfisch.|Cuerda, tabaco y pescado seco.",
 "Feneri söndürdüm. Şimdi hepsi karaya çıkıyor.|I put out the light. Now they're all coming ashore.|Ich habe das Licht gelöscht. Jetzt kommen sie an Land.|Apagué el faro. Ahora todos vienen a tierra."]]
O = {
"op_floor": "Kaçıncı kata çıkıyoruz efendim?|Which floor, please?|Welche Etage, bitte?|¿A qué piso, por favor?",
"op_up": "Yukarı çıkıyoruz. Lütfen kapıya yaslanmayın.|Going up. Please don't lean on the doors.|Es geht nach oben. Bitte nicht an die Tür lehnen.|Subimos. No se apoyen en las puertas.",
"op_night": "İyi geceler efendim. İyi uykular.|Good night. Sleep well.|Gute Nacht. Schlafen Sie gut.|Buenas noches. Que descanse.",
"op_fear": "Aman Tanrım! Bu insan değil! Flaşı çek, çabuk!|Oh my God! That's not human! Use the flash, quick!|Oh Gott! Das ist kein Mensch! Den Blitz, schnell!|¡Dios mío! ¡Eso no es humano! ¡El flash, rápido!",
"op_thanks": "Sağ olun. Az kalsın ölüyordum.|Thank you. I almost died in there.|Danke. Ich wäre fast gestorben.|Gracias. Casi me muero ahí dentro.",
"op_sick": "Başım... Başım çatlıyor. İçeride bir şey kıpırdıyor.|My head... My head is splitting. Something is moving in there.|Mein Kopf... Mein Kopf platzt. Da bewegt sich etwas.|Mi cabeza... Me estalla la cabeza. Algo se mueve dentro.",
"op_new": "Merhaba, yeni asansörcü benim. Eskisine ne oldu?|Hello, I'm the new elevator operator. What happened to the last one?|Hallo, ich bin der neue Liftboy. Was ist mit dem alten passiert?|Hola, soy el nuevo ascensorista. ¿Qué le pasó al anterior?",
"burst_m": "Kafam! Kafam açılıyor! Yardım edin!|My head! My head is opening! Help me!|Mein Kopf! Er geht auf! Hilfe!|¡Mi cabeza! ¡Se está abriendo! ¡Ayuda!",
"burst_f": "Hayır! Çıkıyor! Kafamdan çıkıyor!|No! It's coming out! It's coming out of my head!|Nein! Es kommt raus! Aus meinem Kopf!|¡No! ¡Está saliendo! ¡Sale de mi cabeza!",
"m_0": "Kapıyı aç.|Open the door.|Mach die Tür auf.|Abre la puerta.",
"m_1": "İçeride olduğunu biliyorum.|I know you're in there.|Ich weiß, dass du da drin bist.|Sé que estás ahí dentro.",
"m_2": "Oda servisi.|Room service.|Zimmerservice.|Servicio de habitaciones.",
"m_3": "Arkadaşların çok lezzetliydi.|Your friends were delicious.|Deine Freunde waren köstlich.|Tus amigos estaban deliciosos."}
D = {f"c{c}_{Q[i]}": s.split("|") for c, r in enumerate(T) for i, s in enumerate(r)}
D.update({k: v.split("|") for k, v in O.items()})
assert all(len(v) == 4 for v in D.values()), [k for k, v in D.items() if len(v) != 4]
json.dump(D, open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "lang", "lines.json"), "w"), ensure_ascii=False, indent=0)
print(len(D), "satır")
