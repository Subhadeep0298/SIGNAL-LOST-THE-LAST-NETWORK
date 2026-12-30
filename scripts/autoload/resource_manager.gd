## Survival stats (food, water, energy, health), workshop electricity and weather.
extends Node

const BASE_BATTERY_WH := 1200.0
const BASE_SOLAR_W := 240.0
const LOADS := {"lights": 30.0, "bench": 55.0, "comms": 40.0, "tower": 15.0}
## fog and wind (0..1) arrived in 0.9: fog thickens the air and slows
## walking between districts, strong wind keeps you off the masts.
const WEATHER := {
	"clear": {"solar": 1.0, "rain": 0.0, "loss_db": 0.0, "noise_db": 0.0, "fog": 0.0, "wind": 0.2, "label": "Overcast"},
	"rain": {"solar": 0.5, "rain": 0.6, "loss_db": 1.5, "noise_db": 1.0, "fog": 0.2, "wind": 0.4, "label": "Rain"},
	"storm": {"solar": 0.2, "rain": 1.0, "loss_db": 4.0, "noise_db": 3.0, "fog": 0.3, "wind": 1.0, "label": "Storm"},
	"fog": {"solar": 0.6, "rain": 0.0, "loss_db": 0.5, "noise_db": 0.0, "fog": 1.0, "wind": 0.0, "label": "Fog"},
	"wind": {"solar": 0.9, "rain": 0.0, "loss_db": 0.3, "noise_db": 0.5, "fog": 0.0, "wind": 1.0, "label": "Gale"},
}
const WEATHER_NEXT := {"clear": ["rain", "fog", "wind"], "rain": ["clear", "storm", "fog"], "storm": ["rain", "wind"],
	"fog": ["clear", "rain"], "wind": ["clear", "rain", "storm"]}
## Wind at or above this keeps you off ladders and masts.
const MAST_WIND_LIMIT := 0.8
## Walking takes longer in fog (you keep to streets you can see).
const FOG_TRAVEL_MULT := 1.3
## Walking in the dark costs more energy, until your street lights work again.
const NIGHT_TRAVEL_ENERGY_MULT := 1.25

# Power state
var battery_wh: float = 300.0
var main_breaker: bool = false
var solar_connected: bool = false
var circuits: Dictionary = {"lights": true, "bench": true, "comms": true, "tower": false, "labs": true}
var battery_capacity_mult: float = 1.0
var solar_mult: float = 1.0

# Weather
var weather: String = "rain"
var _weather_timer: float = 120.0

var _tick: float = 0.0
var _was_powered := false
var active := false

func reset_new_game() -> void:
	battery_wh = BASE_BATTERY_WH * 0.22
	main_breaker = false
	solar_connected = false
	circuits = {"lights": true, "bench": true, "comms": true, "tower": false, "labs": true}
	battery_capacity_mult = 1.0
	solar_mult = 1.0
	weather = "rain"
	_weather_timer = 150.0
	_was_powered = false

func battery_capacity() -> float:
	return BASE_BATTERY_WH * battery_capacity_mult * WorkshopManager.battery_mult()

func battery_percent() -> float:
	return clampf(battery_wh / battery_capacity() * 100.0, 0.0, 100.0)

func is_powered() -> bool:
	return main_breaker and battery_wh > 0.5

func circuit_on(circuit: String) -> bool:
	return is_powered() and bool(circuits.get(circuit, false))

## 0..1, crude daylight curve from the in-game clock (06:00-19:00 daylight).
func daylight() -> float:
	var minute := fmod(GameState.game_minutes + 360.0, 1440.0)
	var h := minute / 60.0
	if h < 6.0 or h > 19.5:
		return 0.0
	return clampf(sin((h - 6.0) / 13.5 * PI) * 1.2, 0.0, 1.0)

## The clock hour, 0..24.
func hour() -> float:
	return fmod(GameState.game_minutes + 360.0, 1440.0) / 60.0

## Full dark: from 20:30 to 05:00.
func is_night() -> bool:
	var h := hour()
	return h >= 20.5 or h < 5.0

func wind() -> float:
	return float(WEATHER[weather].get("wind", 0.0))

func fog() -> float:
	return float(WEATHER[weather].get("fog", 0.0))

## Why mast work (antennas, panels up a mast) can't be done now, or "".
func mast_work_blocker() -> String:
	if wind() >= MAST_WIND_LIMIT:
		return "Too windy to climb the mast. Wait for the wind to drop."
	return ""

func solar_watts() -> float:
	if not solar_connected:
		return 0.0
	return BASE_SOLAR_W * solar_mult * WorkshopManager.solar_mult() * WEATHER[weather]["solar"] * maxf(daylight(), 0.08)

func load_watts() -> float:
	if not main_breaker:
		return 0.0
	var total := 5.0  # monitoring electronics
	for c in circuits.keys():
		if circuits[c]:
			total += LOADS.get(c, 0.0)
			if c == "tower":
				total += NetworkManager.tower_tx_power_w() * 2.0 + NetGrid.hub_draw_w()
			elif c == "labs":
				total += WorkshopManager.lab_load_watts()
	return total

