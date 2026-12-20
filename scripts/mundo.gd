# mundo.gd — Construye la sima completa de Descenso Infinito v1.
# Un solo mapa vertical conectado: superficie (y=0) hasta el Núcleo (y≈-222).
# 1 unidad = 1 metro de profundidad. Todo se genera por código desde los
# modelos del contrato (cargador_modelos.gd) + colisiones simples.
extends RefCounted
class_name Mundo

const Cargador := preload("res://scripts/cargador_modelos.gd")
const EconomiaScript := preload("res://scripts/economia.gd")

const ANCHO_SIMA := 15.0          # paredes en x = ±15
const PASO_FILAS := 6.0           # distancia vertical entre repisas
const CENTROS := [-6.0, 1.0, 7.5, 1.0]  # zigzag de la ruta principal
const ANCHO_REPISA := 10.5

const TINTES_ZONA := [
	Color(0.16, 0.22, 0.20),  # Raíces y Piedra: verde musgo oscuro
	Color(0.20, 0.14, 0.34),  # Cristal: violeta
	Color(0.07, 0.26, 0.30),  # Río: turquesa
	Color(0.30, 0.13, 0.10),  # Hongos/Magma: naranja quemado
]
const FONDOS_ZONA := [
	[Color(0.075, 0.16, 0.145), Color(0.020, 0.055, 0.055)],
	[Color(0.13, 0.08, 0.27), Color(0.035, 0.020, 0.095)],
	[Color(0.035, 0.17, 0.20), Color(0.010, 0.060, 0.080)],
	[Color(0.22, 0.10, 0.055), Color(0.070, 0.028, 0.018)],
]
# Brillo en las grietas de la pared lejana por zona (cristal/magma brillan).
const BRILLO_GRIETA := [
	Color(0.10, 0.22, 0.16), Color(0.42, 0.22, 0.85),
	Color(0.10, 0.45, 0.48), Color(0.95, 0.38, 0.10),
]
const RELIQUIAS := [
	{"id": "moneda_raiz", "nombre": "Moneda de Raíz", "efecto": "+25% al vender botín"},
	{"id": "corazon_cristal", "nombre": "Corazón de Cristal", "efecto": "+50% de batería"},
	{"id": "pluma_rio", "nombre": "Pluma del Río", "efecto": "+20% de velocidad"},
	{"id": "engranaje_magma", "nombre": "Engranaje de Magma", "efecto": "Bots excavadores x2"},
]
const MINERAL_POR_ZONA := ["cobre", "cristal", "jade", "obsidiana"]

var rng := RandomNumberGenerator.new()
var datos: Dictionary = {}

func construir(padre: Node3D) -> Dictionary:
	rng.seed = 20261219
	datos = {
		"plataformas": [], "vetas": [], "campamentos": [], "cuerdas": [],
		"barreras": [], "reliquias": [], "enemigos": [], "lava": [],
		"geiseres": [], "agua": [], "pulsantes": [], "fogatas": [],
		"faroles": [], "materiales_agua": [], "spawn": Vector3(5.0, 0.2, 0),
		"nucleo": Vector3(0, -222, 0),
	}
	_fondos(padre)
	_paredes(padre)
	_superficie(padre)
	_repisas(padre)
	_campamentos(padre)
	_barreras(padre)
	_reliquias(padre)
	_enemigos(padre)
	_particulas_zonas(padre)
	_nucleo(padre)
	return datos

