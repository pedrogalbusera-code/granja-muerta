# MENÚ Y NAVEGACIÓN — GRANJA MUERTA

## PRINCIPIO RECTOR
**El menú no es una lista de botones: es un lugar.** Volvés a tu casa después de cada run. Todo se navega desde el living y el patio de la granja — nada de pantallas abstractas. Solo el título y las opciones son "menú" clásico.

---

## MAPA DE PANTALLAS

```
[1] TÍTULO
     │  Jugar
     ▼
[2] EL LIVING (hub central)
     ├─ Chimenea / puerta ──► [3] SALIR A JUGAR (personaje → dificultad → run)
     ├─ Biblioteca y cuadros ─► [4] COLECCIÓN / CÓDICE
     ├─ Puerta al patio ─────► [5] MAPA DE LA GRANJA (9 sectores)
     │                              └─► [6] SECTOR (mejoras)
     ├─ Radio vieja ─────────► [7] OPCIONES
     └─ Personajes desbloqueados sentados/parados en sus lugares
                                    │
                            (después de la run)
                                    ▼
                          [8] FIN DE RUN → vuelve a [2]
```

---

## [1] PANTALLA DE TÍTULO
- **Fondo**: la granja al atardecer (el concept del mapa), con humo saliendo de la chimenea y algún zombie caminando lento en el horizonte. Quieto pero vivo.
- **Título "GRANJA MUERTA"**: tipografía **Smokum** (western), grande, centrado arriba. Es el ÚNICO lugar donde se usa Smokum.
- **Opciones** (Rye, en columna, centradas abajo): `JUGAR` · `OPCIONES` · `SALIR`
- Al pasar el mouse: la opción se ilumina levemente y suena un clic seco.
- Abajo a la derecha, chiquito (Cabin Condensed): versión del juego.

## [2] EL LIVING — HUB CENTRAL
La ilustración del living con chimenea encendida, luz cálida. **Zonas clicables (hotspots)**, cada una con su nombre apareciendo al pasar el mouse (Vollkorn SC):

| Zona | Lleva a | Detalle visual |
|---|---|---|
| **La puerta de entrada** | Salir a jugar [3] | Se ve el patio afuera; de noche en dif altas |
| **Biblioteca y cuadros** | Colección [4] | Se llena de libros y cuadros a medida que descubrís cosas |
| **Puerta lateral / ventana al patio** | Mapa de la granja [5] | Muestra los sectores reconstruidos de fondo |
| **Radio vieja sobre el mueble** | Opciones [7] | Suena un chirrido de sintonía al abrir |
| **Personajes** | Selección rápida | Los desbloqueados están en sus lugares (ver `CASA.md`); click en uno = elegirlo para la próxima run |

- **HUD permanente del living** (esquina superior, Cabin Condensed): Materiales · Semillas · Reliquias · (dif 5+) Chapa · Hueso · Ceniza.
- **Esquina inferior izquierda**: "Próximo desbloqueo: [nombre] — 85%" con barrita. El anzuelo siempre visible.

## [3] SALIR A JUGAR — dos pasos, no una pantalla
**Paso A — Elegir personaje**: fila/grilla de retratos. El seleccionado se ve grande a la izquierda con: nombre (Vollkorn SC grande), pasiva, arma inicial, conjunto, categorías afines/enemiga (chips), y su HP. Los bloqueados en silueta con su desafío escrito abajo ("Ganá una run con el Granjero").
**Paso B — Elegir dificultad**: las 6 en fila con su nombre (El brote → La cosecha final), la hora del día como fondo de cada tarjeta, y debajo qué agrega. Las bloqueadas con 🔒 y el requisito. Botón grande `EMPEZAR` (Rye).

## [4] COLECCIÓN / CÓDICE
- Entrada desde la biblioteca. Pestañas: **Armas · Artefactos · Vestimenta · Enemigos · Jefes · Personajes**.
- Grilla de fichas chicas; lo no descubierto en silueta con "???".
- Al hacer click, ficha grande: imagen, nombre (Vollkorn SC), descripción con humor (Vollkorn itálica), stats/efecto (Cabin Condensed), categorías.
- Contador arriba: "Descubiertos: 187 / 320".

## [5] MAPA DE LA GRANJA — los 9 sectores
Vista del patio/granja desde arriba en modo ilustración, con los sectores en su lugar físico:
- **Reconstruidos**: se ven completos, con vida (humo, luz, movimiento).
- **Sin reconstruir**: en ruinas, grisados, con el costo flotando encima.
- **Bloqueados** (requieren Reliquias o dif alta): con candado y su requisito.
- Click en un sector → [6].

## [6] PANTALLA DE SECTOR
- Ilustración del sector arriba (cambia según su nivel de reconstrucción).
- Lista de mejoras: nombre (Vollkorn SC), qué da (Vollkorn), nivel actual (ej. 3/5), costo del siguiente y botón `MEJORAR` (Cabin Condensed).
- Las de nivel MAX se ven distintas (marco dorado) y muestran el material especial que piden.
- Botón `RESPEC` abajo con confirmación (devuelve el 80%).

## [7] OPCIONES
Pantalla simple sobre fondo del living difuminado. Secciones: **Audio** (master, SFX, música, ambiente) · **Video** (pantalla completa, tamaño de píxel del shader) · **Juego** (modo menos sangre, mostrar FPS) · **Datos** (borrar partida, con doble confirmación).

## [8] FIN DE RUN (victoria o derrota)
- Título grande en Rye: `¡VICTORIA!` o `MORISTE`.
- Resumen: ronda alcanzada, kills, oro total, nivel, tiempo.
- **Recompensas ganadas**, animadas entrando de a una con su sonidito: Materiales, Semillas, Reliquias, desafíos avanzados, desbloqueos nuevos.
- Botones: `VOLVER A LA CASA` (principal) y `REINTENTAR` (mismo personaje y dificultad).

---

## TIPOGRAFÍA POR ELEMENTO (resumen)
| Elemento | Fuente |
|---|---|
| Título del juego | **Smokum** (solo ahí) |
| Botones grandes, títulos de pantalla, VICTORIA/MORISTE, RONDA X | **Rye** |
| Nombres de items, armas, personajes, sectores | **Vollkorn SC** |
| Descripciones, textos del códice, humor (itálica) | **Vollkorn** |
| HUD, stats, números, costos, contadores | **Cabin Condensed** |

## REGLAS DE NAVEGACIÓN
1. **ESC siempre vuelve atrás** un nivel; desde el living, ESC abre el menú de salir del juego.
2. **Ninguna pantalla a más de 2 clicks del living.**
3. **Transiciones cortas** (0.2-0.3 s, fundido o deslizamiento). Nada de esperar.
4. **Todo navegable con teclado y joystick**, no solo mouse (importante si algún día va a Steam).
5. **Cada pantalla mantiene el fondo de la casa** (difuminado si hace falta): nunca se pierde la sensación de estar en tu granja.
