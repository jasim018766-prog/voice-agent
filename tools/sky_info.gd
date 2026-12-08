extends SceneTree
# Measures each downloaded sky: sun position, brightness and horizon colour.

func _init() -> void:
	var out := {}
	for name in ["day", "clear", "overcast", "sunset", "night"]:
		var path := "res://assets/dl/sky_%s.hdr" % name
		if not FileAccess.file_exists(path):
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(path))
		img.convert(Image.FORMAT_RGBF)   # resize cannot work on the packed HDR format
		img.resize(512, 256, Image.INTERPOLATE_BILINEAR)
		var best := 0.0
		var sun := Vector2(0.5, 0.25)
		var sum := 0.0
		var horizon := Color(0, 0, 0)
		for y in 128:
			for x in 512:
				var c := img.get_pixel(x, y)
				var l := c.get_luminance()
				sum += minf(l, 4.0)
				if l > best:
					best = l
					sun = Vector2((x + 0.5) / 512.0, (y + 0.5) / 256.0)
				if y >= 118 and y < 126:
					horizon += Color(minf(c.r, 3.0), minf(c.g, 3.0), minf(c.b, 3.0), 0.0)
		horizon /= 512.0 * 8.0
		if sum / (512.0 * 128.0) < 0.0001:
			printerr("sky unreadable: ", name)
			continue
		out[name] = {"u": sun.x, "v": sun.y, "mean": sum / (512.0 * 128.0), "horizon": [horizon.r, horizon.g, horizon.b]}
		print(name, " ", out[name])
	FileAccess.open("res://assets/dl/sky_info.json", FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()
