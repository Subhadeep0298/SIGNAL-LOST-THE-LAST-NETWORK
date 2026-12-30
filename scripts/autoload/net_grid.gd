## The city communication network (Milestone 5): nodes you build across the
## districts, their power and condition, the backbone links between them,
## routing, congestion, interference, faults, and what a connected
## settlement gives back. The Chapter 1 tower and its Harbor link are not
## touched; the workshop hub is a separate backbone radio on the same tower.
extends Node

signal changed

const SIM_STEP_MIN := 10.0
const MAX_CATCHUP_MIN := 7.0 * 1440.0
const EARLY_WARNING := 35.0

var hub_installed := false
## id -> {condition, fault, fault_known, battery_wh, solar_up, batt_up, power, channel, down}
var nodes: Dictionary = {}
var last_minutes := 0.0
var last_day := -1
var warned: Dictionary = {}

var _cache: Dictionary = {}
var _tick := 0.0
var _last_online_sig := ""

func _ready() -> void:
	EventBus.weather_changed.connect(func(_s): _invalidate(true))
	EventBus.network_changed.connect(func(): _invalidate(false))
	EventBus.power_changed.connect(_on_power_changed)

func reset_new_game() -> void:
	hub_installed = false
	nodes = {}
	last_minutes = GameState.game_minutes
	last_day = GameState.day()
	warned = {}
	_cache = {}
	_last_online_sig = ""

func _invalidate(geometry: bool) -> void:
	if geometry:
		_cache.clear()
	else:
		for k in _cache.keys():
			if not String(k).begins_with("pr1|"):
				_cache.erase(k)

var _hub_was_online := false
func _on_power_changed() -> void:
	var on := hub_installed and NetworkManager.tower_online()
	if on != _hub_was_online:
		_hub_was_online = on
		_status_changed()

# ------------------------------------------------------------ nodes

func is_built(id: String) -> bool:
	if id == "hub":
		return hub_installed
	return nodes.has(id)

func site_unlocked(id: String) -> bool:
	var s := NetSites.site(id)
	if s.is_empty():
		return false
	if id == "hub":
		return NetworkManager.tower_repaired()
	return hub_installed and Travel.unlocked(String(s["district"]))

func node_state(id: String) -> Dictionary:
	if id == "hub":
		return {"condition": 100.0, "fault": "", "fault_known": true, "power": hub_power, "channel": hub_channel}
	return nodes.get(id, {})

var hub_power := "normal"
var hub_channel := 1

func pos(id: String) -> Vector2:
	if id == "hub":
		return NetworkManager.tower_pos()
	return NetSites.site(id).get("pos", Vector2.ZERO)

func height(id: String) -> float:
	if id == "hub":
		return float(NetworkManager.tower_config.get("height", 15.0)) + 2.0
	return float(NetSites.site(id).get("height", 10.0))

func power_level(id: String) -> String:
	return String(node_state(id).get("power", "normal"))

func channel(id: String) -> int:
	return int(node_state(id).get("channel", 1))

func tx_w(id: String) -> float:
	return float(NetSites.POWER_LEVELS.get(power_level(id), 0.5))

func draw_w(id: String) -> float:
	if not is_built(id):
		return 0.0
	return float(NetSites.kind_def(id)["base_w"]) + tx_w(id) * NetSites.TX_DRAW_PER_W

## Extra load on the workshop's TOWER circuit for the backbone radio.
func hub_draw_w() -> float:
	return draw_w("hub") if hub_installed else 0.0

func power_source(id: String) -> String:
	return String(NetSites.kind_def(id).get("power", "local"))

func solar_capacity_w(id: String) -> float:
	if power_source(id) != "solar":
		return 0.0
	return float(NetSites.kind_def(id)["solar_w"]) + NetSites.UPGRADE_SOLAR_W * int(node_state(id).get("solar_up", 0))

func battery_capacity(id: String) -> float:
	if power_source(id) != "solar":
		return 0.0
	return float(NetSites.kind_def(id)["battery_wh"]) + NetSites.UPGRADE_BATTERY_WH * int(node_state(id).get("batt_up", 0))

func battery_wh(id: String) -> float:
	return float(node_state(id).get("battery_wh", 0.0))

func battery_percent(id: String) -> float:
	var cap := battery_capacity(id)
	return clampf(battery_wh(id) / cap * 100.0, 0.0, 100.0) if cap > 0.0 else 0.0

func solar_now_w(id: String, minutes: float = -1.0) -> float:
	if minutes < 0.0:
		minutes = GameState.game_minutes
	return solar_capacity_w(id) * float(ResourceManager.weather_params()["solar"]) * NetSites.daylight_at(minutes)

