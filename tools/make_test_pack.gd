extends SceneTree
## Fabrique build/web_spikes/pack_test.pck (spike V0.10) : un texte et une scène, chargés à la demande.
## godot --headless --path . --script res://tools/make_test_pack.gd

const OUT := "res://build/web_spikes/pack_test.pck"


func _initialize() -> void:
	var tmp := OS.get_cache_dir().path_join("tm_pack_src")
	DirAccess.make_dir_recursive_absolute(tmp)
	var text_src := tmp.path_join("hello.txt")
	var scene_src := tmp.path_join("pack_scene.tscn")
	FileAccess.open(text_src, FileAccess.WRITE).store_string("pack OK\n")
	FileAccess.open(scene_src, FileAccess.WRITE).store_string(
		"[gd_scene format=3]\n\n[node name=\"FromPack\" type=\"Node3D\"]\n")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var packer := PCKPacker.new()
	var err := packer.pck_start(ProjectSettings.globalize_path(OUT))
	err = err if err != OK else packer.add_file("res://pack_test/hello.txt", text_src)
	err = err if err != OK else packer.add_file("res://pack_test/pack_scene.tscn", scene_src)
	err = err if err != OK else packer.flush()
	print("PACK %s err=%d" % [OUT, err])
	quit(err)
