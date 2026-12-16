# Bounce Coins — Diseño y balance

## Fantasía y núcleo

Una jaula metálica con monedas corona que rebotan sobre resortes. Es un incremental **activo**: la producción automática (rebotes) convive con una acción del jugador (el pulso con combo) que acelera el progreso si te quedas jugando, sin castigar si te vas (ganancias offline).

Bucle principal: pulsar/rebotar → ganar dinero → generar monedas y mejorar el pad → fusionar 10 iguales en una x12 → desbloquear mundos que multiplican ingresos → repetir a mayor escala, guiado por objetivos con recompensa.

## Qué se corrigió en la v2 (análisis de la v1)

| Problema v1 | Corrección v2 |
| --- | --- |
| Casi sin agencia: solo esperar y comprar | Pulso con recompensa inmediata, impulso visual y combo con ventana de 2,5 s (hasta x3) |
| Primera moneda $18 con ingreso ~$1/rebote (~25 s sin hacer nada) | Primera moneda $10; con pulsos se alcanza en pocos segundos, ~15 s en idle |
| Costo de moneda x1.38 contra ingreso lineal: muro rápido | Crecimiento x1.22 y sin factor por tier |
| Mejorar pad/mundo subía la altura, alargaba el periodo y **bajaba** el ingreso/s | Pad = +25 % de recompensa por nivel; mundos = x2 y x4 de ingreso. La altura solo cambia un poco como efecto visual, con tope |
| Las monedas nuevas nacían con el valor del tier máximo (rompía la fusión) | Nacen siempre en $1; la fusión es la única vía a valores altos |
| Fusión 10 → x10+1, apenas rentable | Fusión 10 → **x12**, con tier visible por escala y tinte |
| Sin offline, objetivos, estadísticas ni formato K/M/B | Offline 50 % (tope 8 h), cadena de 15 objetivos, estadísticas, formato K/M/B/T/Qa/Qi |
| HUD con posiciones duras, botones pequeños sin costo ni estilo disabled | Contenedores responsivos con márgenes, panel superior, botones con costo+efecto y estilo deshabilitado, barra de progreso a la siguiente compra |
| Guardado en disco en cada rebote; popups sin límite | Guardado v5 con throttle de 5 s, pools reutilizados de popups/partículas/anillos, tope de 40 monedas |
| Fondo de mundo no se aplicaba al cargar; variables muertas (combo, pad_level) | Tema de mundo aplicado al cargar; combo en uso, variables muertas eliminadas |
| README prometía combos/multiplicador inexistentes; sin CI en PRs | README veraz, `.gitignore` de Godot y workflow de validación en pull requests |

## Balance v2 (números)

- **Rebote:** valor de la moneda × (1 + 0,25 × nivel de pad) × multiplicador de mundo. Periodo medio ≈ 1,6 s por moneda.
- **Pulso:** base = máx(1, √(valor total en arena)) × multiplicadores × combo (1 + 4 %/golpe, tope x3). Crece con tu arena pero de forma sublineal: ayuda mucho al principio y no rompe el final.
- **Generar moneda:** $10 × 1,22^compras. La 10ª cuesta ~$73; la 20ª ~$530.
- **Pad:** $40 × 1,55^nivel, +25 % de recompensa por nivel (nivel 4 = x2).
- **Auto-fusión:** $200, permanente.
- **Mundos:** $400 (x2) y $4.000 (x4).
- **Fusión:** 10 iguales → x12 el valor (libera 9 huecos de arena y paga 20 % más que las 10 juntas).
- **Offline:** 50 % del ingreso estimado, mínimo 2 min de ausencia, tope 8 h.
- **Objetivos:** 15 metas encadenadas (pulsos, rebotes, monedas, combo, pad, fusiones, mundos) con recompensas de $5 a $5.000 que empujan la siguiente compra.

Ritmo buscado: primera compra en segundos, primera fusión en pocos minutos, primer mundo en una sesión corta, y siempre una meta visible a menos de un minuto de distancia.

## Ideas futuras (roadmap)

1. **Prestigio:** reiniciar a cambio de "coronas eternas" con multiplicador permanente y árbol de mejoras.
2. **Moneda dorada/eventos:** una moneda especial aparece unos segundos; tocarla da sobrecarga x3 temporal o una descarga de dinero.
3. **Logros** con bonus permanentes pequeños (rebotes totales, combo máximo, fusiones…).
4. **Skins** de moneda/pad/jaula desbloqueables por objetivos o prestigio.
5. **Más mundos** con reglas propias (gravedad baja = rebotes rápidos, pad móvil, dos pads).
6. **Mejoras de pulso:** radio de impulso, combo más lento en decaer, pulso crítico aleatorio.
7. **Estadísticas históricas** y gráfica de ingreso/s; exportación/importación de partida.
8. **Tutorial guiado** de 3 pasos para la primera sesión y vibración háptica en móvil al fusionar.

## Notas técnicas

- Física personalizada con substeps a 120 Hz para que las monedas no atraviesen las vigas diagonales; medidas tomadas de los bounds reales de los GLB.
- Guardado en `user://bounce_coins_save.cfg` (v5, con migración desde v2–v4 y timestamp para offline).
- Sonido sintetizado en código (tonos senoidales con envolvente): cero assets externos.
- Las fórmulas de balance son funciones puras probadas en `tests/logic_test.gd`, ejecutadas por CI en cada PR.