## Hours the battery lasts with no sun at the current draw.
func hours_left(id: String) -> float:
	var d := draw_w(id)
	return battery_wh(id) / d if d > 0.0 else 999.0

func condition(id: String) -> float:
	return float(node_state(id).get("condition", 100.0))

func fault(id: String) -> String:
	return String(node_state(id).get("fault", ""))

func fault_known(id: String) -> bool:
	return bool(node_state(id).get("fault_known", false))

func powered(id: String) -> bool:
	if not is_built(id):
		return false
	match power_source(id):
		"workshop":
			return NetworkManager.tower_online()
		"solar":
			return not bool(node_state(id).get("down", false)) and battery_wh(id) > 0.0
	return true

func online(id: String) -> bool:
	return is_built(id) and powered(id) and fault(id) == ""

# ------------------------------------------------------------ radio links

func _pr1(a: String, b: String) -> float:
	## Received power (dBm) at b for 1 W from a, both omni backbone antennas.
	var key := "pr1|%s|%s|%.0f" % [a, b, height("hub")]
	if _cache.has(key):
		return _cache[key]
	var tx := {"pos": pos(a), "height": height(a), "power_w": 1.0,
		"antenna": {"gain_dbi": float(NetSites.kind_def(a)["gain"])}, "freq_mhz": NetSites.FREQ_MHZ}
	var rx := {"pos": pos(b), "height": height(b), "antenna": {"gain_dbi": float(NetSites.kind_def(b)["gain"])},
		"bandwidth_hz": NetSites.BANDWIDTH_HZ, "noise_figure_db": noise_figure(b)}
	var lb := SignalSimulator.link_budget(tx, rx)
	_cache[key] = float(lb["pr_dbm"])
	_cache["noise|%s" % b] = float(lb["noise_dbm"])
	return _cache[key]

func noise_figure(id: String) -> float:
	var nf := float(NetSites.kind_def(id).get("nf", 6.0))
	if id == "hub":
		nf = maxf(nf - NetworkManager.comm_skill_bonus() * 0.5, 3.0)
	return nf

func noise_dbm(id: String) -> float:
	var key := "noise|%s" % id
	if not _cache.has(key):
		_cache[key] = SignalSimulator.noise_floor(NetSites.BANDWIDTH_HZ, noise_figure(id), pos(id))
	return _cache[key]

func received_dbm(a: String, b: String) -> float:
	return _pr1(a, b) + SignalSimulator.watts_to_dbm(tx_w(a)) - 30.0

static func db_sum(values: Array) -> float:
	var lin := 0.0
	for v in values:
		lin += pow(10.0, float(v) / 10.0)
	return 10.0 * log10(lin) if lin > 0.0 else -999.0

static func log10(x: float) -> float:
	return log(x) / log(10.0)

## One direction a -> b: signal, noise, interference from other online nodes
## on a's channel, and the result.
func hop(a: String, b: String) -> Dictionary:
	var key := "hop|%s|%s" % [a, b]
	if _cache.has(key):
		return _cache[key]
	var s := received_dbm(a, b)
	var n := noise_dbm(b)
	var parts: Array = []
	var worst := ""
	var worst_db := -999.0
	for x in NetSites.ORDER:
		if x == a or x == b or not online(x) or channel(x) != channel(a):
			continue
		# A node that hears a waits its turn; only "hidden" nodes collide.
		if received_dbm(a, x) - noise_dbm(x) >= NetSites.LINK_SINR:
			continue
		var i := received_dbm(x, b) + NetSites.ACTIVITY_DB
		parts.append(i)
		if i > worst_db:
			worst_db = i
			worst = x
	var interf := db_sum(parts)
	var sinr := s - db_sum([n, interf]) if not parts.is_empty() else s - n
	var out := {"signal": s, "noise": n, "interference": interf, "snr": s - n, "sinr": sinr,
		"interferer": worst if worst_db > n - 3.0 else ""}
	_cache[key] = out
	return out

## Both directions; a hop is as good as its weaker direction.
func link(a: String, b: String) -> Dictionary:
	var key := "link|%s|%s" % [a, b] if a < b else "link|%s|%s" % [b, a]
	if _cache.has(key):
		return _cache[key]
	var ab := hop(a, b)
	var ba := hop(b, a)
	var weak := ab if float(ab["sinr"]) <= float(ba["sinr"]) else ba
	var sinr := float(weak["sinr"])
	var out := {"a": a, "b": b, "sinr": sinr, "snr": minf(float(ab["snr"]), float(ba["snr"])),
		"capacity": NetSites.capacity_for(sinr), "up": sinr >= NetSites.LINK_SINR,
		"interferer": String(weak["interferer"]),
		"interference_db": float(weak["sinr"]) < float(weak["snr"]) - 3.0}
	_cache[key] = out
	return out

