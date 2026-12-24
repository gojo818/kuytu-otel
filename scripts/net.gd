extends Node
## Ağ katmanı. Aynı oyun protokolü üç taşıyıcıda çalışır:
##  - "mqtt": internet, oda kodu ile (PC <-> mobil)
##  - "lan" : yerel ağ, ENet
##  - "solo": tek kişilik
## Kurucu (host) oyunun hakemidir.
signal packet(from: int, type: String, data: Variant)
signal status(text: String)
signal joined()
signal lobby_changed()
signal match_started(seed_value: int)
signal match_ended()
signal closed(reason: String)
signal lan_found(ip: String, info: String)

const PROTO := 3
const MAX_PLAYERS := 6
const LAN_PORT := 24680
const ALPHA := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
## Kodun ilk harfi hangi aktarıcının kullanıldığını söyler.
const BROKERS := {"A": "wss://broker.emqx.io:8084/mqtt", "B": "wss://broker.hivemq.com:8884/mqtt"}
const HOST_ONLY := ["lobby", "deny", "world", "mon", "ev"]

var mode := ""
var is_host := false
var my_id := 0
var host_id := 0
var code := ""
var players := {}  # id -> [ad, renk]
var in_game := false
var game_seed := 0
var in_lobby := false
var _seen := {}
var _link: MqttLink
var _enet: ENetMultiplayerPeer
var _udp: PacketPeerUDP
var _scan: PacketPeerUDP
var _t_lobby := 0.0
var _t_hello := 0.0
var _join_start := 0
var _tries: Array = []
var _key := PackedByteArray()
var _aes := AESContext.new()
var _cr := Crypto.new()

## Oda koduyla şifreleme: aktarıcıdaki rastgele dinleyiciler ses ve veriyi düz okuyamaz.
func _seal(b: PackedByteArray) -> PackedByteArray:
	var pad := 16 - b.size() % 16
	for i in pad: b.append(pad)
	var iv := _cr.generate_random_bytes(16)
	_aes.start(AESContext.MODE_CBC_ENCRYPT, _key, iv)
	var o := iv + _aes.update(b)
	_aes.finish()
	return o

func _unseal(b: PackedByteArray) -> PackedByteArray:
	if b.size() < 32 or b.size() % 16 != 0 or b.size() > 40000: return PackedByteArray()
	_aes.start(AESContext.MODE_CBC_DECRYPT, _key, b.slice(0, 16))
	var o := _aes.update(b.slice(16))
	_aes.finish()
	var pad := o[o.size() - 1]
	if pad < 1 or pad > 16: return PackedByteArray()
	return o.slice(0, o.size() - pad)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _reset(m: String, host: bool) -> void:
	leave()
	mode = m
	is_host = host
	my_id = randi_range(1000, 0x7ffffff0)
	host_id = my_id if host else 0
	players = {my_id: [Cfg.player_name, Cfg.color]} if host else {}
	_join_start = Time.get_ticks_msec()

func start_solo() -> void:
	_reset("solo", true)
	in_lobby = true
	begin_match()

func host_online() -> void:
	_reset("mqtt", true)
	_tries = ["X"] if Cfg.broker != "" else ["A", "B"]
	_next_broker()

func _next_broker() -> void:
	if _tries.is_empty():
		_close("Çevrimiçi aktarıcıya bağlanılamadı. İnternetini kontrol et ya da Yerel Ağ modunu dene.")
		return
	code = _tries.pop_front()
	var b := Crypto.new().generate_random_bytes(5)
	for x in b: code += ALPHA[x % 32]
	status.emit("Oda açılıyor...")
	_open_link()

func join_online(c: String) -> void:
	c = c.strip_edges().to_upper()
	_reset("mqtt", false)
	code = c
	if c.length() != 6 or not (BROKERS.has(c[0]) or (c[0] == "X" and Cfg.broker != "")):
		_close("Oda kodu geçersiz.")
		return
	status.emit("Odaya bağlanılıyor...")
	_open_link()

func _open_link() -> void:
	_link = MqttLink.new()
	_key = ("kuytu-anahtar:" + code).sha256_buffer()
	_link.message.connect(func(b: PackedByteArray) -> void: _receive(_unseal(b)))
	_link.open(Cfg.broker if code[0] == "X" else BROKERS[code[0]], "kuytu/%d/%s" % [PROTO, ("kuytu:" + code).sha256_text().left(24)])

