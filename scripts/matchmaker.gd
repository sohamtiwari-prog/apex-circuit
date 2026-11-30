class_name Matchmaker
extends Node
## Quick match (Friends > Online > Race anyone): finds a game strangers are
## hosting, or says there isn't one so this phone hosts it.
##
## Hosts waiting for drivers post an advert on the first free public MQTT
## broker (Net.PUBLIC_BROKERS[0]), retained under
##   apexcircuit/v1/mm/p<protocol>/<room code>
## and refresh it every few seconds; when the race starts (or the host goes)
## the advert is cleared. A searcher subscribes to all of them for a moment,
## ignores stale ones (a host that vanished without clearing), full ones and
## other versions (the protocol is in the topic), and joins the game with the
## most drivers still waiting.

signal found(code: String)          # "" when there's nothing to join

const LOOK := 2.5                   # seconds listening for adverts
const FRESH := 25                   # an advert older than this (s) is a host that's gone
const MAX_PLAYERS := 12

var url := ""
var _mq: MqttLink
var _t := 0.0
var _ads := {}
var _searching := false
var _advert := {}                   # host: what we're advertising ({} = nothing)
var _ad_t := 0.0
var _topic := ""


var proto := 0                     # the game protocol (Net.PROTOCOL): only games we can join


func prefix() -> String:
	return "apexcircuit/v1/mm/p%d/" % proto


func _ready() -> void:
	if url == "":
		var net: Node = get_node_or_null("/root/Net")
		url = String(net.public_brokers[0]) if net != null else ""


## Looks for a game to join; answers with found(code).
func search() -> void:
	_ads.clear()
	_searching = true
	_t = 0.0
	_open("apex-mm-" + str(randi() % 1000000))


## Host: keep this game's advert up (call again when the player count
## changes); stop_advert() takes it down.
func advertise(code: String, players: int, track: String) -> void:
	_advert = {"room": code, "n": players, "max": MAX_PLAYERS, "track": track}
	_topic = prefix() + code
	if _mq == null:
		_open("apex-mh-" + code)
	_ad_t = 0.0


func stop_advert() -> void:
	if _mq != null and _mq.is_ready() and _topic != "":
		_mq.publish(_topic, PackedByteArray(), true)      # (empty + retained: cleared)
	_advert = {}


func _open(cid: String) -> void:
	if _mq != null:
		_mq.close()
	_mq = MqttLink.new()
	_mq.ready.connect(func():
		if _searching:
			_mq.subscribe(prefix() + "+"))
	_mq.message.connect(_on_message)
	if not _mq.open(url, cid):
		_finish_search()


func _on_message(topic: String, payload: PackedByteArray) -> void:
	if not _searching or payload.is_empty():
		return
	var ad: Variant = JSON.parse_string(payload.get_string_from_utf8())
	if ad is Dictionary:
		_ads[topic] = ad


func _process(delta: float) -> void:
	if _mq == null:
		return
	_mq.poll(delta)
	if _searching:
		_t += delta
		if _t > LOOK + (4.0 if not _mq.is_ready() else 0.0):
			_finish_search()
	elif not _advert.is_empty() and _mq.is_ready():
		_ad_t -= delta
		if _ad_t <= 0.0:
			_ad_t = 5.0
			var ad := _advert.duplicate()
			ad["t"] = int(Time.get_unix_time_from_system())
			_mq.publish(_topic, JSON.stringify(ad).to_utf8_buffer(), true)


func _finish_search() -> void:
	_searching = false
	var now := int(Time.get_unix_time_from_system())
	var best := ""
	var most := -1
	for k in _ads:
		var ad: Dictionary = _ads[k]
		var n := int(ad.get("n", 0))
		if absi(now - int(ad.get("t", 0))) > FRESH or n >= int(ad.get("max", MAX_PLAYERS)) or n < 1:
			continue
		if n > most:
			most = n
			best = String(ad.get("room", ""))
	if _advert.is_empty() and _mq != null:
		_mq.close()
		_mq = null
	found.emit(best)


func _exit_tree() -> void:
	stop_advert()
	if _mq != null:
		# (One last poll sends the clearing message before the socket goes.)
		_mq.poll(0.0)
		_mq.close()
