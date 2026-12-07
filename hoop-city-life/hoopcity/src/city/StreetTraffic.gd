extends RefCounted
class_name StreetTraffic
## Shared timing for traffic lights, vehicles and pedestrians.
const PERIOD := 16.0
const RED_TIME := 9.0
const CROSSING_INTERVAL := 900.0

static func phase() -> float:
	return fmod(Time.get_ticks_msec() / 1000.0, PERIOD)

static func cars_stop() -> bool:
	return phase() < RED_TIME

static func may_start_crossing() -> bool:
	# Allow braking before entering and enough time to clear both lanes.
	return phase() >= 2.0 and phase() < 4.2