func host_lan() -> void:
	_reset("lan", true)
	_enet = ENetMultiplayerPeer.new()
	if _enet.create_server(LAN_PORT, MAX_PLAYERS + 2) != OK:
		_close(tr("Yerel oda açılamadı (port %d kullanımda olabilir).") % LAN_PORT)
		return
	_udp = PacketPeerUDP.new()
	_udp.bind(LAN_PORT + 1)
	code = lan_ip()
	in_lobby = true
	joined.emit()

func join_lan(ip: String) -> void:
	_reset("lan", false)
	_enet = ENetMultiplayerPeer.new()
	if _enet.create_client(ip.strip_edges(), LAN_PORT) != OK:
		_close("Adrese bağlanılamadı.")
		return
	code = ip
	status.emit("Bağlanılıyor...")

func scan_lan(on: bool) -> void:
	_scan = null
	if on:
		_scan = PacketPeerUDP.new()
		_scan.set_broadcast_enabled(true)
		_scan.bind(0)
		_t_hello = 0

func lan_ip() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32)): return a
	return "127.0.0.1"

func leave() -> void:
	if mode != "" and mode != "solo" and my_id != 0: send("bye", null)
	if _enet:
		_enet.poll()
		_enet.close()
	if _link: _link.close()
	_enet = null
	_link = null
	_udp = null
	mode = ""
	is_host = false
	in_lobby = false
	in_game = false
	players = {}
	_seen = {}

func _close(why: String) -> void:
	leave()
	closed.emit(why)

func begin_match() -> void:
	if not is_host or in_game: return
	game_seed = randi() & 0x7fffffff
	in_game = true
	_send_lobby()
	match_started.emit(game_seed)

func end_match() -> void:
	if not is_host or not in_game: return
	in_game = false
	_send_lobby()
	match_ended.emit()

func _send_lobby() -> void:
	_t_lobby = 1.0
	send("lobby", [players, in_game, game_seed])

func send(type: String, data: Variant, reliable := true) -> void:
	if mode == "solo" or mode == "": return
	var b := var_to_bytes([PROTO, my_id, type, data])
	if _link: _link.publish(_seal(b))
	elif _enet: _enet_put(b, 0, reliable)

func _enet_put(b: PackedByteArray, target: int, reliable: bool) -> void:
	if _enet.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED: return
	_enet.set_target_peer(target)
	_enet.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if reliable else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
	_enet.put_packet(b)

func _process(d: float) -> void:
	if _scan: _poll_scan(d)
	if mode == "" or mode == "solo": return
	if _link:
		var was := _link.ready
		var l := _link
		l.poll()
		if _link != l: return  # paket işlenirken kapandı
		if l.failed:
			if is_host and not in_lobby: _next_broker()
			else: _close("Bağlantı koptu." if in_lobby else "Çevrimiçi aktarıcıya bağlanılamadı.")
			return
		if l.ready and not was and is_host:
			in_lobby = true
			joined.emit()
	elif _enet:
		_enet.poll()
		while _enet and _enet.get_available_packet_count() > 0:
			var peer := _enet.get_packet_peer()
			var rel := _enet.get_packet_mode() == MultiplayerPeer.TRANSFER_MODE_RELIABLE
			var b := _enet.get_packet()
			_receive(b)
			if is_host and _enet: _enet_put(b, -peer, rel)
		if _enet == null: return
		if _udp and is_host:
			while _udp.get_available_packet_count() > 0:
				if _udp.get_packet().get_string_from_utf8() == "KUYTU?" and not in_game:
					_udp.set_dest_address(_udp.get_packet_ip(), _udp.get_packet_port())
					_udp.put_packet(("KUYTU!%s (%d/%d)" % [Cfg.player_name, players.size(), MAX_PLAYERS]).to_utf8_buffer())
	var now := Time.get_ticks_msec()
	if is_host:
		if not in_lobby: return
		_t_lobby -= d
		if _t_lobby <= 0: _send_lobby()
		for id in players.keys():
			if id != my_id and now - _seen.get(id, now) > 9000: _drop(id)
	else:
		_t_hello -= d
		if _t_hello <= 0:
			_t_hello = 1.0
			send("alive" if in_lobby else "hello", null if in_lobby else [Cfg.player_name, Cfg.color])
		if not in_lobby and now - _join_start > 14000: _close("Oda bulunamadı. Kodu ve bağlantını kontrol et.")
		elif in_lobby and now - _seen.get(host_id, now) > 11000: _close("Oda kurucusuyla bağlantı koptu.")