# ------------------------------------------------------------ topology

## Routes every online node to the hub along the path with the most
## capacity (fewest hops on a tie), then adds up each settlement's traffic
## along its route.
func topology() -> Dictionary:
	if _cache.has("topo"):
		return _cache["topo"]
	var live: Array = []
	for id in NetSites.ORDER:
		if online(id):
			live.append(id)
	var edges: Array = []
	var adj: Dictionary = {}
	for id in live:
		adj[id] = []
	for i in live.size():
		for j in range(i + 1, live.size()):
			var l := link(live[i], live[j])
			if bool(l["up"]):
				edges.append(l)
				adj[live[i]].append(live[j])
				adj[live[j]].append(live[i])
	var parent: Dictionary = {}
	var width: Dictionary = {}
	var hops: Dictionary = {}
	if live.has("hub"):
		width["hub"] = 9999
		hops["hub"] = 0
		var open: Array = ["hub"]
		var closed: Dictionary = {}
		while not open.is_empty():
			# Widest first (a handful of nodes, so a plain scan is cheapest).
			var bi := 0
			for k in range(1, open.size()):
				var a: String = open[k]
				var b: String = open[bi]
				if int(width[a]) > int(width[b]) or (int(width[a]) == int(width[b]) and int(hops[a]) < int(hops[b])):
					bi = k
			var u: String = open[bi]
			open.remove_at(bi)
			if closed.has(u):
				continue
			closed[u] = true
			for v in adj[u]:
				if closed.has(v):
					continue
				var w := mini(int(width[u]), int(link(u, v)["capacity"]))
				var h := int(hops[u]) + 1
				if not width.has(v) or w > int(width[v]) or (w == int(width[v]) and h < int(hops[v])):
					width[v] = w
					hops[v] = h
					parent[v] = u
					if not open.has(v):
						open.append(v)
	# Traffic on each hop of the tree, then shed load off overloaded hops by
	# moving whole branches to another working link with spare room.
	var load := _tree_load(parent)
	for _pass in 12:
		var best_gain := 0
		var best_move: Array = []
		var base := _overload(parent, load)
		if base == 0:
			break
		for x in parent.keys():
			for y in adj[x]:
				if y == parent[x] or (y != "hub" and not parent.has(y)) or _in_branch(parent, y, x):
					continue
				var trial := parent.duplicate()
				trial[x] = y
				var gain := base - _overload(trial, _tree_load(trial))
				if gain > best_gain:
					best_gain = gain
					best_move = [x, y]
		if best_move.is_empty():
			break
		parent[best_move[0]] = best_move[1]
		load = _tree_load(parent)
	for id in parent.keys():
		var c: String = id
		var n := 0
		while parent.has(c):
			c = parent[c]
			n += 1
		hops[id] = n
	var service: Dictionary = {}
	for sid in NetSites.settlements():
		if not parent.has(sid):
			continue
		var frac := 1.0
		var c: String = sid
		while parent.has(c):
			var cap := int(link(c, parent[c])["capacity"])
			if int(load[c]) > cap:
				frac = minf(frac, float(cap) / float(load[c]))
			c = parent[c]
		service[sid] = frac
	var out := {"live": live, "edges": edges, "parent": parent, "hops": hops, "load": load, "service": service}
	_cache["topo"] = out
	return out

func _tree_load(parent: Dictionary) -> Dictionary:
	var load: Dictionary = {}     # child id -> channels carried on the hop to its parent
	for id in parent.keys():
		load[id] = 0
	for sid in NetSites.settlements():
		if not parent.has(sid):
			continue
		var users := int(NetSites.site(sid).get("users", 0))
		var c: String = sid
		var guard := 0
		while parent.has(c) and guard < 32:
			load[c] = int(load[c]) + users
			c = parent[c]
			guard += 1
	return load

## Channels over capacity, summed over every hop of the tree.
func _overload(parent: Dictionary, load: Dictionary) -> int:
	var total := 0
	for id in parent.keys():
		total += maxi(int(load[id]) - int(link(id, parent[id])["capacity"]), 0)
	return total

## True if node y sits in the branch hanging below x (so x can't move under y).
func _in_branch(parent: Dictionary, y: String, x: String) -> bool:
	var c := y
	var guard := 0
	while guard < 32:
		if c == x:
			return true
		if not parent.has(c):
			return false
		c = parent[c]
		guard += 1
	return true

func connected(id: String) -> bool:
	if id == "hub":
		return online("hub")
	return topology()["parent"].has(id)

func route(id: String) -> Array:
	var p: Dictionary = topology()["parent"]
	var out: Array = [id]
	var c := id
	while p.has(c):
		c = p[c]
		out.append(c)
	return out if connected(id) else []

