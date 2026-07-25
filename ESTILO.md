# ESTILO VISUAL — GRANJA MUERTA (v2: cómic entintado + pixelación por shader)

## DECISIONES TOMADAS (14/07/2026)

- **Camino A confirmado**: el arte se produce PINTADO (cómic entintado) y la pixelación la aplica Code con un shader global en Godot (pixelate + paleta limitada). Pixelado uniforme en todo, animaciones baratas por rig esqueletal.
- **Referencia oficial del look final**: zombie caminante híbrido — guardado en Canva: https://www.canva.com/d/mBqPtC0XyQUhbsG (ese nivel de pixelación es el objetivo del shader).
- **Referencia oficial del mapa/mundo**: concept del patio al atardecer — https://www.canva.com/d/X3FwyUw-kez6vfX
- Pipeline validado: Claude diseña prompts → Canva genera → Lau elige → Code integra (recorte, escala, shader).
- **Referencia oficial de ÍCONOS de items**: la cerveza "medio dibujada con toque de píxeles" — https://www.canva.com/d/GzRnJ9oowtLbOwZ. Todos los íconos del juego siguen ese nivel de dibujo y pixelación.
- Los items argentinos y los que tienen referencia personal de Lau (fotos) quedan PENDIENTES: Lau manda las fotos y de ahí salen los prompts. No producir esos sin su referencia.

Objetivo: **cartoon semi-realista, grotesco con humor, estilo cómic entintado**. Referentes: Borderlands ("hand-painting with integrated inks"), The Walking Dead de Telltale ("Living Ink", basado en la tinta del cómic de Tony Moore), No I'm Not a Human (lo sucio/análogo), y como referentes 2D directos: **Hades** (pintado a mano, juego de acción con hordas) y **Darkest Dungeon** (el trazo de tinta).

## EL HALLAZGO CLAVE (de la investigación)

Borderlands NO es cel-shading automático: las líneas negras y sombras están **dibujadas a mano sobre la textura**, con apenas un filtro de bordes que las refuerza. Telltale igual: texturas pintadas emulando tinta de cómic. **El estilo vive en cómo se dibuja el asset, no en la tecnología.** Para un juego 2D esto es ideal: no hay shaders complejos que programar — hay que producir los sprites ya entintados.

## LAS 5 PROPIEDADES DEL ESTILO (la ley de cada asset)

1. **Línea de tinta de grosor variable**: contorno exterior grueso (4-6px a resolución de trabajo), líneas internas finas (arrugas, pliegues, detalles). Trazo imperfecto, dibujado, nunca perfectamente limpio.
2. **Cel-shading duro**: 2-3 tonos planos por color (base + sombra + luz opcional), bordes de sombra definidos. CERO degradados suaves.
3. **Hatching (rayado)**: sombras profundas y texturas con líneas paralelas/cruzadas de historieta. También en el suelo, madera, telas.
4. **Suciedad pintada**: manchas, desgaste, grietas, mugre — todo dibujado a mano. La granja está viva pero venida abajo.
5. **Proporciones semi-realistas exageradas**: cuerpos creíbles con rasgos empujados — manos grandes, mandíbulas fuertes, zombies grotescos pero expresivos (más risa nerviosa que terror).

## TONO: GROTESCO CON HUMOR

Ya no es "tierno": es **crudo pero cómico**. Los zombies son feos, babean, se les ven los dientes — pero sus expresiones son bobas y sus muertes exageradas. El humor está en la expresividad y en el gore desmedido de historieta, no en lo adorable.

## PALETA

- Base **desaturada y terrosa** (verdes secos, marrones, grises cálidos) — el mundo con polvo y óxido.
- Papel/fondo con tinte crema sucio en UI y menús.
- **La sangre sigue siendo el rojo más saturado del juego** y casi el único rojo: salpicaduras de tinta roja sobre mundo apagado.
- Acentos saturados solo en: sangre, drops (oro/XP), rangos de items y avisos de peligro.

## EL GORE EN CONCRETO

- Muerte: salpicadura estilo tinta (splatter irregular, como plumada cargada) + mancha que persiste la ronda.
- Crítico/explosión: desmembramiento cómico con partes que vuelan, dibujadas con el mismo trazo.
- Los impactos generan "onomatopeyas visuales" opcionales de historieta en élites y bosses (¡CRACK!, ¡SPLAT!) — a evaluar, refuerza el lenguaje cómic.
- El jugador no sangra igual: viñeta roja en bordes de pantalla al recibir daño.
- Modo "menos sangre" en opciones.

## CÓMO SE PRODUCE (pipeline realista)

**Code NO dibuja** — Code implementa e integra. Los assets se producen fuera y Code los mete al juego. División de trabajo:

