# 🎨 PENDIENTES DE GEMINI — lo que falta generar (actualizado 21/07)

Guardar todo en `referencias/`. Cuando algo se genera, tacharlo acá.

---

## 1. `mapa_granja.png` — EL MÁS IMPORTANTE (lo necesita el menú)
Es a donde lleva la ventana del living. Los 8 sectores tienen que quedar **SEPARADOS entre sí** para poder ser hotspots clicables.

> Same art style as before: illustrated top-down/isometric view of a rural Argentine farm property at dusk, seen as a map. A central dirt yard surrounded by a wooden fence, and around it several separate small farm structures placed clearly APART from each other with generous empty space between them: a farmhouse with lit windows, a wooden workshop shed, a small kitchen building with a chimney, a vegetable garden with rows of crops, a tool shed with clothes hanging, a small roadside shrine with red ribbons and candles, a wooden barn, and a cellar entrance with wooden doors on the ground. Dirt paths connecting them. Warm dusk lighting, cozy and rural. No people, no text, no labels. Hand-painted with thick black ink outlines, hard cel shading, subtle comic hatching, muted earthy palette with warm golden light, subtle pixelated touch.

**Al recibirla, verificar**: ¿los 8 lugares se distinguen y están separados? Si están amontonados, regenerar pidiendo "much more space between the buildings".

---

## 2. `cerveza.png` — AHORA SÍ SE GENERA (decisión 27/07)
Antes se bajaba del Canva (https://www.canva.com/d/GzRnJ9oowtLbOwZ), pero para que todo tenga el mismo trazo la regeneramos con la **fórmula maestra de íconos** — que justamente se validó con esa misma cerveza. Adjuntar la hoja `items_argentinos_1.png` como referencia de estilo.

> Video game weapon/item icon, a one-liter brown glass bottle of Argentine beer, cold with condensation droplets running down it, worn label peeling at one corner, metal crown cap slightly dented, standing upright, centered on a plain light cream background, no text, no readable letters on the label. Style: retro game item icon with semi-realistic detail and a subtle pixelated touch — chunky readable silhouette designed to read at small size, thick black ink outlines, hard cel shading with flat tones, subtle comic-book hatching, slightly worn and gritty, muted earthy palette with warm golden highlights. Consistent with a rustic farm zombie survival game.

**Al recibirla, verificar**: que la etiqueta NO tenga letras inventadas (Gemini tiende a escribir cualquier cosa). Si aparecen, regenerar agregando *"blank label, absolutely no letters or symbols"*.

---

## 3. `armas_personaje_2.png` — 2 armas que faltan
> Same asset sheet format and exact same style: two special WEAPONS: 1) a pair of curved cow horns as a weapon, bone colored with worn tips, 2) a modern military assault rifle with a scope. Clearly separated on plain light cream background, worn, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

---

## 4. `perro.png` — para la Fase B del living
Se superpone sobre la ilustración del living, echado cerca del fuego.
> Same art style as before: a scruffy farm sheepdog lying down asleep, seen from the side, curled up comfortably, brown and white fur, worn collar. Single animal alone, centered on plain light cream background, no floor, no shadow, no background elements. Hand-painted with thick black ink outlines, hard cel shading, subtle comic hatching, muted earthy palette with warm golden highlights, subtle pixelated touch, no text.

---

## 5. `retratos_personajes.png` — para la Fase B del living (los cuadros de la pared)

⚠️ **SIN MARCO.** Los marcos de madera **ya están dibujados y vacíos** en la ilustración del living (hay ~13, de distintos tamaños). Estos retratos van ADENTRO de esos marcos. Si Gemini les dibuja un marco propio, queda marco adentro de marco y no sirve.

**Formato**: 13 bustos cuadrados, todos del MISMO tamaño y encuadre (cabeza y hombros centrados), bien separados en la hoja. Cuadrados para que Code pueda recortarlos y ajustarlos a marcos verticales u horizontales sin deformarlos.