func service(id: String) -> float:
	return float(topology()["service"].get(id, 0.0))

func connected_settlements() -> Array:
	var out: Array = []
	for sid in NetSites.settlements():
		if connected(sid):
			out.append(sid)
	return out

## Settlements whose traffic passes through this node (itself included).
func served_by(id: String) -> Array:
	var out: Array = []
	for sid in connected_settlements():
		if route(sid).has(id):
			out.append(sid)
	return out

func hop_load(id: String) -> int:
	return int(topology()["load"].get(id, 0))

func hop_capacity(id: String) -> int:
	var p: Dictionary = topology()["parent"]
	return int(link(id, p[id])["capacity"]) if p.has(id) else 0

func congested(id: String) -> bool:
	return hop_load(id) > hop_capacity(id) and topology()["parent"].has(id)

## Best usable hop from this node (for the map and inspector).
func best_link(id: String) -> Dictionary:
	var best := {}
	for x in NetSites.ORDER:
		if x == id or not online(x) or not online(id):
			continue
		var l := link(id, x)
		if best.is_empty() or float(l["sinr"]) > float(best["sinr"]):
			best = l
	return best

## What a node is doing, in one word and a plain sentence.
func status(id: String) -> Dictionary:
	if not is_built(id):
		if not site_unlocked(id):
			return {"state": "locked", "text": "Site not reachable yet."}
		return {"state": "site", "text": "Nothing built here yet."}
	if fault(id) != "":
		if fault_known(id):
			return {"state": "fault", "text": "Down: %s." % String(NetSites.FAULTS[fault(id)]["name"]).to_lower()}
		return {"state": "fault", "text": "Down: no response. Go and look at it to find the fault."}
	if not powered(id):
		if power_source(id) == "workshop":
			return {"state": "power", "text": "No power: switch on the TOWER circuit at the workshop."}
		return {"state": "power", "text": "Battery flat. It restarts once the sun brings it to %d%%." % int(NetSites.RESTART_FRACTION * 100)}
	if not connected(id):
		return {"state": "isolated", "text": "On, but no hop to the network is good enough (needs %.0f dB)." % NetSites.LINK_SINR}
	if congested(id):
		return {"state": "busy", "text": "Online, but the hop toward the workshop is overloaded (%d of %d channels)." % [hop_load(id), hop_capacity(id)]}
	return {"state": "online", "text": "Online, %d hop%s from the workshop." % [route(id).size() - 1, "" if route(id).size() == 2 else "s"]}

# ------------------------------------------------------------ actions

func _here(id: String) -> bool:
	var d := String(NetSites.site(id).get("district", ""))
	if d == "home":
		return Travel.area() == Travel.HOME
	return Travel.area() == d

func is_here(id: String) -> bool:
	return _here(id)

func build_cost(id: String) -> Dictionary:
	return NetSites.BUILD.get(NetSites.kind_of(id), {})

func can_build(id: String) -> Dictionary:
	if is_built(id):
		return {"ok": false, "reason": "Already built."}
	if id != "hub" and not hub_installed:
		return {"ok": false, "reason": "Install the backbone radio at the workshop hub first."}
	if not site_unlocked(id):
		return {"ok": false, "reason": "This site isn't reachable yet."}
	if not _here(id):
		return {"ok": false, "reason": "Go to %s to build it." % _place_name(id)}
	if not InventoryManager.has_all(build_cost(id)):
		return {"ok": false, "reason": "Missing parts."}
	if needs_mast(id) and ResourceManager.mast_work_blocker() != "":
		return {"ok": false, "reason": ResourceManager.mast_work_blocker()}
	return {"ok": true}

## Relays and repeaters sit up masts: no climbing in a gale.
func needs_mast(id: String) -> bool:
	var k := NetSites.kind_of(id)
	return k == "relay" or k == "repeater"

func _place_name(id: String) -> String:
	var d := String(NetSites.site(id).get("district", ""))
	if d == "home":
		return "the workshop"
	var dd: DistrictData = Data.district(d)
	return dd.display_name if dd else d

func place_name(id: String) -> String:
	return _place_name(id)

func build(id: String) -> Dictionary:
	var c := can_build(id)
	if not c["ok"]:
		return c
	InventoryManager.consume_all(build_cost(id))
	if id == "hub":
		hub_installed = true
		GameState.set_flag("net_hub_installed")
	else:
		nodes[id] = {"condition": 100.0, "fault": "", "fault_known": true, "battery_wh": NetSites.kind_def(id)["battery_wh"] * 0.6,
			"solar_up": 0, "batt_up": 0, "power": "normal", "channel": _suggest_channel(id), "down": false}
		GameState.set_flag("net_built_" + id)
	GameState.add_xp("networking", 40)
	GameState.add_xp("repair", 15)
	AudioManager.play_sfx("build_complete", -4.0)
	EventBus.toast.emit("%s is up." % NetSites.site(id)["name"], "success")
	_status_changed()
	return {"ok": true}