**Assets (fuera de Code):**
1. **Hoja de estilo primero**: 1 personaje + 1 zombie + 2 items + 1 pedazo de suelo, mismo trazo, misma paleta. Es la ley contra la que se compara todo.
2. Producción por **generación de imágenes con IA** (Midjourney, SDXL, etc.) usando SIEMPRE el mismo prompt-base de estilo + la hoja como referencia, con retoque manual; o **artista** para personajes/bosses clave y IA para el volumen (100+ items). Las fotos que mande Lau sirven de referencia de contenido — siempre se redibujan al estilo.
3. Los íconos de items van primero (estáticos, máximo impacto en tienda), después sprites animados, después mapa/UI.

**Lo que sí hace Code (se lo pedimos cuando toque):**
- **Animación PROCEDURAL por código (decisión 14/07: plan A)**: como Brotato — sprites estáticos con bamboleo, inclinación, squash & stretch al caminar; arco del arma al atacar; flash + sacudida al recibir daño; muerte = 2-3 recortes del sprite volando + sangre. Cero frames dibujados, 100% automatizable, y con el shader de pixelado encima se ve perfecto a escala de juego. Los BOSSES (7) son la excepción: rigs esqueletales simples con Skeleton2D, que Code escribe como escenas con keyframes y se pulen iterando.
- Recorte de fondos de los assets de Canva en lote (background removal automatizado en la máquina de Lau).
- Shader sutil de **grano de papel** sobre la pantalla y **viñeta** — vende el look análogo.
- Sistema de **salpicaduras/manchas de tinta** (partículas con sprites de splatter).
- Outline dinámico solo para legibilidad (resaltar élites/drops), no para el estilo.

**Performance**: sprites pintados en alta resolución van a atlas de texturas; con cutout animation y pooling, 300+ enemigos no son problema en Godot.

## TIPOGRAFÍA OFICIAL (elegida por Lau, 19/07)

Familia base: **VOLLKORN** (serif robusta y rural, OFL) en todos sus roles + **SMOKUM** (display western) EXCLUSIVA para el título del juego.

| Rol | Fuente |
|---|---|
| Nombres de items/armas (cartas de tienda, fichas de colección) | **Vollkorn SC** bold (versalitas) |
| Descripciones, códice, tooltips | **Vollkorn** regular; itálica para humor/flavor |
| HUD, botones, stats, números, panel Tab | **Cabin Condensed** (la sans compañera de la muestra 3) |
| Números de daño flotantes | Cabin Condensed bold + contorno oscuro |
| "RONDA X", VICTORIA/DERROTA, nombres de jefe | **Rye** (display western, legible en palabras largas — refinado por Lau el 25/07; antes decía Vollkorn SC) |
| **TÍTULO DEL JUEGO — solo ahí** | **SMOKUM** (western, da el golpe de lejano oeste; no usarla en ningún otro lado para que no pierda fuerza) |

## LA TIENDA = LA MESA DE TRUCO (idea de Lau, 14/07/2026 — implementar al final, en la etapa de tienda/Fase 6+)

Las cartas de la tienda son **naipes españoles** (referencia: foto de cartas de truco de Lau — guardar en `referencias/`). El naipe español ya ES nuestro estilo: tinta negra gruesa, colores planos (rojo/verde/turquesa/amarillo), papel crema desgastado con manchas.

**Anatomía de la carta de tienda:**
- Marco negro fino con esquinas cortadas (como el naipe real) sobre papel crema sucio.
- **Número de esquina = RANGO del item (1-6)**: Tierra=1 ... Rubí=6, arriba a la izquierda y abajo a la derecha invertido, como un naipe de verdad. **El número va PINTADO del color de su rango** (1 marrón tierra, 2 naranja cobre, 3 gris plata, 4 amarillo oro, 5 verde esmeralda, 6 rojo rubí) — es el indicador principal de calidad; el borde de la carta puede acompañar con un filete sutil del mismo color. CONFIRMADO por Lau.
- **La figura central = el ícono del item**, dibujado como las figuras del naipe (la espada, el basto): tinta + colores planos.
- El "palo" de la carta = la categoría del item (chip/símbolo pequeño).
- Desgaste: bordes gastados, manchas de humedad, esquinas peladas — cada carta un poco distinta.

**Animación de entrada a la tienda (polish final, NO ahora):**
1. Fundido a la mesa (madera de fogón, quizás una luz de farol).
2. Sonidos: bolsas de monedas, cadenas, y la risa socarrona de un mercader de fondo (no se lo ve — o solo las manos, como el Resident Evil 4 rural).
3. Las cartas se SIRVEN sobre la mesa una a una (animación de reparto de truco, con el sonidito seco del naipe al caer).
4. El reroll podría ser "barajar de nuevo" y el lock "darla vuelta boca abajo"... a explorar cuando toque.

Nota de coherencia: esto conecta con la Baraja de truco (artefacto FORTUNA) y el tono argentino general. El mercader risueño puede volverse un personaje recurrente del lore sin diálogo.

Con este estilo ya NO hacen falta dos estilos distintos: la casa es el mismo cómic entintado pero **más detallado e íntimo** (es una ilustración casi estática con los personajes desbloqueados en sus lugares). Más luz cálida de chimenea, misma tinta. El diseño interior se trabaja como ilustración aparte cuando lleguemos a esa etapa.
