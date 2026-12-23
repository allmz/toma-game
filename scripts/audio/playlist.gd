extends RefCounted
## Один перемешиваемый набор на сессию: радио, меню и бои.

const TRACKS := [
	{"title": "26", "path": "res://assets/music/track_01.ogg", "gain": -9.5},
	{"title": "Трек 2", "path": "res://assets/music/track_02.ogg", "gain": -5.5},
	{"title": "Трек 3", "path": "res://assets/music/track_03.ogg", "gain": -7.1},
	{"title": "Без названия", "path": "res://assets/music/track_04.mp3", "gain": -4.9},
	{"title": "КОКОС (НЕ В СЕТИ)", "path": "res://assets/music/track_05.mp3", "gain": -4.8},
	{"title": "Съебаться", "path": "res://assets/music/track_06.mp3", "gain": -7.1},
]

static var _remaining: Array = []
static var _previous := -1


static func draw() -> Dictionary:
	if _remaining.is_empty():
		_remaining = range(TRACKS.size())
		_remaining.shuffle()
		if _remaining.back() == _previous:
			_remaining.push_front(_remaining.pop_back())
	_previous = _remaining.pop_back()
	return TRACKS[_previous]
