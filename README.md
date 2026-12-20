# Descenso Infinito v1 — Godot 4.4

Incremental de expediciones 2.5D para celular Android (horizontal 1280×720,
renderer Compatibility). Bajas capa por capa hacia el Núcleo del mundo:
minas, decides si seguir o extraer antes de quedarte sin luz, vendes en los
campamentos y mejoras tu equipo entre expediciones.

## El juego

- **Una sima conectada de ~230 m** con 4 zonas: Raíces y Piedra (0 a −50 m),
  Cavernas de Cristal (−50 a −110), Río Subterráneo y Ruinas (−110 a −170) y
  Bosque de Hongos y Magma (−170 a −230). Repisas, puentes y cuerdas entre
  niveles; fondo con parallax por capas, niebla y partículas por zona.
- **Campamento por zona**: vender botín, tienda de mejoras y cabrestante
  (viaje rápido entre campamentos descubiertos). Cerca del campamento se
  recargan batería y salud.
- **Puertas de zona** bloqueadas por derrumbes con cartel de requisito:
  Cristal pide Lámpara nv.2 o Pico nv.2; Río pide Botas nv.2; Magma pide
  Arnés nv.2 y Lámpara nv.4.
- **Minado**: vetas por zona (cobre 5, cristal violeta 18, jade fluvial 45,
  obsidiana 90, oro magmático 160). Cada golpe suelta minerales que recoges
  caminando o con tu dron; la veta se agota y reaparece al minuto.
- **Reliquias**: una escondida por zona, con bonos permanentes
  (+25% venta, +50% batería, +20% velocidad, bots ×2).
- **8 mejoras** con niveles y costos crecientes (×1.14–1.18): Pico, Mochila,
  Lámpara, Botas, Arnés, Refinería, Dron recolector y Bots excavadores.
  La primera mejora cuesta ≤60 minerales.
- **Automatización**: los drones recogen minerales sueltos; los bots trabajan
  en tus campamentos y generan minerales/segundo, también sin jugar
  (tope 8 h al 60%, con aviso al volver).
- **Peligro**: murciélagos que se lanzan en picada, cangrejos de roca que
  patrullan, rocas que caen, géiseres y charcos de lava. Salud 100 y batería
  de 180 s base (el radio de luz se encoge al bajar). Si mueres o se apaga la
  lámpara, te rescatan al último campamento y pierdes el 40% del botín.
- **Progresión**: un solo objetivo visible («Siguiente paso»), medidor de
  profundidad, 14 logros y **prestigio**: al llegar al Núcleo (−220 m) puedes
  sellar la expedición en el campamento profundo y ganar Fragmentos del
  Núcleo (+10% de ingreso permanente cada uno), conservando reliquias y logros.
- **Guardado** local versionado en `user://descenso_infinito.json`, con
  autoguardado, ajustes de volumen/silencio y borrado con confirmación.

## Controles

- **Táctil**: ◀ ▶ moverte · ⬆ saltar · ⛏ minar/interactuar (mantener para
  minar) · botones de cuerda contextuales · 🪢 Cabrestante junto a un
  campamento · ⏸ pausa · 🏆 logros.
- **Teclado**: flechas o A/D moverte · Espacio saltar · E/F minar e
  interactuar · W/S o ↑/↓ cuerdas · Q cabrestante · M silencio · Esc/P pausa.

## Código

| Archivo | Qué hace |
|---|---|
| `scripts/main.gd` | Orquestador: jugador, minado, enemigos, peligros, automatización, objetivos/logros, guardado. |
| `scripts/mundo.gd` | Construye la sima completa por código desde los modelos. |
| `scripts/economia.gd` | Lógica pura y testeable (costos, venta, offline, prestigio, puertas). Lee `data/balance.json`. |
| `scripts/ui.gd` | Título, HUD, tienda, viaje, logros, pausa y botones táctiles. |
| `scripts/animador.gd` | Animación por rigs: explorador (idle, correr, salto, trepa, pico, daño, celebrar) y criaturas. |
| `scripts/cargador_modelos.gd` | Carga `assets/<nombre>.glb.b64` (base64 → GLTFDocument, con caché). Placeholder solo si falta el modelo. |
| `scripts/audio.gd` | Carga `assets/audio/<nombre>.wav.b64` a `AudioStreamWAV`, pool de efectos y música en loop. Sin archivo = silencio. |
| `data/balance.json` | Todos los números del juego (reutilizable en un port). |
| `tests/test_v1.gd` | Tests headless de lógica: `godot --headless --path . --script tests/test_v1.gd` |
| `tests/simulacion.gd` | Simulación de gameplay headless (minar→vender→comprar→rescate→viaje→prestigio). |
| `tests/captura.gd` | Capturas de verificación con Xvfb en `/tmp/descenso_*.png`. |

### Modelos y audio (contrato)

Los modelos viajan como `assets/<nombre>.glb.b64` y los sonidos como
`assets/audio/<nombre>.wav.b64` (el export incluye `*.b64`). Nodos que el
código anima: explorador (`Cadera>Torso`, `Cabeza`, `BrazoSupL/R`,
`AntebrazoL/R`, `Pico`, `Mochila`, `BufandaCola`, `MusloL/R`, `PiernaL/R`),
murciélago (`AlaL/AlaR`), cangrejo (`GarraL/GarraR`, `Pata1..6`), dron
(`Rotor`), bot (`Brazo`, `Taladro`), campamento (`Manivela`, `Farol`,
`Fogata`), veta (`Mineral`, se tiñe por mineral), reliquia (`Anillo`).
Plataforma y puente con origen en la superficie superior; cuerda colgando
desde su origen (6 m). Sonidos: `pico_roca`, `pico_cristal`, `recoger`,
`vender`, `comprar`, `dano`, `murcielago`, `click`, `extraer`, `reliquia`,
`salto`, `aterrizar`, `musica_cueva` (loop).
