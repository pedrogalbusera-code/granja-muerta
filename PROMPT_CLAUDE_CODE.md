# PROMPT PARA CLAUDE CODE — "GRANJA MUERTA" (nombre provisorio)

> Copiá todo lo que sigue y pegalo en Claude Code como primer mensaje del proyecto.

---

Quiero que desarrolles un videojuego 2D top-down estilo **Brotato / Vampire Survivors** (arena survivor por rondas) en **Godot 4.x con GDScript**. Trabajá de forma incremental: primero el prototipo jugable, después los sistemas. No avances a la siguiente fase hasta que la actual compile y sea jugable.

## Concepto

**Un granjero se defiende de hordas de zombies en su granja.**
- La granja entera es el mapa (arena única, vista top-down).
- La casa de la granja es la base/menú del jugador: no se recorre, es solo una pantalla con fondo de living con chimenea (sensación de hogar). Ahí se mejoran armas, armaduras y habilidades entre runs.

## Loop de juego (modelo Brotato)

1. Run de **20 rondas** con oleadas de enemigos generadas aleatoriamente. Ronda 10: mini-boss. Ronda 20: boss final.
2. Entre rondas: **tienda** con 4 slots (armas / artefactos / mejoras de stats), reroll pagando oro (costo creciente) y opción de "lock" para congelar un item para la próxima tienda.
3. **6 dificultades (1-6)** desbloqueables: más daño y velocidad enemiga (moderado, sin romper jugabilidad) y tipos de enemigos exclusivos por dificultad.
4. Enemigos **élite** en cada ronda: sueltan más recursos y tienen probabilidad de dropear partes de vestimenta. La probabilidad escala con la stat de **Suerte** del personaje.
5. Muerte o victoria → volvés a la casa (meta-progresión permanente).

## Personajes

- Al menos **10 personajes desbloqueables** vía desafíos (ej.: "ganá una run solo con armas cuerpo a cuerpo").
- Cada personaje: arma inicial propia, **pasiva característica**, un artefacto propio y **un conjunto de vestimenta propio** (cabeza/torso/piernas, cada parte da una stat).
- Al desbloquear un personaje, su artefacto queda desbloqueado permanentemente para todas las runs (aparece en el pool de la tienda).

## Armas

- **Cuerpo a cuerpo**: espadas, cuchillos, hachas, herramientas de granja (rastrillo, escoba, horquilla).
- **A distancia**: armas antiguas, armas modernas, explosivos, láser.
- Hasta **6 armas equipadas** que atacan automáticamente (auto-ataque; el jugador solo se mueve, como Brotato). Armas fusionables/mejorables por nivel (I-IV).

## Artefactos (items pasivos)

Objetos humorísticos con efectos pasivos: cerveza, porro, revista para adultos, cigarrillo, comida chatarra, cinturón, etc. Cada uno con trade-offs (ej.: cerveza = +daño cuerpo a cuerpo, -velocidad). Diseñá 30+ para el pool inicial.

## Vestimenta (armadura)

- 3 slots: **cabeza, torso, piernas**.
- Conjuntos completos (los de personaje, con bonus de set) y piezas sueltas dropeadas por élites.
- Cada pieza sube stats y sinergiza con armas/artefactos vía categorías.

## Sistema de CATEGORÍAS (clave — como los tags de Brotato)

- Toda arma, artefacto y vestimenta tiene una o más categorías (ej.: Granja, Alcohol, Pesado, Preciso, Explosivo, Antiguo, Moderno, Láser…).
- **Cuantos más items de la misma categoría tengas, mayores bonus escalonados** (ej.: 2/4/6 items → +bonus creciente de stats propias de esa categoría).
- Las categorías también aumentan la probabilidad de que la tienda ofrezca items de esa categoría (como los tags de armas de Brotato).

## Estadísticas

Basate en stats típicas de roguelike/RPG. Primarias: HP máx, Regeneración, Robo de vida, Daño %, Daño cuerpo a cuerpo, Daño a distancia, Velocidad de ataque, Prob. crítico, Armadura, Esquiva, Velocidad de movimiento, **Suerte**, Cosecha (ingreso pasivo de oro por ronda, temático de granja). Secundarias: knockback, rango de recolección, XP %, precio de tienda %. Todo item puede subir y bajar stats (trade-offs siempre).

## Game feel (lecciones de la investigación — no negociables)

- **Recompensa constante**: los enemigos dropean XP/oro visibles que se atraen al jugador (imán); level-up en run = elección de 1 entre 4 mejoras de stats.
- **Fantasía de poder**: empezar débil y terminar rompiendo la pantalla en cada run. La curva de spawns debe crecer más rápido que el jugador a mitad de run y dejar que el jugador la supere al final si armó bien la build.
- **Claridad visual**: cientos de enemigos en pantalla sin ruido — siluetas legibles, daño flotante, hit-flash blanco, screen shake sutil.
- **Runs cortas**: 15-25 minutos máximo.
- **Meta-progresión**: desbloqueos (personajes, artefactos, dificultades) que hacen que perder también premie.

## Requisitos técnicos

- **Godot 4.x, GDScript**, pixel art placeholder (rectángulos/sprites simples primero; el arte se reemplaza después).
- Enemigos con **object pooling** y física simplificada (sin physics engine completo por enemigo) para soportar 300+ enemigos en pantalla a 60 FPS.
- Datos de armas, artefactos, vestimenta, enemigos y personajes en **Resources (.tres) o JSON** — nada hardcodeado, todo balanceable sin tocar código.
- Guardado local (desbloqueos, dificultades, stats de meta-progresión).
- Estructura de carpetas limpia: `scenes/`, `scripts/`, `data/`, `assets/`.

## Plan de fases (seguí este orden)

1. **Prototipo**: jugador que se mueve, 1 arma auto-ataque, zombies que persiguen, XP/oro, 3 rondas, HUD básico.
2. **Tienda + stats + rondas 1-20** con escalado de spawns.
3. **Sistema de categorías + artefactos + vestimenta + élites con drops.**
4. **Personajes (los 3 primeros) + casa/menú de meta-progresión + guardado.**
5. **Dificultades 1-6, bosses de ronda 10 y 20, los 10 personajes, balance.**

Empezá por la Fase 1. Antes de escribir código, mostrame la estructura del proyecto que proponés.
