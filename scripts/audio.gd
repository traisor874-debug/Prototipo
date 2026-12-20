# audio.gd — Audio de Descenso Infinito (sin autoload).
#
# Los sonidos viajan como res://assets/audio/<nombre>.wav.b64 (base64 del WAV).
# Se decodifican a AudioStreamWAV parseando la cabecera RIFF. Si un archivo
# falta, play() simplemente no suena: nunca rompe el juego.
#
# Uso: main crea una instancia, la añade al árbol y llama audio.play("click").
# También hay acceso estático AudioJuego.reproducir("click") vía la instancia
# registrada. Nombres esperados: pico_roca, pico_cristal, recoger, vender,
# comprar, dano, murcielago, click, extraer, reliquia, salto, aterrizar,
# musica_cueva (loop).
extends Node
class_name AudioJuego

static var instancia: AudioJuego = null

const NOMBRES := ["pico_roca", "pico_cristal", "recoger", "vender", "comprar",
	"dano", "murcielago", "click", "extraer", "reliquia", "salto", "aterrizar",
	"musica_cueva"]
const TAMANO_POOL := 12

var volumen := 0.8        # 0..1 (persistido en el guardado por main)
var silencio := false

var _streams: Dictionary = {}   # nombre -> AudioStreamWAV o null
var _pool: Array[AudioStreamPlayer] = []
var _siguiente := 0
var _musica: AudioStreamPlayer

func _ready() -> void:
	instancia = self
	for i in TAMANO_POOL:
		var reproductor := AudioStreamPlayer.new()
		reproductor.bus = "Master"
		add_child(reproductor)
		_pool.append(reproductor)
	_musica = AudioStreamPlayer.new()
	_musica.bus = "Master"
	add_child(_musica)
	_aplicar_volumen()

func _exit_tree() -> void:
	if instancia == self:
		instancia = null

static func reproducir(nombre: String, volumen_db: float = 0.0) -> void:
	if instancia != null:
		instancia.play(nombre, volumen_db)

# Reproduce un efecto (pool de reproductores, sin cortar los demás).
func play(nombre: String, volumen_db: float = 0.0) -> void:
	if silencio or _pool.is_empty():
		return
	var stream := _cargar(nombre)
	if stream == null:
		return
	var reproductor := _pool[_siguiente]
	_siguiente = (_siguiente + 1) % _pool.size()
	reproductor.stream = stream
	reproductor.volume_db = volumen_db
	reproductor.pitch_scale = randf_range(0.96, 1.05)
	reproductor.play()

func reproducir_musica(nombre: String = "musica_cueva") -> void:
	if _musica == null:
		return
	var stream := _cargar(nombre)
	if stream == null:
		return
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_musica.stream = stream
	_musica.volume_db = -10.0
	if not silencio:
		_musica.play()

func detener_musica() -> void:
	if _musica != null:
		_musica.stop()

func fijar_volumen(valor: float) -> void:
	volumen = clampf(valor, 0.0, 1.0)
	_aplicar_volumen()

func fijar_silencio(valor: bool) -> void:
	silencio = valor
	_aplicar_volumen()
	if _musica == null:
		return
	if silencio:
		_musica.stop()
	elif _musica.stream != null and not _musica.playing:
		_musica.play()

func _aplicar_volumen() -> void:
	var db := -80.0 if silencio or volumen <= 0.001 else linear_to_db(volumen)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Master"), db)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), silencio)

# ---------------------------------------------------------------- carga b64
func _cargar(nombre: String) -> AudioStreamWAV:
	if _streams.has(nombre):
		return _streams[nombre]
	var stream: AudioStreamWAV = null
	var ruta := "res://assets/audio/%s.wav.b64" % nombre
	if FileAccess.file_exists(ruta):
		var texto := FileAccess.get_file_as_string(ruta).strip_edges()
		var bytes := Marshalls.base64_to_raw(texto)
		if not bytes.is_empty():
			stream = _wav_desde_bytes(bytes)
	if stream == null:
		push_warning("Audio '%s' no disponible; silencio." % nombre)
	_streams[nombre] = stream
	return stream

# Parser RIFF/WAV mínimo: PCM 8/16/24/32 bits e IEEE float 32.
static func _wav_desde_bytes(bytes: PackedByteArray) -> AudioStreamWAV:
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF" \
			or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null
	var formato := 1
	var canales := 1
	var frecuencia := 22050
	var bits := 16
	var datos := PackedByteArray()
	var pos := 12
	while pos + 8 <= bytes.size():
		var id := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var tamano := bytes.decode_u32(pos + 4)
		var inicio := pos + 8
		if id == "fmt " and inicio + 16 <= bytes.size():
			formato = bytes.decode_u16(inicio)
			canales = maxi(1, bytes.decode_u16(inicio + 2))
			frecuencia = int(bytes.decode_u32(inicio + 4))
			bits = bytes.decode_u16(inicio + 14)
		elif id == "data":
			datos = bytes.slice(inicio, mini(bytes.size(), inicio + tamano))
		pos = inicio + tamano + (tamano % 2)
	if datos.is_empty():
		return null
	var stream := AudioStreamWAV.new()
	stream.mix_rate = frecuencia
	stream.stereo = canales >= 2
	if formato == 3 and bits == 32:
		# Float32 -> convertir a 16 bits para AudioStreamWAV.
		var convertido := PackedByteArray()
		convertido.resize(datos.size() / 2)
		for i in range(0, datos.size() - 3, 4):
			var muestra := clampf(datos.decode_float(i), -1.0, 1.0)
			convertido.encode_s16(i / 2, int(muestra * 32767.0))
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.data = convertido
	elif bits == 16:
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.data = datos
	elif bits == 8:
		stream.format = AudioStreamWAV.FORMAT_8_BITS
		stream.data = datos
	elif bits == 24:
		var convertido := PackedByteArray()
		convertido.resize(datos.size() * 2 / 3)
		var j := 0
		for i in range(0, datos.size() - 2, 3):
			convertido[j] = datos[i + 1]
			convertido[j + 1] = datos[i + 2]
			j += 2
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.data = convertido
	elif bits == 32:
		var convertido := PackedByteArray()
		convertido.resize(datos.size() / 2)
		for i in range(0, datos.size() - 3, 4):
			convertido.encode_s16(i / 2, int(clampf(datos.decode_s32(i) / 2147483648.0, -1.0, 1.0) * 32767.0))
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.data = convertido
	else:
		return null
	return stream
