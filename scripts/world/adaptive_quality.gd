## Keeps the frame rate near the target on weak phones by stepping the
## graphics quality down when frames are consistently too slow.
## Pure logic (fed frame times), so it is unit tested without a GPU.
## It only ever lowers quality automatically; raising it is the player's call
## (avoids oscillating between tiers).
class_name AdaptiveQuality
extends RefCounted

## Seconds of frames averaged before deciding.
const WINDOW_S := 5.0
## Slower than budget by this factor on average -> step down.
const SLOW_FACTOR := 1.2
## Wait after a change (or start) before judging again.
const COOLDOWN_S := 8.0
## Frames longer than this are loading hitches, not steady-state cost.
const HITCH_MS := 250.0

var target_fps := 60
var _samples: Array[float] = []
var _sum := 0.0
var _elapsed := 0.0
var _cooldown := COOLDOWN_S

func reset(cooldown := COOLDOWN_S) -> void:
	_samples.clear()
	_sum = 0.0
	_elapsed = 0.0
	_cooldown = cooldown

func budget_ms() -> float:
	return 1000.0 / float(maxi(target_fps, 1))

func average_ms() -> float:
	return _sum / _samples.size() if _samples.size() > 0 else 0.0

## Feed one frame. Returns true when quality should drop one tier now.
func feed(frame_ms: float) -> bool:
	if _cooldown > 0.0:
		_cooldown -= frame_ms / 1000.0
		return false
	if frame_ms > HITCH_MS:
		return false
	_samples.append(frame_ms)
	_sum += frame_ms
	_elapsed += frame_ms / 1000.0
	while _elapsed > WINDOW_S and _samples.size() > 1:
		var old: float = _samples.pop_front()
		_sum -= old
		_elapsed -= old / 1000.0
	if _elapsed < WINDOW_S * 0.95:
		return false
	if average_ms() > budget_ms() * SLOW_FACTOR:
		reset()
		return true
	return false
