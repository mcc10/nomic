extends Node
# Writes every instrument to sounds/, for browsers and phones. Run again after changing a sound in composer.gd:
# godot --headless --path . res://tests/bake.tscn
func _ready() -> void:
	var c: Composer = Music.composer
	for k in c._sound:
		_save(k, c._sound[k], 0)
		if k.get_slice("_", 0) in Composer.THINGS: # these come from a side
			_save(k + "_l", c._sound[k], -1)
			_save(k + "_r", c._sound[k], 1)
	print("baked ", DirAccess.get_files_at("res://sounds").size())
	get_tree().quit()
func _save(k: String, s: PackedFloat32Array, side: int) -> void:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = Composer.RATE
	w.stereo = side != 0
	var d := PackedByteArray()
	d.resize(s.size() * (4 if w.stereo else 2))
	for i in s.size():
		var fade := minf(1.0, (s.size() - i) / 200.0) # no click at the end
		var v := int(clampf(s[i] * fade, -1, 1) * 32000)
		if w.stereo:
			d.encode_s16(i * 4 + (0 if side < 0 else 2), v)
		else:
			d.encode_s16(i * 2, v)
	w.data = d
	ResourceSaver.save(w, "res://sounds/%s.res" % k, ResourceSaver.FLAG_COMPRESS)
