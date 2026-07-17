# MAPA — EL PATIO DE LA GRANJA

## Concepto

Arena contenida estilo Brotato (no mapa infinito): **el patio de la granja**, rodeado de cerca de madera. Todo lo que está fuera de la cerca es escenografía viva — el mundo sigue existiendo alrededor mientras vos peleás adentro. La casa se ve A LO LEJOS con las ventanas iluminadas y la chimenea largando humo: es el recordatorio constante de qué estás defendiendo (y a dónde volvés entre runs).

## LAS 4 CAPAS DEL MAPA (de adentro hacia afuera)

### Capa 1 — El patio (zona jugable)
- Pasto pisoteado y parches de tierra seca; huellas de tractor, charcos después del evento lluvia.
- **SIN obstáculos** (decisión de Lau, 14/07): el patio es limpio — el kiting nunca se traba. El tractor, fardos y pozo pasan a ser decoración FUERA de la cerca (capa 3).
- Acá se plantan las estructuras [E] del jugador y quedan las manchas de sangre de toda la ronda.
- **Tamaño (REVISADO 15/07 tras playtesting con arte)**: el mapa vuelve al tamaño PRE-Fase 9 (antes del -20%). La arena NO entra toda en pantalla: la **cámara sigue al personaje** (seguimiento suave). La casa del horizonte queda al norte, fuera de vista desde el centro — **hay que caminar hacia arriba para verla** (la descubrís jugando, mejor narrativa). Campos de trigo altos tapan parte del fondo para dar profundidad. Los animales del fondo quedan ESTÁTICOS (sin animación de movimiento).

### Capa 2 — La cerca (el borde)
- Cerca de madera perimetral, vieja y remendada, con tramos caídos. Es el límite visual y físico de la arena.
- **SPAWN: los zombies salen DE LA TIERRA** (emergen del suelo dentro del patio). Secuencia rápida: la tierra se agrieta y burbujea (~0.5 seg de aviso, leíble) → el zombie irrumpe con animación de salida → queda un pozo/tierra removida que se desvanece. Total: rápido, sin tiempos muertos.
- Regla de fairness: nunca spawnean encima del jugador — anillo de exclusión alrededor (excepción: el enemigo Enterrador, cuya identidad es justamente ignorar esa regla).
- Ventaja de diseño: el peligro puede aparecer en cualquier parte del patio → el jugador nunca se relaja en una "esquina segura", y la niebla/noche de dificultades altas hace los avisos más difíciles de ver.

### Capa 3 — El campo (escenografía viva, fuera de la cerca)
- Vegetación: cultivos altos (maíz, trigo), árboles dispersos, un molino de viento girando, un silo, un espantapájaros lejano.
- **Animales pastando**: vacas, ovejas, gallinas fuera de la cerca. Detalle vivo: cuando una horda pasa cerca de ellos, HUYEN — el campo reacciona al peligro. En dificultades altas (noche eterna), directamente no hay animales: ya no quedan.
- Los zombies emergen de entre los cultivos y caminan hacia los huecos de la cerca — se los ve venir de lejos (anticipación).

### Capa 4 — El horizonte
- **La casa de la granja a lo lejos, ubicada A UN COSTADO** (esquina superior del fondo, no centrada — más natural en 2D y no compite con el centro de la acción): ventanas con luz cálida, chimenea con columna de humo constante (más humo = más sectores reconstruidos en la meta-progresión: la casa del horizonte refleja tu progreso).
- Cerros/campo abierto. Paralaje sutil entre capas 3 y 4 al moverse.

## HORA Y CLIMA POR DIFICULTAD (1 → 6: cada vez más tarde)

| Dif. | Hora | Luz |
|---|---|---|
| 1 | Mediodía | Pleno sol, todo legible — para aprender |
| 2 | Media tarde | Luz cálida, sombras largas |
| 3 | Atardecer | Dorado/naranja (el look del concept art elegido) |
| 4 | Crepúsculo | Azulado, últimas luces, las ventanas de la casa brillan más |
| 5 | Anochecer | Luna alta, visibilidad reducida en los bordes |
| 6 | **Noche pura** | Oscuridad total, solo luna + luz de la casa + resplandores (drops, fuego, láser). Los avisos de spawn casi no se ven |

Implementación barata: misma escena + overlay/tinte de color por dificultad (lo hace Code con un CanvasModulate/shader, sin arte extra). Los eventos climáticos (lluvia, niebla) se montan encima de cualquier hora.

## REGLAS DE LEGIBILIDAD (no negociables)

1. El suelo del patio es de **bajo contraste y colores apagados** — nada del piso compite visualmente con enemigos, drops o proyectiles.
2. Enemigos en tonos fríos contra suelo cálido; drops y VFX son lo más saturado de la escena (junto a la sangre).
3. La escenografía (capas 3-4) más oscura/desaturada que el patio: el ojo queda anclado en la zona jugable.
4. Cámara top-down con leve ángulo 3/4 (se ven frentes de objetos, como Brotato/VS), zoom fijo.

## VARIACIONES

- Un solo mapa base (el patio) con variaciones por hora/clima/dificultad y por eventos de ronda (niebla, lluvia, apagón) — mismo layout, otra piel.
- Futuro/DLC: otros patios (el corral, el campo de maíz, el granero por dentro) reutilizando las 4 capas.

## NOTA DE PRODUCCIÓN

El mapa es de las piezas de arte más grandes pero es UNA sola pieza (+ variaciones de luz por shader/overlay, que las hace Code). La escenografía viva (animales, molino, humo) son sprites animados simples en loop. Prioridad de producción: después de items y personajes.
