extends Control
## Scène de démarrage provisoire (phase 0).
##
## Sert de « fumée » pour l'export web : elle affiche le titre, la version du
## moteur et le pilote de rendu réellement utilisé, puis écrit une ligne
## repère dans la console que le test automatisé du navigateur attend.

## Ligne repère lue par tools/web_smoke_test.mjs. Ne pas modifier sans mettre le test à jour.
const BOOT_MARKER: String = "TEMPS_MORT_BOOT_OK"

@onready var _info_label: Label = %InfoLabel


func _ready() -> void:
	var version: String = Engine.get_version_info()["string"]
	var driver: String = RenderingServer.get_current_rendering_driver_name()
	var method: String = RenderingServer.get_current_rendering_method()
	var adapter: String = RenderingServer.get_video_adapter_name()
	_info_label.text = "Godot %s · %s (%s) · %s" % [version, method, driver, adapter]
	print("%s godot=%s method=%s driver=%s adapter=%s web=%s" % [
		BOOT_MARKER, version, method, driver, adapter, OS.has_feature("web")
	])