# ---------------------------------------------------------------- utilidades
func _material(color: Color, emision: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if emision > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emision
	return m

func _caja(padre: Node3D, posicion: Vector3, tamano: Vector3, color: Color,
		emision: float = 0.0) -> MeshInstance3D:
	var malla := MeshInstance3D.new()
	var caja := BoxMesh.new()
	caja.size = tamano
	malla.mesh = caja
	malla.material_override = _material(color, emision)
	malla.position = posicion
	padre.add_child(malla)
	return malla

func _colision(padre: Node3D, centro: Vector3, tamano: Vector3,
		una_via: bool = false) -> StaticBody3D:
	var cuerpo := StaticBody3D.new()
	cuerpo.position = centro
	var forma := CollisionShape3D.new()
	var caja := BoxShape3D.new()
	caja.size = tamano
	forma.shape = caja
	# Plataformas de una vía: capa 2; el jugador ignora esa capa mientras
	# sube (salto/trepa) y colisiona al caer. El resto va en la capa 1.
	cuerpo.collision_layer = 2 if una_via else 1
	cuerpo.collision_mask = 0
	cuerpo.add_child(forma)
	padre.add_child(cuerpo)
	return cuerpo

func _modelo(padre: Node3D, nombre: String, posicion: Vector3,
		escala: Vector3 = Vector3.ONE, rot_y: float = 0.0) -> Node3D:
	var modelo := Cargador.cargar_modelo(nombre)
	modelo.position = posicion
	modelo.scale = escala
	modelo.rotation.y = rot_y
	padre.add_child(modelo)
	return modelo

func _cartel(padre: Node3D, texto: String, posicion: Vector3,
		color: Color = Color(1, 0.92, 0.75), tamano: int = 56) -> Label3D:
	var etiqueta := Label3D.new()
	etiqueta.text = texto
	etiqueta.font_size = tamano
	etiqueta.pixel_size = 0.0052
	etiqueta.modulate = color
	etiqueta.outline_size = 10
	etiqueta.outline_modulate = Color(0, 0, 0, 0.85)
	etiqueta.position = posicion
	etiqueta.no_depth_test = false
	padre.add_child(etiqueta)
	return etiqueta

# Plataforma jugable: modelo `plataforma` escalado (origen en la superficie
# superior, ~4 de ancho) + colisión de una vía para poder trepar a través.
func _plataforma(padre: Node3D, centro_x: float, y: float, ancho: float,
		zona: int, registrar: bool = true, es_rellano: bool = false) -> void:
	var modelo := _modelo(padre, "plataforma", Vector3(centro_x, y, 0),
		Vector3(ancho / 4.0, 1.3, 1.2))
	modelo.rotation.y = PI if rng.randf() < 0.5 else 0.0
	var factores := [Color(0.50, 0.53, 0.48), Color(0.47, 0.45, 0.55),
		Color(0.45, 0.52, 0.52), Color(0.54, 0.47, 0.42)]
	_tintar_suave(modelo, factores[zona])
	_colision(padre, Vector3(centro_x, y - 0.45, 0), Vector3(ancho, 0.9, 2.6), true)
	for i in 3:
		var fragmento := _modelo(padre, "roca",
			Vector3(centro_x + rng.randf_range(-ancho * 0.42, ancho * 0.42),
				y - rng.randf_range(0.7, 1.5), 0.95),
			Vector3(1.2, 0.8, 0.7) * rng.randf_range(0.7, 1.15), rng.randf() * TAU)
		_tintar_suave(fragmento, factores[zona].darkened(0.15))
	if registrar:
		datos["plataformas"].append({"x": centro_x, "y": y, "ancho": ancho,
			"zona": zona, "es_rellano": es_rellano})

# Punto seguro para apoyar al jugador al coronar/bajar una cuerda: la x de
# la cuerda recortada dentro de la repisa destino con 0.7 m de margen.
func _ancla(x_cuerda: float, centro: float, y: float, ancho: float) -> Vector3:
	var mitad := ancho * 0.5 - 0.7
	return Vector3(clampf(x_cuerda, centro - mitad, centro + mitad), y, 0)

func _cuerda(padre: Node3D, x: float, y_arriba: float, y_abajo: float,
		ancla_arriba: Vector3, ancla_abajo: Vector3,
		tipo: String = "normal") -> void:
	# La cuerda del contrato mide 6 y cuelga desde su origen.
	var largo := y_arriba - y_abajo
	var modelo := _modelo(padre, "cuerda", Vector3(x, y_arriba + 0.15, -0.28),
		Vector3(1.0, largo / 6.0, 1.0))
	modelo.rotation.z = rng.randf_range(-0.02, 0.02)
	# Anclaje: roca pequeña en lo alto.
	_modelo(padre, "roca", Vector3(x, y_arriba, -0.55), Vector3.ONE * 0.45,
		rng.randf() * TAU)
	# ancla_arriba/ancla_abajo: punto exacto sobre la repisa de cada extremo
	# (siempre dentro de una plataforma pisable). direccion_mantle: hacia
	# el centro de la repisa superior (0 si la cuerda ya cae en el centro).
	var direccion_mantle := signf(ancla_arriba.x - x)
	if direccion_mantle == 0.0:
		direccion_mantle = signf(ancla_abajo.x - x)
	datos["cuerdas"].append({"x": x, "y_arriba": y_arriba, "y_abajo": y_abajo,
		"ancla_arriba": ancla_arriba, "ancla_abajo": ancla_abajo,
		"direccion_mantle": direccion_mantle, "tipo": tipo})

func _veta(padre: Node3D, posicion: Vector3, mineral: String, zona: int) -> void:
	var modelo := _modelo(padre, "veta", posicion,
		Vector3.ONE * rng.randf_range(1.1, 1.35),
		PI if rng.randf() < 0.5 else 0.0)
	var color := EconomiaScript.color_mineral(mineral)
	var nodo_mineral := Cargador.buscar(modelo, "Mineral")
	if nodo_mineral != null:
		_tintar(nodo_mineral, color, 0.55)
	var unidades := rng.randi_range(6, 12)
	datos["vetas"].append({
		"nodo": modelo, "mineral": mineral, "zona": zona,
		"posicion": posicion + Vector3(0, 0.8, 0),
		"vida_restante": EconomiaScript.vida_por_unidad(mineral),
		"unidades_restantes": unidades, "unidades_total": unidades,
		"reaparicion": 0.0, "escala_base": modelo.scale,
		"sacudida": 0.0,
	})

# Tiñe todas las mallas bajo un nodo duplicando materiales (conserva texturas).
static func _tintar(raiz: Node, color: Color, emision: float) -> void:
	var pilas: Array = [raiz]
	while not pilas.is_empty():
		var nodo: Node = pilas.pop_back()
		if nodo is MeshInstance3D:
			var malla := nodo as MeshInstance3D
			for superficie in malla.mesh.get_surface_count():
				var original := malla.get_surface_override_material(superficie)
				if original == null:
					original = malla.material_override
				if original == null:
					original = malla.mesh.surface_get_material(superficie)
				var copia: StandardMaterial3D
				if original is StandardMaterial3D:
					copia = (original as StandardMaterial3D).duplicate()
				else:
					copia = StandardMaterial3D.new()
				copia.albedo_color = color
				if emision > 0.0:
					copia.emission_enabled = true
					copia.emission = color
					copia.emission_energy_multiplier = emision
				malla.set_surface_override_material(superficie, copia)
		for hijo in nodo.get_children():
			pilas.append(hijo)

# Prop decorativo con pulso de emisión (cristales, hongos, lava).
func _prop_pulsante(padre: Node3D, nombre: String, posicion: Vector3,
		escala: float, color: Color, emision: float) -> Node3D:
	var modelo := _modelo(padre, nombre, posicion, Vector3.ONE * escala,
		rng.randf() * TAU)
	var pilas: Array = [modelo]
	while not pilas.is_empty():
		var nodo: Node = pilas.pop_back()
		if nodo is MeshInstance3D:
			var malla := nodo as MeshInstance3D
			for superficie in malla.mesh.get_surface_count():
				var original := malla.get_surface_override_material(superficie)
				if original == null:
					original = malla.material_override
				if original == null and malla.mesh != null:
					original = malla.mesh.surface_get_material(superficie)
				if original is StandardMaterial3D:
					var copia: StandardMaterial3D = (original as StandardMaterial3D).duplicate()
					copia.emission_enabled = true
					copia.emission = color
					copia.emission_energy_multiplier = emision
					malla.set_surface_override_material(superficie, copia)
					datos["pulsantes"].append({"material": copia, "base": emision,
						"fase": rng.randf() * TAU, "velocidad": rng.randf_range(1.2, 2.4)})
		for hijo in nodo.get_children():
			pilas.append(hijo)
	return modelo

# ---------------------------------------------------------------- fondo y parallax
func _fondos(padre: Node3D) -> void:
	# Pared lejana de la sima: shader de roca con estratos y grietas,
	# teñido por zona, con fundido en los bordes para no ver bandas.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec4 arriba : source_color;
uniform vec4 abajo : source_color;
uniform vec4 brillo : source_color;
uniform float semilla = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.55;
	for (int i = 0; i < 4; i++) { v += a * ruido(p); p *= 2.13; a *= 0.5; }
	return v;
}
void fragment() {
	vec2 uv = UV;
	vec2 p = vec2(uv.x * 9.0 + semilla, uv.y * 7.0);
	float roca = fbm(p);
	float estratos = sin((uv.y * 26.0 + roca * 3.2) * 3.14159) * 0.5 + 0.5;
	float grieta = smoothstep(0.035, 0.0, abs(fbm(p * 1.7 + 4.7) - 0.52));
	vec3 color = mix(abajo.rgb, arriba.rgb, uv.y);
	color *= 0.55 + roca * 0.75;
	color *= 0.82 + estratos * 0.30;
	color = mix(color, color * 0.35, grieta * 0.8);
	color += brillo.rgb * grieta * 0.35;
	float vineta = smoothstep(0.0, 0.35, uv.x) * smoothstep(1.0, 0.65, uv.x);
	color *= 0.45 + vineta * 0.75;
	ALBEDO = color;
	ALPHA = smoothstep(0.0, 0.10, uv.y) * smoothstep(1.0, 0.90, uv.y);
}
"""
	var limites := [[14.0, -56.0], [-44.0, -116.0], [-104.0, -176.0], [-164.0, -240.0]]
	for zona in 4:
		var y_arriba: float = limites[zona][0]
		var y_abajo: float = limites[zona][1]
		var plano := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(120, y_arriba - y_abajo)
		plano.mesh = quad
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("arriba", FONDOS_ZONA[zona][0])
		mat.set_shader_parameter("abajo", FONDOS_ZONA[zona][1])
		mat.set_shader_parameter("brillo", BRILLO_GRIETA[zona])
		mat.set_shader_parameter("semilla", float(zona) * 13.7)
		plano.material_override = mat
		plano.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plano.position = Vector3(0, (y_arriba + y_abajo) * 0.5, -27 + zona * 0.4)
		padre.add_child(plano)

	# Capa media: paredes de cueva esculpidas, silueta oscura con parallax.
	var y := 6.0
	var fila := 0
	while y > -234.0:
		var zona := EconomiaScript.zona_de_profundidad(-y)
		var tinte: Color = TINTES_ZONA[zona].lightened(0.55)
		var desplazamiento := 7.0 if fila % 2 == 0 else -5.0
		for x in [-13.0 + desplazamiento, 9.0 + desplazamiento]:
			var pared := _modelo(padre, "pared_cueva",
				Vector3(x + rng.randf_range(-1.5, 1.5), y, -13.5),
				Vector3.ONE * rng.randf_range(2.3, 2.8), rng.randf_range(-0.25, 0.25))
			_tintar_suave(pared, tinte.darkened(0.72))
			_sin_sombra(pared)
		# Racimo de estalactitas colgando de un techo lejano.
		if fila % 2 == 0:
			var techo := _modelo(padre, "estalactitas",
				Vector3(rng.randf_range(-14, 14), y + 5.5, -10.5),
				Vector3.ONE * rng.randf_range(1.5, 2.1), rng.randf() * TAU)
			_tintar_suave(techo, tinte.darkened(0.55))
			_sin_sombra(techo)
		# Silueta lejana ocasional: arco de ruina o repisa fantasma.
		if fila % 3 == 1:
			var silueta := _modelo(padre, "ruina" if zona == 2 else "plataforma",
				Vector3(rng.randf_range(-13, 13), y - 3.0, -17.0),
				Vector3.ONE * rng.randf_range(1.6, 2.3), rng.randf() * TAU)
			_tintar_suave(silueta, tinte.darkened(0.78))
			_sin_sombra(silueta)
		y -= 13.0
		fila += 1

func _sin_sombra(raiz: Node) -> void:
	var pilas: Array = [raiz]
	while not pilas.is_empty():
		var nodo: Node = pilas.pop_back()
		if nodo is GeometryInstance3D:
			(nodo as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for hijo in nodo.get_children():
			pilas.append(hijo)

# Multiplica el albedo existente (conserva variación del modelo).
static func _tintar_suave(raiz: Node, factor: Color) -> void:
	var pilas: Array = [raiz]
	while not pilas.is_empty():
		var nodo: Node = pilas.pop_back()
		if nodo is MeshInstance3D:
			var malla := nodo as MeshInstance3D
			if malla.mesh != null:
				for superficie in malla.mesh.get_surface_count():
					var original := malla.get_surface_override_material(superficie)
					if original == null:
						original = malla.mesh.surface_get_material(superficie)
					if original is StandardMaterial3D:
						var copia: StandardMaterial3D = (original as StandardMaterial3D).duplicate()
						var c := copia.albedo_color
						copia.albedo_color = Color(c.r * factor.r * 2.2,
							c.g * factor.g * 2.2, c.b * factor.b * 2.2, c.a)
						malla.set_surface_override_material(superficie, copia)
		for hijo in nodo.get_children():
			pilas.append(hijo)

func _paredes(padre: Node3D) -> void:
	_colision(padre, Vector3(-ANCHO_SIMA - 1.0, -115, 0), Vector3(2, 250, 6))
	_colision(padre, Vector3(ANCHO_SIMA + 1.0, -115, 0), Vector3(2, 250, 6))
	# Fondo de la sima: superficie en y=-229.2, solo 1.2 m bajo la última
	# repisa (-228) para poder saltar de vuelta (salto máx. ≈1.85 m).
	# Antes estaba en -230 y caer ahí era una trampa sin salida.
	_colision(padre, Vector3(0, -230.7, 0), Vector3(40, 3, 8))
	_caja(padre, Vector3(0, -229.7, 0), Vector3(31, 1.0, 3.2),
		TINTES_ZONA[3].darkened(0.25))
	datos["plataformas"].append({"x": 0.0, "y": -229.2, "ancho": 30.0,
		"zona": 3, "es_rellano": false, "es_fondo": true})
	# Marco de cueva cercano: paredes esculpidas a ambos lados del plano
	# jugable, ligeramente por detrás, que encuadran la sima.
	for lado in [-1.0, 1.0]:
		var y := 4.0
		var fila := 0
		while y > -232.0:
			var zona := EconomiaScript.zona_de_profundidad(-y)
			var pared := _modelo(padre, "pared_cueva",
				Vector3(lado * (ANCHO_SIMA + 4.6), y, -3.6),
				Vector3.ONE * rng.randf_range(1.5, 1.75),
				lado * rng.randf_range(0.3, 0.5))
			_tintar_suave(pared, TINTES_ZONA[zona].lightened(0.18))
			y -= 11.0
			fila += 1

# ---------------------------------------------------------------- superficie y repisas
func _superficie(padre: Node3D) -> void:
	# Dos tramos con un hueco estrecho (x -4..-3) para bajar a la sima.
	# El tramo derecho llega hasta x=-3 para que la primera cuerda
	# (x=-2.5) cuelgue SOBRE plataforma: antes colgaba sobre el hueco
	# (x -4..-1) y coronarla era caer de vuelta a la sima.
	_plataforma(padre, -9.5, 0.0, 11.0, 0)
	_plataforma(padre, 6.0, 0.0, 18.0, 0)
	# Rellano de seguridad bajo la boca: recoge la caída por el hueco y
	# permite saltar de vuelta a la superficie (1.45 m < salto de 1.85 m).
	_plataforma(padre, -2.5, -1.45, 3.6, 0, true, true)
	# Puente decorativo sobre el hueco, desplazado al fondo.
	var puente := _modelo(padre, "puente", Vector3(-3.5, 0.05, -1.9),
		Vector3(1.1, 1.0, 1.0))
	puente.rotation.y = 0.0
	_cartel(padre, "Campamento base", Vector3(9.5, 3.4, 0), Color(1, 0.85, 0.55))
	_cartel(padre, "↓ La sima te espera ↓", Vector3(-3.5, 2.2, 0),
		Color(0.75, 0.95, 1.0), 44)
	# Vetas de tutorial y plantas de superficie.
	_veta(padre, Vector3(2.2, 0, -0.4), "cobre", 0)
	_veta(padre, Vector3(-11.5, 0, -0.4), "cobre", 0)
	for x in [-13.5, -6.5, 12.8, 14.0]:
		_modelo(padre, "planta", Vector3(x, 0, -0.8), Vector3.ONE * rng.randf_range(0.9, 1.4),
			rng.randf() * TAU)
	_modelo(padre, "roca", Vector3(13.8, 0, -0.9), Vector3.ONE * 1.2, 1.0)

func _repisas(padre: Node3D) -> void:
	var fila := 0
	var y := -PASO_FILAS
	# La primera cuerda baja desde el tramo derecho de la superficie
	# (centro 6, ancho 18: x -3..15), no desde el hueco.
	var centro_anterior := 6.0
	var ancho_anterior := 18.0
	var y_anterior := 0.0
	while y >= -228.0:
		var zona := EconomiaScript.zona_de_profundidad(-y)
		var es_campamento := y in [-54.0, -114.0, -174.0]
		var es_nucleo := y == -222.0
		var centro: float = CENTROS[fila % CENTROS.size()]
		var ancho := ANCHO_REPISA
		if es_campamento or es_nucleo:
			centro = 0.0
			ancho = 24.0 if es_nucleo else 20.0
		_plataforma(padre, centro, y, ancho, zona)
		# Cuerda desde la repisa anterior hasta esta. La x queda a ≤4.2 m
		# del centro anterior (margen ≥1.05 m al borde) y sobre la repisa
		# destino: ambos extremos siempre tienen plataforma pisable.
		var x_cuerda := clampf(centro, centro_anterior - 4.2, centro_anterior + 4.2)
		if y_anterior == 0.0:
			x_cuerda = -2.5
		var ancla_arriba := _ancla(x_cuerda, centro_anterior, y_anterior, ancho_anterior)
		var ancla_abajo := _ancla(x_cuerda, centro, y, ancho)
		if es_campamento:
			# La barrera está 4 m sobre el campamento (y+4): cuerda en dos
			# tramos unidos por un rellano pisable 0.8 m BAJO la barrera
			# (y+3.2). Antes los tramos se unían en el aire en y+4 y subir
			# desde el campamento era imposible (coronar = caer). El
			# rellano queda bajo la barrera para no saltarse el requisito
			# de zona: desde él, la cuerda superior sigue bloqueada.
			# Rellano a y+1.8 (no y+3.2): la cápsula mide ~1.57 m y el
			# fondo de la barrera está a y+2.8; más alto, la cabeza
			# chocaba con la barrera y coronar la cuerda era imposible.
			var y_rellano := y + 1.8
			_plataforma(padre, 0.0, y_rellano, 5.0, zona, true, true)
			var ancla_rellano := _ancla(x_cuerda, 0.0, y_rellano, 5.0)
			_cuerda(padre, x_cuerda, y_anterior, y_rellano,
				ancla_arriba, ancla_rellano, "campamento_superior")
			_cuerda(padre, x_cuerda, y_rellano, y,
				ancla_rellano, ancla_abajo, "campamento_inferior")
		else:
			_cuerda(padre, x_cuerda, y_anterior, y, ancla_arriba, ancla_abajo,
				"superficie" if y_anterior == 0.0 else "normal")
		_decorar_repisa(padre, centro, y, ancho, zona, fila, es_campamento or es_nucleo)
		centro_anterior = centro
		ancho_anterior = ancho
		y_anterior = y
		fila += 1
		y -= PASO_FILAS

func _decorar_repisa(padre: Node3D, centro: float, y: float, ancho: float,
		zona: int, fila: int, es_especial: bool) -> void:
	var x_min := centro - ancho * 0.5 + 1.2
	var x_max := centro + ancho * 0.5 - 1.2
	# Vetas: casi todas las repisas tienen una; algunas, dos.
	if not es_especial:
		var mineral: String = MINERAL_POR_ZONA[zona]
		if zona == 3 and fila % 2 == 0:
			mineral = "oro"
		elif zona == 2 and fila % 4 == 3:
			mineral = "cristal"
		elif zona == 1 and fila % 4 == 3:
			mineral = "cobre"
		var x_veta := rng.randf_range(x_min, x_max)
		_veta(padre, Vector3(x_veta, y, -0.45), mineral, zona)
		if fila % 3 == 1:
			_veta(padre, Vector3(clampf(x_veta + rng.randf_range(-4.5, 4.5), x_min, x_max),
				y, -0.5), mineral, zona)
	# Props por zona.
	var cantidad := rng.randi_range(1, 3)
	for i in cantidad:
		var x := rng.randf_range(x_min, x_max)
		var pos := Vector3(x, y, rng.randf_range(-1.15, -0.75))
		match zona:
			0:
				if rng.randf() < 0.55:
					_modelo(padre, "planta", pos, Vector3.ONE * rng.randf_range(1.05, 1.65), rng.randf() * TAU)
				else:
					_modelo(padre, "roca", pos, Vector3.ONE * rng.randf_range(0.85, 1.45), rng.randf() * TAU)
			1:
				_prop_pulsante(padre, "cristal", pos, rng.randf_range(0.95, 1.9),
					Color(0.62, 0.35, 1.0), 0.85)
			2:
				if rng.randf() < 0.45:
					_modelo(padre, "ruina", pos + Vector3(0, 0, -0.5),
						Vector3.ONE * rng.randf_range(1.05, 1.6), rng.randf_range(-0.2, 0.2))
				elif rng.randf() < 0.5:
					_prop_pulsante(padre, "cristal", pos, rng.randf_range(0.85, 1.45),
						Color(0.25, 0.9, 0.8), 0.7)
				else:
					_modelo(padre, "planta", pos, Vector3.ONE * rng.randf_range(1.05, 1.55), rng.randf() * TAU)
			3:
				if rng.randf() < 0.6:
					_prop_pulsante(padre, "hongo", pos, rng.randf_range(1.05, 2.0),
						Color(0.35, 0.95, 0.65), 0.8)
				else:
					_modelo(padre, "roca", pos, Vector3.ONE * rng.randf_range(0.95, 1.55), rng.randf() * TAU)
	# Detalle de suelo: guijarros, matas y fragmentos según la zona.
	for i in rng.randi_range(3, 5):
		var xd := rng.randf_range(x_min, x_max)
		var posd := Vector3(xd, y, rng.randf_range(-0.9, 0.55))
		if zona == 0 or zona == 2:
			if rng.randf() < 0.5:
				_modelo(padre, "planta", posd, Vector3.ONE * rng.randf_range(0.45, 0.75), rng.randf() * TAU)
			else:
				var guijarro := _modelo(padre, "roca", posd,
					Vector3(1.0, 0.45, 1.0) * rng.randf_range(0.35, 0.6), rng.randf() * TAU)
				_tintar_suave(guijarro, Color(0.45, 0.48, 0.45))
		elif zona == 1:
			_prop_pulsante(padre, "cristal", posd, rng.randf_range(0.35, 0.65),
				Color(0.62, 0.35, 1.0), 0.9)
		else:
			if rng.randf() < 0.55:
				_prop_pulsante(padre, "hongo", posd, rng.randf_range(0.4, 0.75),
					Color(0.35, 0.95, 0.65), 0.85)
			else:
				var guijarro := _modelo(padre, "roca", posd,
					Vector3(1.0, 0.45, 1.0) * rng.randf_range(0.35, 0.6), rng.randf() * TAU)
				_tintar_suave(guijarro, Color(0.5, 0.42, 0.38))
	# Farol colgante ocasional bajo el borde de la repisa (guía visual).
	if fila % 2 == 0 and not es_especial:
		var xf := rng.randf_range(x_min + 1.0, x_max - 1.0)
		var farol := MeshInstance3D.new()
		var esfera := SphereMesh.new()
		esfera.radius = 0.16
		esfera.height = 0.34
		esfera.radial_segments = 12
		esfera.rings = 8
		farol.mesh = esfera
		farol.material_override = _material(Color(1.0, 0.72, 0.35), 1.6)
		farol.position = Vector3(xf, y - 1.15, 0.9)
		padre.add_child(farol)
		var cordon := MeshInstance3D.new()
		var cilindro := CylinderMesh.new()
		cilindro.top_radius = 0.02
		cilindro.bottom_radius = 0.02
		cilindro.height = 0.85
		cordon.mesh = cilindro
		cordon.material_override = _material(Color(0.16, 0.12, 0.09))
		cordon.position = Vector3(xf, y - 0.55, 0.9)
		padre.add_child(cordon)

	# Peligros de zona.
	if zona == 2 and fila % 3 == 0 and not es_especial:
		_charco_agua(padre, rng.randf_range(x_min + 1.5, x_max - 1.5), y)
	if zona == 2 and fila % 4 == 2:
		datos["geiseres"].append(Vector3(rng.randf_range(x_min + 1.0, x_max - 1.0), y, 0))
	if zona == 3 and fila % 2 == 1 and not es_especial:
		_charco_lava(padre, rng.randf_range(x_min + 1.8, x_max - 1.8), y)

func _charco_agua(padre: Node3D, x: float, y: float) -> void:
	var ancho := rng.randf_range(3.2, 4.6)
	var plano := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(ancho, 2.3)
	quad.orientation = PlaneMesh.FACE_Y
	plano.mesh = quad
	plano.material_override = _material_agua()
	plano.position = Vector3(x, y + 0.06, 0)
	padre.add_child(plano)
	datos["agua"].append(Rect2(x - ancho * 0.5, y - 0.4, ancho, 1.1))

func _material_agua() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
void fragment() {
	float onda = sin(UV.x * 28.0 - TIME * 2.2 + sin(UV.y * 18.0 + TIME) * 1.6) * 0.5 + 0.5;
	vec3 color = mix(vec3(0.03, 0.30, 0.38), vec3(0.16, 0.62, 0.66), onda * 0.5);
	ALBEDO = color;
	ALPHA = 0.68;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	datos["materiales_agua"].append(mat)
	return mat

func _charco_lava(padre: Node3D, x: float, y: float) -> void:
	var ancho := rng.randf_range(2.8, 4.0)
	var modelo := _modelo(padre, "lava", Vector3(x, y + 0.03, 0),
		Vector3(ancho / 2.0, 1.0, 1.15))
	_tintar(modelo, Color(0.95, 0.30, 0.05), 1.05)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.45, 0.15)
	luz.light_energy = 1.1
	luz.omni_range = 6.5
	luz.position = Vector3(x, y + 0.8, 0.6)
	padre.add_child(luz)
	datos["fogatas"].append({"luz": luz, "base": 1.1, "fase": rng.randf() * TAU})
	datos["lava"].append(Rect2(x - ancho * 0.5, y - 0.3, ancho, 0.95))

# ---------------------------------------------------------------- campamentos
func _campamentos(padre: Node3D) -> void:
	# [zona, posición] — el campamento 0 está en la superficie.
	var sitios := [
		[0, Vector3(9.5, 0.0, -0.5)],
		[1, Vector3(6.0, -54.0, -0.5)],
		[2, Vector3(-6.0, -114.0, -0.5)],
		[3, Vector3(6.0, -174.0, -0.5)],
	]
	for indice in sitios.size():
		var zona: int = sitios[indice][0]
		var pos: Vector3 = sitios[indice][1]
		var modelo := _modelo(padre, "campamento", pos, Vector3.ONE * 1.45)
		if pos.x > 0.0:
			modelo.rotation.y = PI  # mirar hacia el centro de la sima
		# Luz cálida de fogata + partículas.
		var fogata := Cargador.buscar(modelo, "Fogata")
		var pos_fogata := fogata.global_position if fogata != null else pos + Vector3(0, 0.4, 0.6)
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.62, 0.3)
		luz.light_energy = 1.6
		luz.omni_range = 9.0
		luz.position = pos_fogata + Vector3(0, 0.7, 0.5)
		padre.add_child(luz)
		datos["fogatas"].append({"luz": luz, "base": 1.6, "fase": rng.randf() * TAU})
		_particulas_fuego(padre, pos_fogata + Vector3(0, 0.15, 0))
		var farol := Cargador.buscar(modelo, "Farol")
		if farol != null:
			datos["faroles"].append({"nodo": farol, "base": farol.rotation.z,
				"fase": rng.randf() * TAU})
			var luz_farol := OmniLight3D.new()
			luz_farol.light_color = Color(1.0, 0.8, 0.45)
			luz_farol.light_energy = 0.9
			luz_farol.omni_range = 5.5
			farol.add_child(luz_farol)
		if indice > 0:
			_cartel(padre, EconomiaScript.nombre_zona(zona),
				pos + Vector3(-pos.x * 0.55, 3.6, 0), Color(1, 0.88, 0.6), 60)
		datos["campamentos"].append({
			"indice": indice, "zona": zona, "nodo": modelo,
			"posicion": Vector3(pos.x, pos.y, 0),
			"manivela": Cargador.buscar(modelo, "Manivela"),
		})

func _particulas_fuego(padre: Node3D, posicion: Vector3) -> void:
	var particulas := GPUParticles3D.new()
	particulas.amount = 26
	particulas.lifetime = 0.9
	particulas.position = posicion
	var proceso := ParticleProcessMaterial.new()
	proceso.direction = Vector3(0, 1, 0)
	proceso.spread = 14.0
	proceso.initial_velocity_min = 0.9
	proceso.initial_velocity_max = 1.7
	proceso.gravity = Vector3(0, 0.6, 0)
	proceso.scale_min = 0.5
	proceso.scale_max = 1.0
	var degradado := Gradient.new()
	degradado.set_color(0, Color(1.0, 0.75, 0.3, 0.95))
	degradado.set_color(1, Color(0.9, 0.25, 0.05, 0.0))
	var textura := GradientTexture1D.new()
	textura.gradient = degradado
	proceso.color_ramp = textura
	particulas.process_material = proceso
	particulas.draw_pass_1 = _quad_particula(0.16, Color(1, 0.8, 0.4))
	padre.add_child(particulas)

func _quad_particula(tamano: float, color: Color) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(tamano, tamano)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	quad.material = m
	return quad

# ---------------------------------------------------------------- barreras de zona
func _barreras(padre: Node3D) -> void:
	# Derrumbe que tapa la sima hasta cumplir el requisito de la zona.
	var puertas := [
		[1, -50.0, "Cavernas de Cristal"],
		[2, -110.0, "Río Subterráneo"],
		[3, -170.0, "Bosque de Hongos y Magma"],
	]
	for puerta in puertas:
		var destino: int = puerta[0]
		var y: float = puerta[1]
		var raiz := Node3D.new()
		raiz.name = "BarreraZona%d" % destino
		padre.add_child(raiz)
		# Colisión fina: deja paso de cabeza sobre el rellano del campamento.
		var cuerpo := _colision(raiz, Vector3(0, y - 0.25, 0), Vector3(31, 0.5, 3.2))
		var x := -14.0
		while x < 15.0:
			var roca := _modelo(raiz, "roca", Vector3(x, y - 0.15, rng.randf_range(-0.7, 0.4)),
				Vector3.ONE * rng.randf_range(1.5, 2.3), rng.randf() * TAU)
			_tintar(roca, TINTES_ZONA[destino].lightened(0.35), 0.0)
			x += rng.randf_range(1.8, 2.6)
		_cartel(raiz, "⛏ " + str(puerta[2]), Vector3(0, y + 3.1, 0.6),
			Color(1, 0.9, 0.7), 62)
		var cartel := _cartel(raiz, "", Vector3(0, y + 1.9, 0.6),
			Color(1, 0.75, 0.55), 48)
		datos["barreras"].append({"nodo": raiz, "cuerpo": cuerpo,
			"destino": destino, "y": y, "cartel": cartel, "abierta": false})

# ---------------------------------------------------------------- reliquias
func _reliquias(padre: Node3D) -> void:
	# Una por zona, en una repisa lateral escondida tras un salto.
	var sitios := [
		[0, Vector3(10.8, -24.0, 0)],
		[1, Vector3(-8.8, -84.0, 0)],
		[2, Vector3(10.8, -144.0, 0)],
		[3, Vector3(-8.8, -204.0, 0)],
	]
	for sitio in sitios:
		var zona: int = sitio[0]
		var pos: Vector3 = sitio[1]
		# Registrada como plataforma: el registro debe listar TODA
		# superficie pisable (anclas de cuerda y red de seguridad).
		_plataforma(padre, pos.x, pos.y, 4.6, zona)
		_modelo(padre, "roca", pos + Vector3(signf(pos.x) * 1.6, 0, -0.9),
			Vector3.ONE * 1.1, rng.randf() * TAU)
		var modelo := _modelo(padre, "reliquia", pos + Vector3(0, 0.55, 0),
			Vector3.ONE * 1.1)
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.85, 0.4)
		luz.light_energy = 1.0
		luz.omni_range = 4.5
		luz.position = pos + Vector3(0, 1.1, 0.5)
		padre.add_child(luz)
		datos["reliquias"].append({
			"id": RELIQUIAS[zona]["id"], "nombre": RELIQUIAS[zona]["nombre"],
			"efecto": RELIQUIAS[zona]["efecto"], "zona": zona,
			"nodo": modelo, "luz": luz, "posicion": pos + Vector3(0, 0.8, 0),
			"anillo": Cargador.buscar(modelo, "Anillo"), "fase": rng.randf() * TAU,
		})

# ---------------------------------------------------------------- enemigos
func _enemigos(padre: Node3D) -> void:
	# Murciélagos: [x, y] flotando en la sima.
	var murcielagos := [
		[-4.0, -33.0], [5.0, -45.0],
		[-6.0, -69.0], [4.0, -87.0], [-2.0, -102.0],
		[6.0, -123.0], [-5.0, -141.0], [2.0, -159.0],
		[-6.0, -183.0], [5.0, -195.0], [-3.0, -207.0], [4.0, -216.0],
	]
	for sitio in murcielagos:
		var pos := Vector3(sitio[0], sitio[1], 0)
		var modelo := _modelo(padre, "murcielago", pos, Vector3.ONE * 1.55)
		datos["enemigos"].append({"tipo": "murcielago", "nodo": modelo,
			"hogar": pos, "posicion": pos, "fase": rng.randf() * TAU,
			"estado": "ronda", "temporizador": 0.0, "velocidad": Vector3.ZERO,
			"zona": EconomiaScript.zona_de_profundidad(-pos.y)})
	# Cangrejos de roca patrullando repisas (y de la fila, centro, ancho).
	var cangrejos := [
		[-18.0, 7.5], [-42.0, 7.5],
		[-66.0, 7.5], [-90.0, 7.5], [-102.0, -6.0],
		[-126.0, -6.0], [-144.0, 1.0], [-162.0, 7.5],
		[-186.0, 7.5], [-204.0, 1.0], [-216.0, 1.0],
	]
	for sitio in cangrejos:
		var y: float = sitio[0]
		var centro: float = sitio[1]
		var pos := Vector3(centro, y, 0.15)
		var modelo := _modelo(padre, "cangrejo", pos, Vector3.ONE * 1.3)
		datos["enemigos"].append({"tipo": "cangrejo", "nodo": modelo,
			"hogar": pos, "posicion": pos, "fase": rng.randf() * TAU,
			"direccion": 1.0 if rng.randf() < 0.5 else -1.0,
			"x_min": centro - 4.2, "x_max": centro + 4.2, "y": y,
			"chasquido": 0.0, "zona": EconomiaScript.zona_de_profundidad(-y)})

# ---------------------------------------------------------------- ambiente por zona
func _particulas_zonas(padre: Node3D) -> void:
	var ambientes := [
		{"color": Color(1.0, 0.95, 0.55, 0.8), "cantidad": 30, "tamano": 0.09,
			"velocidad": 0.35, "gravedad": Vector3(0, 0.05, 0)},   # luciérnagas/polvo
		{"color": Color(0.75, 0.55, 1.0, 0.75), "cantidad": 34, "tamano": 0.08,
			"velocidad": 0.25, "gravedad": Vector3(0, -0.04, 0)},  # esporas violetas
		{"color": Color(0.55, 0.95, 0.95, 0.55), "cantidad": 30, "tamano": 0.14,
			"velocidad": 0.3, "gravedad": Vector3(0, 0.08, 0)},    # niebla del río
		{"color": Color(1.0, 0.55, 0.2, 0.9), "cantidad": 36, "tamano": 0.07,
			"velocidad": 0.5, "gravedad": Vector3(0, 0.35, 0)},    # brasas
	]
	var limites := [[0.0, -50.0], [-50.0, -110.0], [-110.0, -170.0], [-170.0, -230.0]]
	for zona in 4:
		var y_arriba: float = limites[zona][0]
		var y_abajo: float = limites[zona][1]
		var emisores := 4
		for i in emisores:
			var y := lerpf(y_arriba, y_abajo, (float(i) + 0.5) / emisores)
			var particulas := GPUParticles3D.new()
			particulas.amount = int(ambientes[zona]["cantidad"])
			particulas.lifetime = 7.0
			particulas.position = Vector3(0, y, -1.2)
			particulas.visibility_aabb = AABB(Vector3(-18, -12, -4), Vector3(36, 24, 8))
			var proceso := ParticleProcessMaterial.new()
			proceso.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			proceso.emission_box_extents = Vector3(14, 7, 1.5)
			proceso.direction = Vector3(0, 1, 0)
			proceso.spread = 180.0
			proceso.initial_velocity_min = float(ambientes[zona]["velocidad"]) * 0.4
			proceso.initial_velocity_max = float(ambientes[zona]["velocidad"])
			proceso.gravity = ambientes[zona]["gravedad"]
			proceso.scale_min = 0.7
			proceso.scale_max = 1.4
			var degradado := Gradient.new()
			var c: Color = ambientes[zona]["color"]
			degradado.set_color(0, Color(c.r, c.g, c.b, 0.0))
			degradado.add_point(0.25, c)
			degradado.add_point(0.75, c)
			degradado.set_color(1, Color(c.r, c.g, c.b, 0.0))
			var textura := GradientTexture1D.new()
			textura.gradient = degradado
			proceso.color_ramp = textura
			particulas.process_material = proceso
			particulas.draw_pass_1 = _quad_particula(float(ambientes[zona]["tamano"]), c)
			padre.add_child(particulas)
	# Cascadas del río al fondo de la zona 3.
	for x_cascada in [-10.5, 9.0]:
		var cascada := MeshInstance3D.new()
		var quad_c := QuadMesh.new()
		quad_c.size = Vector2(2.6, 26.0)
		cascada.mesh = quad_c
		cascada.material_override = _material_agua()
		cascada.position = Vector3(x_cascada, -146.0, -4.6)
		padre.add_child(cascada)
		var espuma := GPUParticles3D.new()
		espuma.amount = 30
		espuma.lifetime = 1.6
		espuma.position = Vector3(x_cascada, -158.5, -4.2)
		var proceso_e := ParticleProcessMaterial.new()
		proceso_e.direction = Vector3(0, 1, 0)
		proceso_e.spread = 35.0
		proceso_e.initial_velocity_min = 0.6
		proceso_e.initial_velocity_max = 1.6
		proceso_e.gravity = Vector3(0, -1.2, 0)
		espuma.process_material = proceso_e
		espuma.draw_pass_1 = _quad_particula(0.13, Color(0.8, 1, 1, 0.7))
		padre.add_child(espuma)

# ---------------------------------------------------------------- el Núcleo
func _nucleo(padre: Node3D) -> void:
	var pos := Vector3(0, -222, -1.2)
	var cristal := _prop_pulsante(padre, "cristal", pos, 4.2,
		Color(1.0, 0.62, 0.2), 1.5)
	cristal.rotation.y = 0.4
	for x in [-6.5, 6.5]:
		_prop_pulsante(padre, "cristal", Vector3(x, -222, -0.8), 2.0,
			Color(1.0, 0.5, 0.15), 1.2)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.6, 0.25)
	luz.light_energy = 2.4
	luz.omni_range = 16.0
	luz.position = Vector3(0, -218.5, 1.5)
	padre.add_child(luz)
	datos["fogatas"].append({"luz": luz, "base": 2.4, "fase": 0.0})
	_cartel(padre, "✦ EL NÚCLEO ✦", Vector3(0, -215.8, 0.5),
		Color(1, 0.8, 0.45), 72)
	_cartel(padre, "Sella la expedición en el campamento profundo",
		Vector3(0, -217.2, 0.5), Color(1, 0.92, 0.8), 42)
	# Vetas ricas junto al Núcleo.
	_veta(padre, Vector3(-9.5, -222, -0.4), "oro", 3)
	_veta(padre, Vector3(9.5, -222, -0.4), "oro", 3)
	datos["nucleo"] = Vector3(0, -222, 0)
