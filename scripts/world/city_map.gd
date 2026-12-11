## Static city layout used by the signal simulator and the network map.
## Coordinates are metres on a 2000 x 2000 m map, +y = south.
class_name CityMap
extends RefCounted

const SIZE := Vector2(2000, 2000)

## [rect(x, y, w, h), height_m, penetration_loss_db, name]
const OBSTACLES := [
	# Kestrel Ridge: a hill between the workshop district and the harbour.
	[Rect2(930, 760, 200, 420), 24.0, 22.0, "Kestrel Ridge"],
	# Downtown blocks
	[Rect2(620, 1180, 120, 110), 42.0, 14.0, "Meridian Tower"],
	[Rect2(780, 1240, 90, 90), 28.0, 11.0, "Office Block"],
	[Rect2(660, 1330, 80, 70), 18.0, 9.0, "Parking Structure"],
	[Rect2(560, 1390, 60, 60), 12.0, 7.0, "Electronics Market"],
	[Rect2(470, 1420, 40, 40), 9.0, 6.0, "Warehouse"],
	[Rect2(1180, 1000, 110, 90), 36.0, 13.0, "Power Station"],
	[Rect2(1320, 860, 90, 140), 24.0, 10.0, "Hospital"],
	[Rect2(1180, 620, 140, 90), 22.0, 10.0, "Apartments North"],
	[Rect2(1480, 640, 100, 80), 20.0, 9.0, "Cannery"],
	[Rect2(820, 420, 200, 160), 30.0, 12.0, "Abandoned University"],
	[Rect2(240, 520, 120, 140), 16.0, 8.0, "Old Town"],
	[Rect2(360, 1640, 160, 120), 10.0, 7.0, "Residential South"],
	[Rect2(1180, 1560, 260, 160), 14.0, 9.0, "Rail Yard Sheds"],
	[Rect2(1500, 1200, 140, 120), 26.0, 11.0, "Industrial Area"],
	[Rect2(260, 1060, 140, 160), 20.0, 9.0, "Residential West"],
]

## Water polygon, drawn on the map (no loss).
const WATER := [Rect2(1820, 0, 180, 1100), Rect2(1640, 0, 180, 300)]

## Interference zones: [center, radius_m, extra_noise_db, name]
const INTERFERENCE := [
	[Vector2(1300, 1660), 230.0, 18.0, "Rail Yard substation arcing"],
	[Vector2(1230, 1040), 150.0, 9.0, "Power Station switchgear"],
]

## Roads, purely visual: [from, to, width]
const ROADS := [
	[Vector2(0, 1480), Vector2(2000, 1480), 18.0],
	[Vector2(520, 0), Vector2(520, 2000), 16.0],
	[Vector2(0, 980), Vector2(1820, 980), 14.0],
	[Vector2(1150, 300), Vector2(1150, 2000), 14.0],
	[Vector2(520, 700), Vector2(1700, 300), 12.0],
]
