extends Node
## Guardado compacto. Autoload.
##
## Punto 2 de la auditoria. La version HTML guardaba posicion y rotacion de los
## 3600 cultivos: 183 KB de datos que la semilla ya determina. Aqui se guarda
## la semilla y un bit por cultivo.
##
##   cabecera + estado        ~120 bytes
##   mascara de 3600 cultivos  450 bytes
##   ------------------------------------
##   total                    ~570 bytes   (0,31 % de 183 KB)
##
## Binario, no JSON: 450 bytes de mascara en JSON serian 3600 caracteres.

const PATH := "user://cosecha.sav"
const MAGIC := 0x43335644           ## "C3VD"
const VERSION := 34

signal saved()
signal loaded()


func exists() -> bool:
	return FileAccess.file_exists(PATH)


func save(st: Dictionary) -> bool:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_error("no se pudo escribir %s: %s" % [PATH, error_string(FileAccess.get_open_error())])
		return false
	f.store_32(MAGIC)
	f.store_16(VERSION)
	f.store_64(st["seed"])
	f.store_32(st["money"])
	f.store_8(st["tool"])
	f.store_16(st["load"])
	f.store_double(st["played"])
	f.store_32(st["delivered"])

	var p: Vector3 = st["pos"]
	f.store_float(p.x); f.store_float(p.y); f.store_float(p.z)
	f.store_float(st["yaw"])

	var d: Vector3 = st["dep_pos"]
	f.store_float(d.x); f.store_float(d.y); f.store_float(d.z)
	f.store_8(1 if st["dep_placed"] else 0)

	var states: PackedByteArray = st["states"]
	f.store_16(states.size())
	f.store_buffer(states)

	# v34: la mascara va comprimida. Con 31 500 cultivos son 3,9 KB crudos y casi
	# todo unos o ceros seguidos: ocupa unos pocos cientos de bytes.
	var mask: PackedByteArray = st["mask"]
	var zmask := mask.compress(FileAccess.COMPRESSION_DEFLATE)
	f.store_32(mask.size())
	f.store_32(zmask.size())
	f.store_buffer(zmask)

	var seeds: PackedByteArray = st.get("seeds", PackedByteArray())
	f.store_32(seeds.size())
	f.store_buffer(seeds)

	var prog: PackedByteArray = st.get("prog", PackedByteArray())
	f.store_32(prog.size())
	f.store_buffer(prog)

	# v33: maquinas, plantas de procesado y almacen del granero (4 bytes).
	var farm: PackedByteArray = st.get("farm", PackedByteArray())
	f.store_32(farm.size())
	f.store_buffer(farm)
	f.close()
	saved.emit()
	return true


func load_state() -> Dictionary:
	if not exists():
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	if f.get_32() != MAGIC:
		push_warning("guardado con firma desconocida; se ignora")
		return {}
	var ver := f.get_16()
	if ver > VERSION:
		push_warning("guardado de una version mas nueva (%d); se ignora" % ver)
		return {}
	var st := {
		"seed": f.get_64(),
		"money": f.get_32(),
		"tool": f.get_8(),
		"load": f.get_16(),
		"played": f.get_double(),
		"delivered": f.get_32(),
	}
	st["pos"] = Vector3(f.get_float(), f.get_float(), f.get_float())
	st["yaw"] = f.get_float()
	st["dep_pos"] = Vector3(f.get_float(), f.get_float(), f.get_float())
	st["dep_placed"] = f.get_8() == 1
	var ns := f.get_16()
	st["states"] = f.get_buffer(ns)
	var nm := f.get_32()
	if ver >= 34:
		var nz := f.get_32()
		st["mask"] = f.get_buffer(nz).decompress(nm, FileAccess.COMPRESSION_DEFLATE)
	else:
		st["mask"] = f.get_buffer(nm)
	if ver >= 31:
		var nse := f.get_32()
		st["seeds"] = f.get_buffer(nse)
	else:
		st["seeds"] = PackedByteArray()
	if ver >= 32:
		var np := f.get_32()
		st["prog"] = f.get_buffer(np)
	else:
		st["prog"] = PackedByteArray()
	if ver >= 33:
		var nf := f.get_32()
		st["farm"] = f.get_buffer(nf)
	else:
		st["farm"] = PackedByteArray()
	f.close()
	loaded.emit()
	return st


func wipe() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func size_bytes() -> int:
	if not exists():
		return 0
	var f := FileAccess.open(PATH, FileAccess.READ)
	var n := f.get_length() if f else 0
	if f: f.close()
	return n