## The channel least used by nodes that this one would hear strongly.
func _suggest_channel(id: String) -> int:
	var score := {1: 0.0, 2: 0.0, 3: 0.0}
	for x in NetSites.ORDER:
		if x == id or not is_built(x):
			continue
		var p := _pr1(x, id) + SignalSimulator.watts_to_dbm(tx_w(x)) - 30.0
		score[channel(x)] = float(score[channel(x)]) + pow(10.0, p / 10.0)
	var best := 1
	for ch in NetSites.CHANNELS:
		if float(score[ch]) < float(score[best]):
			best = ch
	return best

## Power and channel can be changed from anywhere for a node the network
## can reach (or the hub); otherwise you have to be there.
func can_configure(id: String) -> bool:
	return is_built(id) and (id == "hub" or _here(id) or connected(id))

func set_power(id: String, level: String) -> bool:
	if not NetSites.POWER_LEVELS.has(level) or not can_configure(id):
		return false
	if id == "hub":
		hub_power = level
	else:
		nodes[id]["power"] = level
	_status_changed(true)
	EventBus.power_changed.emit()
	return true

func set_channel(id: String, ch: int) -> bool:
	if not NetSites.CHANNELS.has(ch) or not can_configure(id):
		return false
	if id == "hub":
		hub_channel = ch
	else:
		nodes[id]["channel"] = ch
	_status_changed(true)
	return true

func service_cost() -> Dictionary:
	return {"mechanical_parts": 1} if NpcManager.has_perk("infrastructure_repair") else NetSites.SERVICE_COST

func service_node(id: String) -> Dictionary:
	if id == "hub" or not is_built(id):
		return {"ok": false, "reason": "Nothing to service."}
	if not _here(id):
		return {"ok": false, "reason": "Go to %s to service it." % _place_name(id)}
	if not InventoryManager.has_all(service_cost()):
		return {"ok": false, "reason": "Missing parts."}
	InventoryManager.consume_all(service_cost())
	nodes[id]["condition"] = 100.0
	warned.erase(id)
	GameState.add_xp("repair", 10)
	AudioManager.play_sfx("tool_use", -4.0)
	_status_changed()
	return {"ok": true}

## Looking at a node on site shows what's wrong with it.
func inspect(id: String) -> void:
	if is_built(id) and id != "hub" and fault(id) != "" and not fault_known(id) and _here(id):
		nodes[id]["fault_known"] = true
		_status_changed()

const FIELD_FIX_COST := {"mechanical_parts": 2}
const RESET_CONDITION := 40.0

## The part a repair needs. With field repair (Repair 2) a missing exact
## part can be replaced by 2 mechanical parts, except for antennas.
func repair_cost(id: String) -> Dictionary:
	var f := fault(id)
	if f == "":
		return {}
	var exact: Dictionary = NetSites.FAULTS[f]["part"]
	if not InventoryManager.has_all(exact) and field_fix_ok(id):
		return FIELD_FIX_COST
	return exact

func field_fix_ok(id: String) -> bool:
	return Skills.has("field_fix") and fault(id) != "" and fault(id) != "antenna" and InventoryManager.has_all(FIELD_FIX_COST)

## Networking 3: a burnt relay driver can be bypassed from the workshop, once per
## node per day. The node comes back worn, so it still wants a service.
func can_remote_reset(id: String) -> Dictionary:
	if not Skills.has("remote_reset"):
		return {"ok": false, "reason": "Needs " + Skills.requirement("remote_reset") + "."}
	if fault(id) != "board":
		return {"ok": false, "reason": "Only a burnt relay driver can be bypassed from here."}
	if not fault_known(id):
		return {"ok": false, "reason": "Nobody knows what's wrong with it yet."}
	if not hub_installed:
		return {"ok": false, "reason": "The workshop hub isn't installed."}
	if int(nodes[id].get("reset_day", -1)) == GameState.day():
		return {"ok": false, "reason": "Already switched over today. It needs a visit."}
	return {"ok": true}

func remote_reset(id: String) -> Dictionary:
	var c := can_remote_reset(id)
	if not c["ok"]:
		return c
	nodes[id]["fault"] = ""
	nodes[id]["reset_day"] = GameState.day()
	nodes[id]["condition"] = maxf(condition(id), RESET_CONDITION)
	warned.erase(id)
	GameState.add_xp("networking", 8)
	_status_changed()
	return {"ok": true}

