class_name NetDiscovery
extends RefCounted
## 局域网房间发现（docs/联机设计.md §2）：房主每 discovery_interval_ms 广播一次房间信息，搜索方监听 discovery_port。
## macOS 上发往 255.255.255.255 只走默认网卡，所以另外按每块网卡的 IPv4 地址发定向广播：
##   169.254.x.x（雷电网桥 / 链路本地）按 /16 → 169.254.255.255；其余按 /24 → a.b.c.255（估：家用路由器多为 /24）。
## 搜不到时界面提供手动输入 IP（NetSession.join 直接连）。

const MAGIC := "DNFPVP1"

var cfg: Dictionary = {}
var rooms := {}            # ip -> {info..., "last_ms"}
var _sock := PacketPeerUDP.new()
var _hosting := false
var _listening := false
var _next_ms := 0.0
var _room_info := {}
var dest_override := ""    # 测试用：只发到这个地址（127.0.0.1）


func _init() -> void:
	cfg = NetSession.load_config()


func _port() -> int:
	return int(cfg.get("discovery_port", 47870))


## 房主：开始广播。info 至少含 name / ver / enet_port。
func start_host(info: Dictionary) -> void:
	stop()
	_room_info = info.duplicate()
	_room_info["magic"] = MAGIC
	_sock.set_broadcast_enabled(true)
	_sock.bind(0)
	_hosting = true
	_next_ms = 0.0


## 搜索方：开始监听。
func start_search() -> Error:
	stop()
	rooms.clear()
	var err := _sock.bind(_port(), "*")
	_listening = err == OK
	return err


func stop() -> void:
	_sock.close()
	_sock = PacketPeerUDP.new()
	_hosting = false
	_listening = false


func update_room(info: Dictionary) -> void:
	_room_info = info.duplicate()
	_room_info["magic"] = MAGIC


func poll(now_ms: float) -> void:
	if _hosting and now_ms >= _next_ms:
		_next_ms = now_ms + float(cfg.get("discovery_interval_ms", 1000))
		var data := JSON.stringify(_room_info).to_utf8_buffer()
		for addr in broadcast_targets():
			_sock.set_dest_address(addr, _port())
			_sock.put_packet(data)
	if _listening:
		while _sock.get_available_packet_count() > 0:
			var b := _sock.get_packet()
			var ip := _sock.get_packet_ip()
			var d = JSON.parse_string(b.get_string_from_utf8())
			if d is Dictionary and String(d.get("magic", "")) == MAGIC:
				d["last_ms"] = now_ms
				d["ip"] = ip
				rooms[ip] = d
		for ip in rooms.keys():
			if now_ms - float(rooms[ip]["last_ms"]) > float(cfg.get("room_expire_ms", 3500)):
				rooms.erase(ip)


func room_list() -> Array:
	var out: Array = rooms.values()
	out.sort_custom(func(a, b): return String(a.get("name", "")) < String(b.get("name", "")))
	return out


func broadcast_targets() -> Array:
	if dest_override != "":
		return [dest_override]
	var out: Array = ["255.255.255.255"]
	for a in local_ipv4():
		var p: PackedStringArray = a.split(".")
		var t := ("169.254.255.255" if a.begins_with("169.254.") else "%s.%s.%s.255" % [p[0], p[1], p[2]])
		if not t in out:
			out.append(t)
	return out


## 本机非回环 IPv4 地址（房间界面显示给对方手动输入用）。
static func local_ipv4() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127."):
			continue
		out.append(a)
	return out