> Same art style as before: asset sheet of thirteen SQUARE character PORTRAITS arranged in a grid, clearly separated with wide empty space between them, on a plain light cream background. Head and shoulders only, each face centered and filling its square, ALL portraits at exactly the same size and same framing, facing the viewer like old family portrait paintings. IMPORTANT: no picture frames, no borders, no ovals, no vignettes around them — just the painted busts floating on the cream background. The thirteen characters: 1) middle-aged farmer with straw hat and a wheat stalk in his mouth, 2) teenage boy with backwards cap, 3) stocky policeman with mustache and peaked cap, 4) angry spotted cow, 5) farm woman with headscarf, 6) mad scientist with wild grey hair and goggles, 7) scruffy homeless man with beanie, 8) soldier with combat helmet, 9) long-haired hippie with headband, 10) grumpy old man with beret and grey mustache, 11) burly butcher with bloodstained apron, 12) old village witch with wild hair and red ribbons, 13) young street guy with flat cap and thin mustache. Hand-painted with thick black ink outlines, hard cel shading, muted earthy palette with warm golden highlights, subtle pixelated touch, no text, no labels.

**Al recibirla, verificar**: ¿los 13 son del mismo tamaño y ninguno trae marco propio? Si vienen de tamaños distintos, regenerar pidiendo *"all thirteen exactly the same size, uniform grid"*.

### ✅ ESTADO: hoja GENERADA y aprobada (27/07)
Salieron 14 retratos (el hippie quedó duplicado, fila 2 posiciones 5 y 6 — Code descarta uno). El único que salió mal es el **turro**: el prompt decía *"flat cap"*, que en inglés es una gorra de tweed inglesa, y quedó un señor de 1920. **No se regenera la hoja** (se perderían los 12 buenos): se genera el turro suelto y se pisa.

### `retrato_turro.png` — reemplazo suelto ⬜
Adjuntar la hoja `retratos_personajes.png` como referencia.
> Using the attached portrait sheet as reference for style, framing, size and lighting: generate ONE single square character portrait in exactly the same style and framing as those — head and shoulders, centered, facing the viewer. The character: a young Argentine street guy in his early twenties, wearing a flat-brimmed baseball cap tilted slightly back, short fade haircut with a small curl on the forehead, thin patchy teenage mustache, a thin gold chain around his neck, and a zipped-up nylon tracksuit jacket with stripes on the shoulders. Cocky half-smile, one eyebrow raised, streetwise attitude. No picture frame, no border, no vignette — just the painted bust on a plain light cream background. Hand-painted with thick black ink outlines, hard cel shading, muted earthy palette with warm golden highlights, subtle pixelated touch, no text.

---

## 6. RUINAS DE LOS SECTORES — 8 imágenes sueltas ✅ APROBADO EL FORMATO

**Cómo funciona**: cada sector no reconstruido se tapa en el mapa con su versión en ruinas. Por eso son imágenes **sueltas, una por archivo** (no hojas), cada una con un solo objeto centrado sobre fondo crema liso. Code recorta el fondo con el mismo script de siempre (`tools/prepare_assets.py`) y la superpone en la posición del sector.

**REGLA PARA TODAS**: adjuntar SIEMPRE `mapa_granja.png` como referencia, para que copie el ángulo, el tamaño relativo y la luz del atardecer. Un solo objeto por imagen. Nada de piso, sombra ni texto.

| Archivo a guardar | Sector | Estado |
|---|---|---|
| `ruina_granero.png` | Biblioteca | ✅ **HECHO** (el granero derrumbado) |
| `ruina_cerco.png` | Defensas | ⬜ |
| `ruina_taller.png` | Taller | ⬜ |
| `ruina_cocina.png` | Cocina | ⬜ |
| `ruina_huerta.png` | Huerta | ⬜ |
| `ruina_ropero.png` | Ropero | ⬜ |
| `ruina_altarcito.png` | Altarcito | ⬜ |
| `ruina_sotano.png` | Sótano | ⬜ |

**Base del prompt** (la que funcionó con el granero): *Using the attached farm map illustration as reference for style, perspective, scale and lighting: generate ONE single object — [OBJETO] — in RUINS: [DAÑO]. Same top-down/isometric angle, same size and proportions as in the reference, same dusk lighting and color palette. The object alone, centered on a plain light cream background, nothing else around it, no ground, no text.*