func repair(id: String) -> Dictionary:
	if fault(id) == "":
		return {"ok": false, "reason": "Nothing is broken."}
	if not _here(id):
		return {"ok": false, "reason": "Go to %s to repair it." % _place_name(id)}
	if not fault_known(id):
		inspect(id)
	if fault(id) == "antenna" and ResourceManager.mast_work_blocker() != "":
		return {"ok": false, "reason": ResourceManager.mast_work_blocker()}
	if not InventoryManager.has_all(repair_cost(id)):
		return {"ok": false, "reason": "Missing parts."}
	InventoryManager.consume_all(repair_cost(id))
	nodes[id]["fault"] = ""
	nodes[id]["condition"] = maxf(condition(id), 60.0)
	if power_source(id) == "solar" and battery_wh(id) <= 0.0:
		nodes[id]["battery_wh"] = battery_capacity(id) * 0.1
		nodes[id]["down"] = false
	warned.erase(id)
	GameState.add_xp("repair", 20)
	GameState.set_flag("net_repaired_once")
	AudioManager.play_sfx("tool_use", -4.0)
	_status_changed()
	return {"ok": true}

func upgrade(id: String, what: String) -> Dictionary:
	if power_source(id) != "solar" or not NetSites.UPGRADE_COST.has(what):
		return {"ok": false, "reason": "This node doesn't take that."}
	if not _here(id):
		return {"ok": false, "reason": "Go to %s to fit it." % _place_name(id)}
	if what == "solar" and needs_mast(id) and ResourceManager.mast_work_blocker() != "":
		return {"ok": false, "reason": ResourceManager.mast_work_blocker()}
	var key := "solar_up" if what == "solar" else "batt_up"
	if int(nodes[id].get(key, 0)) >= NetSites.MAX_UPGRADES:
		return {"ok": false, "reason": "No room for more."}
	if not InventoryManager.has_all(NetSites.UPGRADE_COST[what]):
		return {"ok": false, "reason": "Missing parts."}
	InventoryManager.consume_all(NetSites.UPGRADE_COST[what])
	nodes[id][key] = int(nodes[id].get(key, 0)) + 1
	AudioManager.play_sfx("tool_use", -4.0)
	_status_changed()
	return {"ok": true}

# ------------------------------------------------------------ time

func _process(delta: float) -> void:
	if not ResourceManager.active or get_tree().paused:
		return
	_tick += delta
	if _tick >= 1.0:
		_tick = 0.0
		simulate()

## Catches the network up to the game clock, in 10 minute steps (also
## after a sleep). Batteries charge and drain, condition wears down, faults
## appear, and once a day connected settlements send supplies.
func simulate() -> void:
	var now := GameState.game_minutes
	if now < last_minutes:
		last_minutes = now
	if now - last_minutes > MAX_CATCHUP_MIN:
		last_minutes = now - MAX_CATCHUP_MIN
	var changed_any := false
	while now - last_minutes >= SIM_STEP_MIN:
		var t0 := last_minutes
		last_minutes += SIM_STEP_MIN
		if _step(t0, SIM_STEP_MIN):
			changed_any = true
	if changed_any:
		_status_changed()
	_check_day()