func _poll_scan(d: float) -> void:
	_t_hello -= d
	if _t_hello <= 0:
		_t_hello = 1.0
		_scan.set_dest_address("255.255.255.255", LAN_PORT + 1)
		_scan.put_packet("KUYTU?".to_utf8_buffer())
	while _scan.get_available_packet_count() > 0:
		var s := _scan.get_packet().get_string_from_utf8()
		if s.begins_with("KUYTU!"): lan_found.emit(_scan.get_packet_ip(), s.substr(6).left(40))

func _drop(id: int) -> void:
	players.erase(id)
	_seen.erase(id)
	lobby_changed.emit()
	_send_lobby()

func _clean_info(v: Variant) -> Array:
	if typeof(v) != TYPE_ARRAY or v.size() != 2 or typeof(v[0]) != TYPE_STRING or typeof(v[1]) != TYPE_INT: return []
	var n: String = v[0].strip_edges().strip_escapes().left(14)
	return [n if n != "" else "Bellboy", clampi(v[1], 0, Cfg.COLORS.size() - 1)]

func _receive(b: PackedByteArray) -> void:
	if b.size() < 8 or b.size() > 32768 or b.decode_u32(0) & 0xff != TYPE_ARRAY: return
	var m: Variant = bytes_to_var(b)
	if typeof(m) != TYPE_ARRAY or m.size() != 4 or typeof(m[1]) != TYPE_INT or typeof(m[2]) != TYPE_STRING: return
	var from: int = m[1]
	var type: String = m[2]
	var data: Variant = m[3]
	if from == my_id: return
	if typeof(m[0]) != TYPE_INT or m[0] != PROTO:
		if is_host and type == "hello": send("deny", [from, "Oyun sürümleri farklı."])
		return
	if type in HOST_ONLY:
		if is_host: return
		if host_id != 0 and from != host_id: return
	_seen[from] = Time.get_ticks_msec()
	match type:
		"hello":
			if not is_host or not in_lobby: return
			var info := _clean_info(data)
			if info.is_empty(): return
			if not players.has(from):
				if in_game: send("deny", [from, "Bu odada oyun başlamış. Bitince tekrar dene."])
				elif players.size() >= MAX_PLAYERS: send("deny", [from, "Oda dolu."])
				else:
					players[from] = info
					Sfx.play("ui")
					lobby_changed.emit()
			_send_lobby()
		"deny":
			if not in_lobby and typeof(data) == TYPE_ARRAY and data.size() == 2 and typeof(data[0]) == TYPE_INT and data[0] == my_id: _close(str(data[1]).left(80))
		"lobby":
			if typeof(data) != TYPE_ARRAY or data.size() != 3 or typeof(data[0]) != TYPE_DICTIONARY or typeof(data[1]) != TYPE_BOOL or typeof(data[2]) != TYPE_INT: return
			if not data[0].has(my_id):
				if in_lobby: _close("Odadan çıkarıldın.")
				return
			host_id = from
			var np := {}
			for id in data[0]:
				var inf := _clean_info(data[0][id])
				if typeof(id) == TYPE_INT and not inf.is_empty() and np.size() < MAX_PLAYERS: np[id] = inf
			players = np
			if not in_lobby:
				in_lobby = true
				joined.emit()
			lobby_changed.emit()
			if data[1] and not in_game:
				in_game = true
				game_seed = data[2]
				match_started.emit(game_seed)
			elif not data[1] and in_game:
				in_game = false
				match_ended.emit()
		"bye":
			if is_host and players.has(from): _drop(from)
			elif not is_host and from == host_id and in_lobby: _close("Kurucu odayı kapattı.")
		"alive": pass
		_:
			if in_game and players.has(from): packet.emit(from, type, data)
