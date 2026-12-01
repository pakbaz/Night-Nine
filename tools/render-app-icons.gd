extends SceneTree
## Renders the N9 home-screen icons for the web app from game/icon.svg.
## Run from the repository root:
##   godot --headless --path game --script ../tools/render-app-icons.gd
## Rounded icons keep the logo's own corners. Phones cut their own shape from the
## square ("full") icons, so those fill every corner with the logo background:
## iOS paints transparent corners black, and Android masks maskable icons.

const OUTPUT := "res://../site/app-icons"
const ICONS := {
	"n9-192.png": [192, false],
	"n9-512.png": [512, false],
	"n9-apple-touch-180.png": [180, true],
	"n9-maskable-192.png": [192, true],
	"n9-maskable-512.png": [512, true],
}

func _initialize() -> void:
	var rounded := FileAccess.get_file_as_string("res://icon.svg")
	var square := rounded.replace(' rx="54"', "")
	if rounded.is_empty() or square == rounded:
		push_error("icon.svg changed; update render-app-icons.gd")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for name: String in ICONS:
		var size: int = ICONS[name][0]
		var image := Image.new()
		var result := image.load_svg_from_string(square if ICONS[name][1] else rounded, size / 256.0)
		if result == OK and image.get_size() != Vector2i(size, size):
			result = ERR_INVALID_DATA
		if result == OK and ICONS[name][1]:
			image.convert(Image.FORMAT_RGB8)
		if result == OK:
			result = image.save_png(ProjectSettings.globalize_path(OUTPUT.path_join(name)))
		if result != OK:
			push_error("Could not render %s: %s" % [name, error_string(result)])
			quit(1)
			return
	quit(0)