func load_breakdown() -> Dictionary:
	var out := {"monitoring": 5.0}
	for c in circuits.keys():
		var w: float = LOADS.get(c, 0.0)
		if c == "tower":
			w += NetworkManager.tower_tx_power_w() * 2.0 + NetGrid.hub_draw_w()
		elif c == "labs":
			w = WorkshopManager.lab_load_watts()
		out[c] = w if circuits[c] else 0.0
	return out

func set_breaker(on: bool) -> bool:
	if on and battery_wh < battery_capacity() * 0.03:
		EventBus.toast.emit("Battery too low to close the breaker. Connect solar and wait.", "warning")
		return false
	main_breaker = on
	AudioManager.play_sfx("relay_click")
	AudioManager.play_sfx("power_on" if on else "power_off", -4.0)
	_on_power_maybe_changed()
	return true

func set_solar(on: bool) -> void:
	solar_connected = on
	AudioManager.play_sfx("relay_click")
	_on_power_maybe_changed()

func set_circuit(circuit: String, on: bool) -> void:
	circuits[circuit] = on
	AudioManager.play_sfx("relay_click", -3.0)
	_on_power_maybe_changed()

func _on_power_maybe_changed() -> void:
	var p := is_powered()
	if p and solar_connected:
		GameState.set_flag("workshop_powered")
	_was_powered = p
	EventBus.power_changed.emit()

func weather_params() -> Dictionary:
	return WEATHER[weather]

func set_weather(state: String) -> void:
	if not WEATHER.has(state):
		return
	weather = state
	_weather_timer = randf_range(110.0, 220.0)
	EventBus.weather_changed.emit(state)
	EventBus.network_changed.emit()

func apply_effects(effects: Dictionary) -> void:
	GameState.food = clampf(GameState.food + float(effects.get("food", 0)), 0, 100)
	GameState.water = clampf(GameState.water + float(effects.get("water", 0)), 0, 100)
	GameState.energy = clampf(GameState.energy + float(effects.get("energy", 0)), 0, 100)
	GameState.health = clampf(GameState.health + float(effects.get("health", 0)), 0, 100)
	EventBus.stats_changed.emit()

func _process(delta: float) -> void:
	if not active or get_tree().paused:
		return
	# Survival: slow, never nagging.
	GameState.food = maxf(GameState.food - 0.022 * delta, 0.0)
	GameState.water = maxf(GameState.water - 0.03 * delta, 0.0)
	var starving := GameState.food <= 0.0 or GameState.water <= 0.0
	if starving:
		GameState.health = maxf(GameState.health - 0.12 * delta, 0.0)
	elif GameState.health > 0.0 and GameState.health < 100.0:
		GameState.health = minf(GameState.health + 0.08 * delta, 100.0)

	_weather_timer -= delta
	if _weather_timer <= 0.0:
		var options: Array = WEATHER_NEXT[weather]
		set_weather(options[randi() % options.size()])

	_tick += delta
	if _tick >= 1.0:
		_tick -= 1.0
		_power_tick(1.0)
		EventBus.stats_changed.emit()

func _power_tick(seconds: float) -> void:
	var hours := seconds / 60.0 * 0.5  # 1 real second = 1 game minute, battery runs at half speed
	var net := solar_watts() + NpcManager.street_feed_watts() - load_watts()
	battery_wh = clampf(battery_wh + net * hours, 0.0, battery_capacity())
	WorkshopManager.energy_monitor_tick()
	if main_breaker and battery_wh <= 0.5:
		main_breaker = false
		AudioManager.play_sfx("power_off")
		EventBus.toast.emit("Battery depleted. Breaker tripped. Reduce loads and let solar recharge.", "warning")
		EventBus.power_outage.emit()
		_on_power_maybe_changed()
	elif is_powered() != _was_powered:
		_on_power_maybe_changed()
	else:
		EventBus.power_tick.emit()

## Called when sleeping: time passes, battery charges from solar.
func pass_time(minutes: float) -> void:
	var steps := int(minutes / 10.0)
	for i in steps:
		GameState.game_minutes += 10.0
		_power_tick(10.0)
	var rest := minutes - steps * 10.0
	if rest > 0.01:
		GameState.game_minutes += rest
		_power_tick(rest)
	_on_power_maybe_changed()

func get_save_data() -> Dictionary:
	return {
		"battery_wh": battery_wh, "main_breaker": main_breaker, "solar": solar_connected,
		"circuits": circuits, "bat_mult": battery_capacity_mult, "solar_mult": solar_mult,
		"weather": weather,
	}

func load_save_data(d: Dictionary) -> void:
	reset_new_game()
	battery_wh = float(d.get("battery_wh", battery_wh))
	main_breaker = bool(d.get("main_breaker", false))
	solar_connected = bool(d.get("solar", false))
	var c: Dictionary = d.get("circuits", {})
	for k in circuits.keys():
		circuits[k] = bool(c.get(k, circuits[k]))
	battery_capacity_mult = float(d.get("bat_mult", 1.0))
	solar_mult = float(d.get("solar_mult", 1.0))
	weather = String(d.get("weather", "rain"))
	if not WEATHER.has(weather):
		weather = "rain"
	_was_powered = is_powered()