func _step(t0: float, minutes: float) -> bool:
	var hours := minutes / 60.0
	var weather := ResourceManager.weather
	var any := false
	var hour_crossed := int(floor((t0 + minutes) / 60.0)) != int(floor(t0 / 60.0))
	var hour_idx := int(floor((t0 + minutes) / 60.0))
	for id in nodes.keys():
		var n: Dictionary = nodes[id]
		# Power.
		if power_source(id) == "solar":
			var sun := solar_capacity_w(id) * float(ResourceManager.weather_params()["solar"]) * NetSites.daylight_at(t0 + minutes * 0.5)
			var use := draw_w(id) if (not bool(n.get("down", false)) and String(n.get("fault", "")) == "") else 0.5
			var before := float(n["battery_wh"])
			n["battery_wh"] = clampf(before + (sun - use) * hours, 0.0, battery_capacity(id))
			if not bool(n.get("down", false)) and float(n["battery_wh"]) <= 0.0:
				n["down"] = true
				any = true
				if NpcManager.has_perk("channel_monitor") or connected_before(id):
					EventBus.toast.emit("%s went off the air: flat battery." % NetSites.site(id)["name"], "warning")
			elif bool(n.get("down", false)) and float(n["battery_wh"]) >= battery_capacity(id) * NetSites.RESTART_FRACTION:
				n["down"] = false
				any = true
		# Wear.
		var rate := NetSites.DECAY_PER_HOUR * float(NetSites.kind_def(id).get("decay", 1.0)) * float(NetSites.WEATHER_DECAY.get(weather, 1.0))
		rate *= float(NetSites.site(id).get("exposure", 1.0))
		if NpcManager.has_perk("infrastructure_repair"):
			rate *= 0.5
		rate *= Story.wear_mult() * Saga.wear_mult()
		n["condition"] = maxf(float(n["condition"]) - rate * hours, 0.0)
		var cond := float(n["condition"])
		var watcher := _watcher()
		if watcher != "" and cond < EARLY_WARNING and not warned.has(id) and String(n.get("fault", "")) == "":
			warned[id] = true
			EventBus.toast.emit("%s: %s is wearing out (%d%%). Worth a service visit." % [watcher, NetSites.site(id)["name"], int(cond)], "info")
		# Faults, rolled once an hour while worn.
		if hour_crossed and String(n.get("fault", "")) == "" and cond < NetSites.FAULT_BELOW:
			var p := (NetSites.FAULT_BELOW - cond) / 300.0
			if cond <= 0.0:
				p = 1.0
			if NetSites.roll(id, hour_idx) < p:
				n["fault"] = _pick_fault(id, hour_idx, weather)
				n["fault_known"] = NpcManager.has_perk("channel_monitor") or Automation.active("net_watch")
				any = true
				if Automation.active("net_watch"):
					var f: Dictionary = NetSites.FAULTS[String(n["fault"])]
					var msg := "%s stopped answering: %s. Needs %s." % [NetSites.site(id)["name"], String(f["name"]).to_lower(), _cost_words(f["part"])]
					EventBus.toast.emit("%s: %s" % [_watcher(), msg], "warning")
					Automation.log_line(msg)
				else:
					EventBus.toast.emit("%s stopped answering." % NetSites.site(id)["name"], "warning")
	return any

## Who keeps an eye on the network: whoever is on network monitoring,
## otherwise Sam if he's on the crew.
func _watcher() -> String:
	if Automation.active("net_watch"):
		return Automation._name(Automation.assigned("net_watch"))
	return "Sam" if NpcManager.has_perk("channel_monitor") else ""

static func _cost_words(cost: Dictionary) -> String:
	var parts: Array = []
	for k in cost.keys():
		parts.append("%d %s" % [int(cost[k]), Data.item_name(String(k))])
	return ", ".join(parts)

func connected_before(id: String) -> bool:
	return GameState.has_flag("net_connected_" + id)

func _pick_fault(id: String, hour: int, weather: String) -> String:
	var options: Array = ["fuse", "battery", "board"] if power_source(id) == "solar" else ["fuse", "board"]
	var wx: Dictionary = ResourceManager.WEATHER.get(weather, {})
	if float(wx.get("rain", 0.0)) > 0.0 or float(wx.get("fog", 0.0)) >= 0.5:
		options.append("water")
		options.append("water")
	if float(NetSites.site(id).get("exposure", 1.0)) > 1.0 or float(wx.get("wind", 0.0)) >= ResourceManager.MAST_WIND_LIMIT:
		options.append("antenna")
	return options[int(NetSites.roll(id, hour, 7) * options.size()) % options.size()]

func _check_day() -> void:
	var today := GameState.day()
	if last_day < 0:
		last_day = today
		return
	if today <= last_day:
		return
	var days := mini(today - last_day, 3)
	last_day = today
	var got: Array = []
	for i in days:
		for sid in connected_settlements():
			if service(sid) < 0.5:
				continue
			var sup: Dictionary = NetSites.site(sid).get("supply", {})
			for item in sup.keys():
				InventoryManager.add_to_storage(String(item), int(sup[item]))
			if not got.has(sid):
				got.append(sid)
	if not got.is_empty():
		var names: Array = []
		for sid in got:
			names.append(String(NetSites.site(sid)["serves"]))
		EventBus.toast.emit("Supplies arrived in storage from %s." % ", ".join(names), "success")

# ------------------------------------------------------------ story

func _status_changed(geometry := false) -> void:
	_invalidate(geometry)
	_story_checks()
	changed.emit()
	Story.refresh()

## Chapter 2 relink: every node takes a surge. Returns how many were hit.
func surge(damage: float) -> int:
	var hit := 0
	for id in nodes.keys():
		var n: Dictionary = nodes[id]
		n["condition"] = maxf(float(n["condition"]) - damage, 0.0)
		hit += 1
	if hit > 0:
		_status_changed()
	return hit

