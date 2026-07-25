# Granja Muerta

**Un roguelite de disparos hecho en 11 días, dirigiendo IA de punta a punta.**

Un granjero argentino defiende su campo de una horda de zombis. 20 rondas, 13 personajes, 114 artefactos y bastante humor local. Hecho en Godot 4 con GDScript.

Yo no escribí el código. Diseñé los sistemas, dirigí a la IA que lo escribió, lo jugué hasta encontrarle las costuras y decidí qué se arreglaba primero. Este repositorio es el registro completo de ese proceso: el código, los documentos de diseño, las capturas de cada etapa y los 46 commits que muestran cómo se llegó hasta acá.

> **In English —** *Granja Muerta* is a farm-themed horde roguelite (think Brotato meets Vampire Survivors, with Argentine humor), built in Godot 4 in 11 days. I directed the entire project using AI: I designed the systems, wrote the phase-by-phase specs, playtested every build and made the calls — the AI wrote the GDScript. This repo is the full record: source, living design docs, per-phase screenshots and the commit history. Scroll down for the numbers, the method and the war stories.

---

## Cómo se ve

| | |
|---|---|
| ![Combate en ronda 20](capturas_jefes/combat_r20.png) | ![Los 7 jefes](capturas_jefes/codex_jefes.png) |
| Ronda 20, dificultad alta | Los 7 jefes, a escala |

**Antes y después de la fase 13** — misma escena, después de una auditoría de coherencia visual sin agregar arte nuevo:

| Antes | Después |
|---|---|
| ![Antes](capturas_fase13/ANTES_dif6.png) | ![Después](capturas_fase13/DESPUES_dif6.png) |

Hay capturas de casi todas las fases en las carpetas `capturas_fase*/` — están a propósito, incluidas las feas. El punto del repo es que se vea la evolución, no solo el resultado.

---

## Qué hay adentro

Números contados directo de los archivos de datos del juego, no de memoria:

| | |
|---|---|
| Personajes jugables | **13** (pasiva única, arma inicial, set de ropa y desafío de desbloqueo cada uno) |
| Armas | **61** |
| Artefactos | **114** |
| Piezas de vestimenta | **57**, agrupadas en **17** sets |
| Enemigos | **12** tipos + **7** modificadores de élite |
| Jefes | **7**, con **8** reliquias propias |
| Categorías de sinergia | **10**, con escalones 2/4/6/8/10 |
| Rangos de calidad | **7** |
| Sectores reconstruibles de la granja | **8** (meta-progresión entre partidas) |
| Eventos aleatorios | **5** |
| Mejoras de nivel | **16** |
| Assets de arte | **287** PNG, generados con IA y procesados con un pipeline propio |
| Código | **9.825** líneas de GDScript en 43 scripts |
| Herramientas de apoyo | **25** scripts de Python/PowerShell para auditar, medir y verificar |
| Historial | **46** commits, ~21 fases documentadas |

Una partida completa son 20 rondas con jefes en la 8, la 14 y la 20, seis dificultades y una economía de tienda con fusión de armas por calidad.

---

## Cómo se hizo (esta es la parte interesante)

El juego es la excusa. Lo que este repo demuestra es un método para dirigir IA en un proyecto largo sin que se desarme a la tercera semana.

**Una misión por sesión.** Cada fase es un encargo acotado con criterio de aceptación explícito. Nada de "mejorá el juego": *"la ronda no debe terminar al matar al jefe, porque el jefe suelta una reliquia y el jugador no llega a levantarla"*. Las fases están todas escritas en [`FASES_CODE.md`](FASES_CODE.md) — 150 KB de encargos, reportes y decisiones con su porqué.

**La documentación es la fuente de verdad, no el chat.** Trece documentos vivos ([`ARMAS.md`](ARMAS.md), [`ARTEFACTOS.md`](ARTEFACTOS.md), [`PERSONAJES.md`](PERSONAJES.md), [`SINERGIAS.md`](SINERGIAS.md), [`ENEMIGOS.md`](ENEMIGOS.md), [`CASA.md`](CASA.md), [`ESTILO.md`](ESTILO.md), [`SONIDOS.md`](SONIDOS.md) y compañía). Cuando la IA se contradice con algo de hace cuatro sesiones, el documento gana.

**Marcadores antes de tocar nada grande.** Antes de cada fase riesgosa hay un commit `pre-*` (`pre-audio`, `pre-balance-profundo`, `pre-fase-15-A2`). Es la diferencia entre un experimento y una apuesta.

**Nada se da por hecho: se mide.** El repo tiene un arnés de tests y 25 herramientas para verificar lo que la IA dice que hizo:

- `balance_audit.py` / `ttk_plot.py` — mide daño por segundo y tiempo de matar de verdad, ronda por ronda
- `item_audit.py` — cruza los 114 artefactos contra sus categorías y descripciones
- `art_coverage.py` — encuentra cualquier item sin imagen antes de que lo encuentre el jugador
- `contact_sheet.py` / `card_frames.py` — hojas de contacto para revisar 200 sprites de un vistazo
- `run_test.ps1` — una partida completa de 20 rondas sin intervención humana
- `font_glyphcheck.py`, `audit_cream.py`, `repair_pockets.py` — control de calidad tipográfico y de recortes de arte