### `ruina_cerco.png` — Defensas
> Using the attached farm map illustration as reference for style, perspective, scale and lighting: generate ONE single object — a section of the wooden fence that surrounds the central yard — in RUINS: posts leaning and snapped, several planks missing or fallen to the ground, rusted wire hanging loose, tall weeds growing through the gaps, abandoned for years. Same top-down/isometric angle, same size and proportions as in the reference, same dusk lighting and color palette. The fence alone, centered on a plain light cream background, nothing else around it, no ground, no text.

### `ruina_taller.png` — Taller
> Using the attached farm map illustration as reference for style, perspective, scale and lighting: generate ONE single object — the open wooden tool shed — in RUINS: half-collapsed roof, broken support beams, rusted tools scattered and fallen, empty hooks, weeds growing at its base, abandoned for years. Same top-down/isometric angle, same size and proportions as in the reference, same dusk lighting and color palette. The shed alone, centered on a plain light cream background, nothing else around it, no ground, no text.

### `ruina_cocina.png` — Cocina
> Using the attached farm map illustration as reference for style, perspective, scale and lighting: generate ONE single object — the small kitchen building with the chimney — in RUINS: crumbling brick chimney with its top broken off, NO smoke and NO fire, cracked walls, caved-in roof, boarded dark window, soot stains, weeds growing at its base, abandoned for years. Same top-down/isometric angle, same size and proportions as in the reference, same dusk lighting and color palette. The building alone, centered on a plain light cream background, nothing else around it, no ground, no text.

### `ruina_huerta.png` — Huerta
> Using the attached farm map illustration as reference for style, perspective, scale and lighting: generate ONE single object — the vegetable garden plot — in RUINS: dry cracked soil, dead withered crops, broken wooden stakes leaning over, torn netting, thistles and weeds taking over the rows, abandoned for years. Same top-down/isometric angle, same size and proportions as in the reference, same dusk lighting and color palette. The garden plot alone, centered on a plain light cream background, nothing else around it, no extra ground, no text.

### `ruina_ropero.png` — Ropero
> Using the attached farm map illustration as reference for style, perspective, scale and lighting: generate ONE single object — the small shed with the clothes line — in RUINS: leaning walls with missing boards, sagging broken roof, the clothes line snapped with a couple of torn faded rags still hanging, weeds at its base, abandoned for years. Same top-down/isometric angle, same size and proportions as in the reference, same dusk lighting and color palette. The shed alone, centered on a plain light cream background, nothing else around it, no ground, no text.

### `ruina_altarcito.png` — Altarcito
> Using the attached farm map illustration as reference for style, perspective, scale and lighting: generate ONE single object — the small roadside shrine — in RUINS: cracked and tilted stone niche, broken wooden cross, candles burnt out and toppled, faded torn red ribbons, dust and cobwebs, weeds growing around it, abandoned for years. NO lit candles, no glow. Same top-down/isometric angle, same size and proportions as in the reference, same dusk lighting and color palette. The shrine alone, centered on a plain light cream background, nothing else around it, no ground, no text.

### `ruina_sotano.png` — Sótano
> Using the attached farm map illustration as reference for style, perspective, scale and lighting: generate ONE single object — the pair of wooden cellar doors set into the ground — in RUINS: rotten splintered planks, one door caved in showing a dark hole underneath, rusted broken hinges and a snapped padlock, weeds growing through the cracks, abandoned for years. Same top-down/isometric angle, same size and proportions as in the reference, same dusk lighting and color palette. The cellar doors alone, centered on a plain light cream background, nothing else around it, no extra ground, no text.

---

## ✅ YA GENERADO (no hacer de nuevo)
Mapa/arena completa · 12 enemigos · 7 jefes · 13 personajes con poses (incluido el Turro nuevo) · 65 armas · ~95 artefactos · 17 items argentinos · 57 piezas de vestimenta (+ genéricas) · 7 reliquias de jefe · drops · 10 marcos de carta · el living.