func _story_checks() -> void:
	var sig := ""
	for id in NetSites.ORDER:
		sig += "1" if connected(id) else "0"
	if sig == _last_online_sig:
		return
	_last_online_sig = sig
	ContractManager.call_deferred("_refresh")
	for sid in connected_settlements():
		if not GameState.has_flag("net_connected_" + sid):
			GameState.set_flag("net_connected_" + sid)
			GameState.add_xp("networking", 50)
			var s := NetSites.site(sid)
			GameState.add_journal("net_" + sid, "On the network: %s" % String(s["name"]),
				"%s can talk to the workshop now. They'll send a share of what they find once a day while the link holds." % String(s["serves"]).capitalize(), "note")
	for id in NetSites.ORDER:
		if id != "hub" and NetSites.kind_of(id) != "settlement" and connected(id) and not GameState.has_flag("net_connected_" + id):
			GameState.set_flag("net_connected_" + id)
			GameState.add_xp("networking", 30)
	var n_set := connected_settlements().size()
	var n_nodes := 0
	for id in NetSites.ORDER:
		if id != "hub" and connected(id):
			n_nodes += 1
	if n_nodes >= 3 and not GameState.has_flag("net_carrier_everywhere"):
		GameState.set_flag("net_carrier_everywhere")
		GameState.add_journal("net_carrier_everywhere", "The carrier is everywhere at once",
			"With three nodes on the air, the network log shows something odd: the 104.3 carrier arrives at every node at the same moment and the same strength, to the decibel. A real transmitter gets weaker with distance. This doesn't.", "clue")
	if connected("university") and connected("research") and not GameState.has_flag("net_research_linked"):
		GameState.set_flag("net_research_linked")
		GameState.add_journal("net_research_linked", "Noor and the annex, linked",
			"Noor can pull the annex's old telemetry logs over the network now. The first file she opened was a list of times. Every one of them lines up with a burst of the 104.3 carrier.", "clue")
	if n_set >= 4 and connected("ridge") and not GameState.has_flag("net_regional"):
		GameState.set_flag("net_regional")
		GameState.add_journal("net_regional", "A regional network",
			"Four settlements on one network, all through the ridge relay. The Harbor heard our traffic and called in: they'll send a boat to the old pier for anyone who wants to visit. The harbor is open on the city map.", "note")
		EventBus.toast.emit("New area: the Harbor is reachable now.", "success")

# ------------------------------------------------------------ save

func get_save_data() -> Dictionary:
	return {"hub": hub_installed, "hub_power": hub_power, "hub_channel": hub_channel, "nodes": nodes,
		"last_minutes": last_minutes, "last_day": last_day, "warned": warned}

func load_save_data(d: Dictionary) -> void:
	reset_new_game()
	hub_installed = bool(d.get("hub", false))
	hub_power = String(d.get("hub_power", "normal"))
	if not NetSites.POWER_LEVELS.has(hub_power):
		hub_power = "normal"
	hub_channel = clampi(int(d.get("hub_channel", 1)), 1, 3)
	var raw: Dictionary = d.get("nodes", {}) if d.get("nodes", {}) is Dictionary else {}
	for id in raw.keys():
		if NetSites.site(String(id)).is_empty() or String(id) == "hub" or not (raw[id] is Dictionary):
			continue
		var r: Dictionary = raw[id]
		var f := String(r.get("fault", ""))
		if f != "" and not NetSites.FAULTS.has(f):
			f = "fuse"
		var p := String(r.get("power", "normal"))
		nodes[String(id)] = {
			"condition": clampf(float(r.get("condition", 100.0)), 0.0, 100.0),
			"fault": f, "fault_known": bool(r.get("fault_known", true)),
			"battery_wh": maxf(float(r.get("battery_wh", 0.0)), 0.0),
			"solar_up": clampi(int(r.get("solar_up", 0)), 0, NetSites.MAX_UPGRADES),
			"batt_up": clampi(int(r.get("batt_up", 0)), 0, NetSites.MAX_UPGRADES),
			"power": p if NetSites.POWER_LEVELS.has(p) else "normal",
			"channel": clampi(int(r.get("channel", 1)), 1, 3),
			"down": bool(r.get("down", false)),
		}
		nodes[String(id)]["battery_wh"] = minf(float(nodes[String(id)]["battery_wh"]), battery_capacity(String(id)))
	last_minutes = float(d.get("last_minutes", GameState.game_minutes))
	if last_minutes > GameState.game_minutes:
		last_minutes = GameState.game_minutes
	last_day = int(d.get("last_day", GameState.day()))
	warned = d.get("warned", {}) if d.get("warned", {}) is Dictionary else {}
	_cache.clear()
	_last_online_sig = ""
	_hub_was_online = hub_installed and NetworkManager.tower_online()
	var sig := ""
	for id in NetSites.ORDER:
		sig += "1" if connected(id) else "0"
	_last_online_sig = sig