**Playtesting como insumo de diseño.** [`JUEGO.txt`](JUEGO.txt) son mis notas crudas jugando, sin editar. Ahí se ve el trabajo real: *"llegué a la ronda 18 y no me sentí en peligro en ningún momento"*, *"ayer conseguí un personaje e hice compras y hoy entré y no tengo nada, revisar guardados"*. Cada una de esas líneas se convirtió después en una fase con solución verificada.

---

## Tres cosas que salieron mal (y cómo se arreglaron)

**El imán que empujaba.** El imán que atrae los drops hacia el jugador se calculaba dividiendo por la distancia. A distancia cero eso da infinito, e infinito por un vector da `NaN`. En vez de atraer los objetos, los mandaba al infinito y el juego se rompía sin tirar un solo error. Se cazó agregando un piso a la distancia y un test de reproducción dedicado (`nan_repro.gd`).

**La batalla contra el fondo blanco.** El arte generado por IA venía con fondo crema que sobrevivía a los recortes automáticos y dejaba bordes sucios y "bolsillos" de color encerrados dentro de los sprites. Tomó tres fases resolverlo bien: una técnica de recorte nueva, un script que detecta los bolsillos (`repair_pockets.py`) y una hoja de contacto para auditar todo el set de un vistazo.

**Las armas de área rompían el juego.** El balance se sentía mal y la reacción fácil era subir números. La causa real era estructural: las armas de área escalan con la cantidad de enemigos y las de objetivo único no, así que a partir de la ronda 12 solo había una build viable. Se arregló con un multiplicador por arquetipo y un techo de objetivos, medido con `ttk_plot.py` antes y después.

---

## Mi rol, sin vueltas

Soy estudiante de la Tecnicatura en Programación de la UTN (Haedo). No escribí el GDScript de este juego: lo escribió Claude Code, dirigido por mí. Lo que puse yo:

- **Diseño de sistemas** — economía, curvas de dificultad, progresión, las 10 categorías de sinergia y cómo interactúan.
- **Dirección técnica** — descomponer el trabajo en fases acotadas, escribir encargos precisos, revisar cada entrega y detectar cuándo la IA se contradice o miente.
- **QA y criterio de producto** — jugar, detectar qué se siente mal y traducir esa sensación en una instrucción accionable.
- **Gestión** — documentación viva, control de versiones, prioridades y no perder trabajo en el camino.

Digo esto de frente porque es el punto: la habilidad no es escribir la línea de código, es saber qué hay que construir, en qué orden, y darse cuenta cuándo lo que volvió está mal.

---

## Documentos de diseño

| Documento | De qué va |
|---|---|
| [`FASES_CODE.md`](FASES_CODE.md) | El diario completo del proyecto: encargos, reportes y decisiones |
| [`ESTADISTICAS.md`](ESTADISTICAS.md) | Estadísticas base y cómo escalan |
| [`SINERGIAS.md`](SINERGIAS.md) | Las 10 categorías y sus escalones |
| [`PERSONAJES.md`](PERSONAJES.md) | Los 13 personajes y sus desbloqueos |
| [`ARMAS.md`](ARMAS.md) · [`ARTEFACTOS.md`](ARTEFACTOS.md) · [`VESTIMENTA.md`](VESTIMENTA.md) | Los items y su balance |
| [`ENEMIGOS.md`](ENEMIGOS.md) | Enemigos, élites y jefes |
| [`CASA.md`](CASA.md) · [`GRANJA_SECTORES.md`](GRANJA_SECTORES.md) | Meta-progresión entre partidas |
| [`MAPA.md`](MAPA.md) · [`ESTILO.md`](ESTILO.md) · [`ANIMACIONES.md`](ANIMACIONES.md) | Dirección de arte |
| [`SONIDOS.md`](SONIDOS.md) | Motor de audio y reglas anti-saturación |

---

## Estado: a mitad de camino, y a propósito

**Esto es un proyecto en desarrollo activo, no una obra terminada.** El juego es jugable de punta a punta —se puede empezar una partida, llegar a la ronda 20 y ganar— pero está a mitad de etapa: hay balance por afinar, arte por reemplazar, sistemas a los que les falta pulido y una lista de pendientes viva en [`FASES_CODE.md`](FASES_CODE.md).

Publico el repo ahora, en este estado, porque el proceso es la mitad del punto. Se va a seguir trabajando fase por fase, y cada una queda documentada acá. Si volvés en un mes, va a estar mejor y vas a poder ver exactamente qué cambió y por qué.

Destino: Steam, cuando esté listo.

**Correr el proyecto:** abrir la carpeta `GranjaMuerta/` con Godot 4.

---

## Licencia

Todos los derechos reservados. El código está publicado para que se pueda leer y revisar; no está licenciado para uso, copia, modificación ni redistribución.

---

## Contacto

**Pedro Galbusera** — Ituzaingó, Buenos Aires, Argentina

- Mail: **pedrogalbusera@gmail.com**
- WhatsApp: **+54 9 11 3945-9264**
- GitHub: [@pedrogalbusera-code](https://github.com/pedrogalbusera-code)

Estudiante de la Tecnicatura Universitaria en Programación (UTN Haedo). Abierto a proyectos, colaboraciones y charlas sobre dirigir IA en proyectos largos.
