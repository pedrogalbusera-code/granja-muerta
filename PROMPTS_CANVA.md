# PROMPTS CANVA/CHATGPT — PRODUCCIÓN DE ARTE

## GENERADORES VALIDADOS
- **Gemini** (vía navegador, 15/07): VALIDADO — generó las hojas de armas con el estilo correcto. Chat: "WWII Weapon Asset Sheet Generation". Generadas ahí: HOJA ARMAS ANTIGUAS (M1 Garand, Kar98k, Mosin PU, StG44, PPSh-41, MG42) y HOJA ARMAS MODERNAS (M4A1, Barrett M82, Benelli M4, P320, P90, AK-12). LAU: descargarlas a `referencias/` como `armas_antiguas.png` y `armas_modernas.png`.
- **ChatGPT free**: límite diario de imágenes — se renueva a las 21:17 del 15/07. Método hojas de 6: validado.
- **Canva** (vía conector): sin cuota en plan free (50 de por vida, agotados). Con Pro: 500/mes.
- **ChatGPT** (vía navegador, 14/07): FUNCIONA MUY BIEN con las mismas fórmulas — mantiene consistencia de estilo dentro del mismo chat ("same style" alcanza). Chat usado: "Textura suelos retro". Generados ahí (SET DEL MAPA COMPLETO): suelo tileable del patio, hoja de cercas (poste/tramo/roto/esquinero), hoja de animales (vaca/oveja/gallina/chiva), hoja de vegetación y estructuras (árbol/arbusto/maíz/molino/silo/espantapájaros) y la casa del horizonte con ventanas iluminadas y humo. LAU: descargar las 5 imágenes del chat y guardarlas en `referencias/` o `assets/`.
- Para texturas de suelo, agregar siempre: "seamless tileable on all four edges, viewed directly from above, pattern fills the entire square image".
- Para hojas de assets: "asset sheet, pieces separated on a plain light cream background like a sprite sheet".

## FÓRMULA MAESTRA DE ÍCONOS (validada con la cerveza 4 — NO tocar)

> Video game weapon/item icon, [DESCRIPCIÓN DEL OBJETO, con desgaste/detalle], centered on a plain light cream background, no text. Style: retro game item icon with semi-realistic detail and a subtle pixelated touch — chunky readable silhouette designed to read at small size, thick black ink outlines, hard cel shading with flat tones, subtle comic-book hatching, slightly worn and gritty, muted earthy palette with warm golden highlights. Consistent with a rustic farm zombie survival game.

Referencia oficial: https://www.canva.com/d/GzRnJ9oowtLbOwZ

## FÓRMULA DE PERSONAJES (validada con el caminante)

> Video game character design, single full-body character standing in neutral idle pose, slightly angled, centered on a plain light cream background, no text, no logos. Character: [DESCRIPCIÓN]. Art style: hand-painted cartoon with bold black ink outlines of variable thickness, hard cel shading with flat tones, subtle comic-book hatching in shadows, slightly gritty and worn, muted earthy palette with warm golden highlights. Consistent with a rustic farm zombie survival game.

## COLA DE PRODUCCIÓN (en orden)

### Pendiente inmediato (quedó cargado, sin cuota):
1. Machete — "a single worn machete with a scratched steel blade and a wooden handle wrapped in old cloth, shown diagonally"
2. M1 Garand — "a single World War 2 M1 Garand semi-automatic rifle with a worn wooden stock and scratched metal barrel, shown diagonally"
3. Dinamita — "a bundle of three old dynamite sticks tied with rough twine, with a lit sparking fuse"

### Después (armas iniciales de personajes):
Pistola reglamentaria, gomera, sartén, botella rota, fusil de asalto, bongó, escopeta recortada, cuchilla de carnicero.

### Después (artefactos comunes no-argentinos):
Espantapájaros, semillas, regadera, cigarrillo, revista, casco, mira táctica, martillo, paraguas roto, dados, herradura, lupa.

### EN ESPERA DE FOTOS DE LAU (no producir):
Todos los items argentinos (mate final, fernet, choripán, termo, SUBE, etc.) y los que tengan referencia personal.

### Elecciones ya hechas:
- Mapa: opción 3 → https://www.canva.com/d/X3FwyUw-kez6vfX
- Zombie caminante híbrido 1 (objetivo del shader) → https://www.canva.com/d/mBqPtC0XyQUhbsG
- Ícono cerveza 4 (referencia de íconos) → https://www.canva.com/d/GzRnJ9oowtLbOwZ
- Pendientes de elección: granjero, policía y vaca (candidatos generados, Lau no eligió aún)

## HOJAS DE ARMAS — PROMPTS LISTOS PARA PEGAR (en Gemini o ChatGPT, uno por vez)

Estado: ✅ antiguas, ✅ modernas, ✅ medievales+vikingas, ✅ ciencia, ✅ vicios (enviadas 15/07, chat "WWII Weapon Asset Sheet"). Faltan estas 4 — pegar tal cual: cuchillos+criollas, herramientas, herramientas de granja, explosivos.

**2. Cuchillos + criollas:**
> Generate an image: asset sheet for a 2D video game, seven KNIVES and ARGENTINE GAUCHO weapons separated on a plain light cream background like a sprite sheet: 1) curved karambit knife, 2) butterfly balisong knife open, 3) military M9 bayonet knife, 4) ornate golden dagger, 5) traditional Argentine facon knife with silver handle, 6) boleadoras three stone balls tied with leather cords, 7) leather rebenque whip. Two rows, clearly separated, worn, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style with semi-realistic detail, muted earthy palette with warm golden highlights, no text, no labels.

**3. Herramientas:**
> Generate an image: asset sheet for a 2D video game, four WORN TOOLS used as weapons separated on a plain light cream background like a sprite sheet: 1) heavy claw hammer, 2) big rusty pipe wrench, 3) chainsaw with worn casing, 4) long screwdriver. Clearly separated, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style with semi-realistic detail, muted earthy palette with warm golden highlights, no text, no labels.

**4. Herramientas de granja:**
> Generate an image: asset sheet for a 2D video game, seven FARM TOOLS used as weapons separated on a plain light cream background like a sprite sheet: 1) pitchfork, 2) scythe with long curved blade, 3) machete, 4) shovel, 5) small hand sickle, 6) garden rake, 7) old straw broom. Two rows, clearly separated, worn wood and rusty metal, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style with semi-realistic detail, muted earthy palette with warm golden highlights, no text, no labels.

**5. Explosivos:**
> Generate an image: asset sheet for a 2D video game, six EXPLOSIVES separated on a plain light cream background like a sprite sheet: 1) soviet F-1 pineapple hand grenade, 2) C-4 charge block with wires, 3) anti-personnel landmine, 4) RPG rocket launcher, 5) bundle of three dynamite sticks with lit fuse, 6) old dented propane gas tank. Two rows, clearly separated, worn, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style with semi-realistic detail, muted earthy palette with warm golden highlights, no text, no labels.

**6. Ciencia / láser:**
> Generate an image: asset sheet for a 2D video game, six RETRO SCI-FI gadget weapons separated on a plain light cream background like a sprite sheet: 1) vacuum cleaner modified into a strange energy weapon with glowing tube, 2) floating glowing healing orb device, 3) energy sword with bright glowing blade and metal hilt, 4) tesla coil cannon with copper coils, 5) small shrink-ray pistol with dish antenna, 6) portable microwave device with glowing door. Two rows, clearly separated, garage-made look with duct tape and worn metal, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style with semi-realistic detail, muted earthy palette with warm golden and green glow highlights, no text, no labels.

**7. Vicios:**
> Generate an image: asset sheet for a 2D video game, six GRITTY improvised items used as weapons separated on a plain light cream background like a sprite sheet: 1) medical syringe with greenish liquid, 2) old burnt metal spoon, 3) cheap plastic lighter with flame, 4) beer bottle molotov with burning rag, 5) glass water pipe, 6) dented metal hip flask. Two rows, clearly separated, worn and dirty, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style with semi-realistic detail, muted earthy palette with warm golden highlights, no text, no labels.

Al terminar: descargar cada hoja a `referencias/` con nombre claro (armas_cuchillos.png, armas_herramientas.png, armas_granja.png, armas_explosivos.png, armas_ciencia.png, armas_vicios.png).

## HOJAS DE ARTEFACTOS — 19 PROMPTS LISTOS PARA PEGAR (pegar uno por vez en Gemini, mismo chat)

NO producir acá los items argentinos (mate, termo, choripán, parrilla, asado, fernet, alfajor, dulce de leche, facturas, SUBE, sifón, quiniela, ñoquis, gauchito, baraja de truco, licor casero, cajita de rapé) — esperan las fotos de Lau. La cerveza ya tiene ícono (Canva). Descargar cada hoja a `referencias/` como `items_<categoria><letra>.png` (ej. `items_granja_a.png`).

**GRANJA A:**
> Same asset sheet format and exact same style: six ITEMS for the same 2D game: 1) scarecrow on a wooden pole, 2) friendly scruffy sheepdog sitting, 3) plump hen sitting on an egg, 4) small burlap bag of glowing seeds, 5) sack of premium manure with flies, 6) old watering can with a faint holy glow. Two rows, clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**GRANJA B:**
> Same asset sheet format and exact same style: four ITEMS: 1) rusty old tractor, 2) wooden windmill tower, 3) hay bale tied with rope, 4) roll of wire fence with wooden stakes. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**VICIOS A:**
> Same asset sheet format and exact same style: six ITEMS: 1) hand-rolled smoking joint, 2) adult magazine with worn cover turned away, 3) single lit cigarette, 4) greasy burger with dripping cheese and fries, 5) cheap box of wine with a stain, 6) crushed energy drink can with lightning logo. Two rows, clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**VICIOS B:**
> Same asset sheet format and exact same style: two ITEMS: 1) triple espresso coffee cup with steam, 2) overflowing ashtray full of cigarette butts. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**LEY A:**
> Same asset sheet format and exact same style: five ITEMS: 1) golden police badge, 2) steel handcuffs, 3) police whistle on a cord, 4) box of glazed donuts opened, 5) pad of paper fine tickets. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**LEY B:**
> Same asset sheet format and exact same style: five ITEMS: 1) worn kevlar vest, 2) thick police rulebook, 3) police car siren light flashing red-blue, 4) tactical flashlight, 5) old police radio handset. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**MILITAR A:**
> Same asset sheet format and exact same style: five ITEMS: 1) tactical rifle scope, 2) box of armor-piercing bullets, 3) military ration tin can, 4) small automated turret with legs, 5) coil of barbed wire. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**MILITAR B:**
> Same asset sheet format and exact same style: five ITEMS: 1) worn combat helmet, 2) smoke grenade, 3) burning red signal flare, 4) military medal with ribbon, 5) worn field manual book. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**ANTIGUO A:**
> Same asset sheet format and exact same style: five ITEMS: 1) old framed photo of a stern grandfather, 2) golden pocket watch with chain, 3) antique brass compass, 4) small keg of black gunpowder, 5) rusty old bayonet blade. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**ANTIGUO B:**
> Same asset sheet format and exact same style: five ITEMS: 1) worn leather war diary with pen, 2) antique gramophone with big horn, 3) small bronze cannon on wheels, 4) old family locket medallion, 5) rolled treasure map with X mark. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**CIENCIA A:**
> Same asset sheet format and exact same style: five ITEMS: 1) car battery with jumper cables, 2) big industrial horseshoe magnet, 3) glass vial of glowing experimental serum, 4) small computer microchip, 5) small hovering support drone. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden and green glow highlights, no text, no labels.

**CIENCIA B:**
> Same asset sheet format and exact same style: five ITEMS: 1) tesla coil device with copper rings, 2) unstable mutagen flask bubbling green, 3) small force field emitter device, 4) laboratory safety goggles, 5) brain floating in a glass jar. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden and green glow highlights, no text, no labels.

**PESADO A:**
> Same asset sheet format and exact same style: five ITEMS: 1) weightlifter leather belt with big buckle, 2) blacksmith anvil, 3) protein powder tub, 4) heavy lead boots, 5) thick metal chain coiled. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**PESADO B:**
> Same asset sheet format and exact same style: five ITEMS: 1) sharpening stone with sparks, 2) heavy demolition gloves, 3) steel armor plate, 4) wrecking ball on chain, 5) old ship anchor. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**PRECISO A:**
> Same asset sheet format and exact same style: five ITEMS: 1) small laser sight module with red beam, 2) magnifying glass, 3) stopwatch, 4) fingerless shooter gloves, 5) rifle bipod stand. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**PRECISO B:**
> Same asset sheet format and exact same style: four ITEMS: 1) weapon silencer tube, 2) archery practice target with arrows, 3) golden monocle, 4) elegant fountain pen. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**CHATARRA A:**
> Same asset sheet format and exact same style: five ITEMS: 1) small fridge magnet, 2) roll of grey duct tape, 3) broken umbrella with bent spokes, 4) rusty old kick scooter, 5) old CRT television with antenna and static screen. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**CHATARRA B:**
> Same asset sheet format and exact same style: five ITEMS: 1) dented tuna can half open, 2) old portable radio with antenna, 3) worn car tire, 4) rubber plunger, 5) rusty shopping cart. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**FORTUNA A:**
> Same asset sheet format and exact same style: five ITEMS: 1) four-leaf clover with sparkle, 2) rabbit foot charm on chain, 3) pair of loaded dice, 4) lucky horseshoe, 5) cracked broken mirror. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**FORTUNA B:**
> Same asset sheet format and exact same style: four ITEMS: 1) black cat sitting with glowing eyes, 2) fortune cookie cracked open with paper slip, 3) grandma's coupon booklet, 4) ancient golden coin with skull face. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

## HOJAS DE POSES DE PERSONAJES (una por personaje — guardar como `referencias/<nombre>_poses.png`)

ESTRUCTURA COMÚN de cada prompt (las 4 poses): 1 idle relajada, 2 caminata pierna izquierda, 3 caminata pierna derecha, 4 daño (ojos cerrados, retroceso). Estado: granjero ✓, hijo (prompt entregado). La VACA tiene poses propias.

**POLICÍA:** Same art style as before: character animation sheet for a 2D game, THE SAME character repeated 4 times in a row, identical clothing, colors and proportions in every pose, clearly separated on plain light cream background: 1) standing relaxed idle pose, 2) mid-walk pose with the LEFT leg fully forward, 3) mid-walk pose with the RIGHT leg fully forward, 4) flinching hurt pose with eyes shut, body recoiling. Character: a stocky police officer with navy blue uniform, peaked police cap, bulletproof vest, classic thick mustache, slight belly, confident stern expression, utility belt with handcuffs, empty hands. Grotesque-cartoon proportions matching the farmer character made earlier. Hand-painted with thick black ink outlines, hard cel shading, subtle comic hatching, muted earthy palette with warm golden highlights, subtle pixelated touch, no text, no labels.

**VACA ASESINA (poses propias):** Same art style as before: character animation sheet for a 2D game, THE SAME cow character repeated 4 times in a row, identical markings and proportions in every pose, clearly separated on plain light cream background: 1) standing idle on four legs with angry glare, 2) mid-trot pose with front-left and back-right legs forward, 3) charging pose with head lowered and horns forward, dust behind, 4) flinching hurt pose recoiling with eyes shut. Character: a white and black spotted cow with permanently angry eyebrows, small battle scars, a big brass cowbell on a worn collar, comically intense murderous stare. Grotesque-cartoon proportions matching the other characters. Hand-painted with thick black ink outlines, hard cel shading, subtle comic hatching, muted earthy palette with warm golden highlights, subtle pixelated touch, no text, no labels.

**MUJER DEL GRANJERO:** ...Character: a sturdy middle-aged farm woman, hair tied in a headscarf, flour-dusted apron over a simple dress, rolled-up sleeves, espadrille shoes, warm but no-nonsense motherly expression, strong forearms, empty hands... (resto de la plantilla igual)

**CIENTÍFICO LOCO:** ...Character: a scrawny mad scientist with wild grey hair sticking out, thick bottle-bottom goggles, stained white lab coat, yellow rubber gloves, manic grin, slightly hunched posture, empty hands...

**VAGABUNDO:** ...Character: a scruffy homeless man with a holey beanie hat, patched oversized coat, mismatched shoes, messy beard, missing tooth grin, relaxed carefree posture, empty hands...

**MILITAR:** ...Character: a rigid soldier with olive green uniform, combat helmet, tactical vest with pouches, combat boots, square jaw, serious disciplined expression, perfect upright posture, empty hands...

**HIPPIE:** ...Character: a lanky hippie with long hair and headband, round tinted glasses, poncho with patterns, baggy pants, sandals, scruffy beard, blissful relaxed smile, loose posture, empty hands...

**ABUELO:** ...Character: a hunched tough old man with a beret, thick wool cardigan vest over a shirt, comfortable slippers, big grey mustache, wrinkles, grumpy war-veteran expression, slightly bent posture, empty hands...

**CARNICERO:** ...Character: a huge burly butcher with a blood-stained white apron, chainmail glove on one hand, white rubber boots, thick neck, small head, cleaver-sharp intense stare, empty hands...

**BRUJA DEL PUEBLO:** ...Character: a wiry old village witch with wild grey hair, dark layered skirts, a shawl with red ribbons tied on it, many necklaces with charms and bones, knowing crooked smile, barefoot, empty hands...

**TURRO:** ...Character: a young street guy with a flat-brim cap tilted up, sporty track jacket half-zipped, track pants, flashy sneakers, thin mustache, cocky chin-up expression, swaggering posture, empty hands...

(En todos: usar la plantilla completa de 4 poses + cierre de estilo "Grotesque-cartoon proportions matching the farmer character made earlier. Hand-painted with thick black ink outlines, hard cel shading, subtle comic hatching, muted earthy palette with warm golden highlights, subtle pixelated touch, no text, no labels.")

## JEFES (uno por imagen — guardar como `referencias/boss_<nombre>.png`)

CIERRE COMÚN de cada prompt: "...single imposing full-body creature centered and filling most of the frame, on plain light cream background, grotesque but with dark comedy, hand-painted with thick black ink outlines, hard cel shading, subtle comic hatching, muted earthy palette with warm golden highlights, subtle pixelated touch, no text, no labels."

- **boss_chancho**: Same art style as before: video game BOSS design, a colossal zombie pig with rotten greenish-pink skin, huge tusks, small furious eyes, drool, patches of mud and wounds, massive muscular charging build + [CIERRE]
- **boss_capataz**: video game BOSS design, a tall broad zombie farm foreman with a straw hat, torn work shirt with suspenders, holding a giant rusty rake like a weapon, commanding cruel expression + [CIERRE]
- **boss_vaca_gigante**: video game BOSS design, a colossal zombie cow, twisted horns, glowing furious eyes, exposed ribs on one side, a giant rusted cowbell, ground cracking under its hooves + [CIERRE]
- **boss_espantapajaros**: video game BOSS design, a living scarecrow with a burlap sack head, stitched crooked grin, glowing eyes, straw bursting from its seams, wooden cross frame on its back, crows perched on its arms + [CIERRE]
- **boss_novia**: video game BOSS design, a ghostly bride floating slightly above the ground, tattered wedding dress and long veil flowing, pale translucent skin, hollow weeping eyes, mouth open in a silent scream, wilted bouquet + [CIERRE]
- **boss_cosechadora**: video game BOSS design, a possessed rusty combine harvester machine, headlights like angry glowing eyes, front cutting reel like bared teeth with vines and bones tangled in it, black smoke from its pipe + [CIERRE]
- **boss_patron**: video game BOSS design, a tall elegant zombie land baron in a worn early-1900s suit with waistcoat and gold watch chain, wide-brim hat, holding an antique shotgun, aristocratic sneer, moths flying around him + [CIERRE]

## ⭐ COLA PENDIENTE AHORA (16/07) — pegar en Gemini EN ESTE ORDEN, descargar a referencias/ con el nombre indicado

**1. `drops.png`:**
> Same asset sheet format and exact same style: six small GAME PICKUP items, chunky and readable at very small size: 1) shiny gold coin with wheat emblem, 2) small green glowing XP gem, 3) small red heart, 4) tiny burlap sack of scrap materials, 5) golden glowing seed, 6) ornate small relic medallion. Two rows, clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, muted earthy palette with warm golden highlights, no text, no labels.

**2. `armas_personaje.png`:**
> Same asset sheet format and exact same style: ten special WEAPONS: 1) wooden slingshot, 2) old frying pan, 3) broken glass bottle, 4) bongo drum, 5) sawed-off double barrel shotgun, 6) big butcher cleaver, 7) old kitchen knife with tape-wrapped handle, 8) worn police service pistol, 9) laboratory laser pistol with coils, 10) witch's broom with faint magic glow. Two rows of five, clearly separated on plain light cream background, worn, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**3. `reliquias_jefe.png`:**
> Same asset sheet format and exact same style: seven special TROPHY items: 1) big cured ham leg on the bone, 2) old foreman's whistle on a chain, 3) giant dented brass cowbell, 4) tattered scarecrow hat with straw, 5) ghostly white bridal veil floating, 6) big rusty engine spark plug, 7) luxurious gold pocket watch with engravings. Two rows, clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**4. `armas_granja.png`** — ya se generó hace días en Gemini (chat "Retro Game Weapon Asset Sheet"): solo DESCARGARLA. Si se perdió, el prompt está en la sección "HOJAS DE ARMAS" de este archivo (punto 4).

**5. `armas_vicios.png`** — prompt en la sección "HOJAS DE ARMAS" de este archivo (punto 7).

Después de esto: vestimenta (9 hojas, ABAJO) → items argentinos (fotos de Lau) → arte de la casa (diseño a pedir a Claude).

## HOJAS DE VESTIMENTA (9 hojas de 6 piezas — guardar como `referencias/vestimenta_<letra>.png`)

INICIO COMÚN de cada prompt: "Same asset sheet format and exact same style: six CLOTHING items displayed flat like game equipment icons, clearly separated in two rows on plain light cream background: ..." CIERRE COMÚN: "...worn and used, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels."

**vestimenta_a** (Granjero + Policía): 1) straw farmer hat, 2) blue denim overalls, 3) green rubber boots, 4) navy police peaked cap, 5) navy bulletproof police vest, 6) navy uniform trousers.
**vestimenta_b** (Científico + Hijo): 1) thick bottle-bottom goggles, 2) stained white lab coat, 3) yellow rubber gloves, 4) backwards red baseball cap, 5) torn old t-shirt, 6) worn-out sneakers.
**vestimenta_c** (Mujer + Vaca): 1) flowered headscarf, 2) flour-dusted kitchen apron, 3) espadrille shoes, 4) brass cowbell on leather collar, 5) patched cow blanket, 6) set of four horseshoes.
**vestimenta_d** (Vagabundo + Militar): 1) holey knitted beanie, 2) patched oversized coat, 3) two mismatched old shoes, 4) combat helmet, 5) tactical vest with pouches, 6) leather combat boots.
**vestimenta_e** (Hippie + Abuelo): 1) colorful woven headband, 2) patterned poncho, 3) leather sandals, 4) old beret, 5) thick wool cardigan vest, 6) comfortable checkered slippers.
**vestimenta_f** (Carnicero + Bruja): 1) blood-stained white apron, 2) chainmail butcher glove, 3) white rubber boots, 4) dark headwrap with red ribbons, 5) shawl with bone charms and amulets, 6) dark layered skirts.
**vestimenta_g** (Turro + Basurero): 1) flat-brim cap, 2) sporty track jacket, 3) track pants with stripes, 4) municipal worker cap, 5) orange work jumpsuit, 6) thick work gloves.
**vestimenta_h** (Gaucho + Futbolista): 1) black gaucho beret, 2) traditional gaucho poncho with stripes, 3) bombacha de campo loose field trousers, 4) sky blue and white striped football jersey, 5) black football shorts, 6) football boots with studs.
**vestimenta_i** (Colectivero + genéricas): 1) bus driver cap with badge, 2) light blue short-sleeve shirt, 3) grey work trousers, 4) plain wool cap, 5) plain white t-shirt, 6) plain canvas sneakers.

## HOJAS DE ITEMS ARGENTINOS (3 hojas — guardar como `referencias/items_argentinos_<n>.png`). La CERVEZA no va acá: descargarla de Canva (https://www.canva.com/d/GzRnJ9oowtLbOwZ) como `cerveza.png`.

**items_argentinos_1:**
> Same asset sheet format and exact same style: six ITEMS from Argentina: 1) traditional Argentine mate gourd with silver bombilla straw, 2) stainless steel thermos bottle, 3) choripan sausage sandwich with chimichurri, 4) small charcoal grill with sizzling meat, 5) Fernet bottle with dark label next to a glass of fernet with cola, 6) alfajor cookie covered in chocolate, one cut open showing dulce de leche. Two rows, clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**items_argentinos_2:**
> Same asset sheet format and exact same style: six ITEMS from Argentina: 1) open jar of dulce de leche caramel spread with a spoon, 2) paper bag overflowing with croissant pastries, 3) worn public transport plastic card, 4) vintage glass soda siphon bottle with metal head, 5) lottery ticket stub with numbers, 6) plate of gnocchi pasta with a coin hidden under it. Two rows, clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

**items_argentinos_3:**
> Same asset sheet format and exact same style: five ITEMS from Argentina: 1) small roadside altar figurine of a gaucho saint with red ribbons and candles, 2) deck of Spanish playing cards fanned out showing swords and cups suits, 3) small antique snuff box with ornate lid, 4) grilled whole asado beef ribs on a wooden board, 5) empty green wine bottle with homemade paper label. Clearly separated on plain light cream background, thick black ink outlines, hard cel shading, subtle pixelated touch, retro game item icon style, muted earthy palette with warm golden highlights, no text, no labels.

## MARCOS DE CARTA POR CALIDAD (10 plantillas — guardar como `referencias/carta_<calidad>.png`)

PROMPT BASE (reemplazar [ESTILO DE CALIDAD]):
> Same art style as before: empty vertical playing card TEMPLATE for a game shop, portrait orientation, worn cream paper in Spanish naipe style, thin black inner frame with corner marks, aged with subtle stains and worn edges, an EMPTY banner strip reserved at the top for a name, a large EMPTY center area for an item picture, and a small EMPTY band at the bottom, [ESTILO DE CALIDAD], absolutely no text, no letters, no numbers, no pictures inside — just the empty ornamental card frame, centered on plain dark grey background.

Rarezas (artefactos):
- **carta_comun**: plain undecorated simple paper frame, humble look
- **carta_raro**: deep blue painted border trim with small ornamental corners
- **carta_epico**: violet ornate border with decorative engraved corner flourishes
- **carta_legendario**: luxurious golden glowing border, richly engraved corners, subtle shine

Rangos (armas):
- **carta_tierra**: rough brown earthy border, rustic rope-like trim
- **carta_cobre**: copper metallic border with rivets, slightly oxidized
- **carta_plata**: polished silver metallic border with clean engraving
- **carta_oro**: classic gold border with warm engraving
- **carta_esmeralda**: green gem-encrusted border with small emerald stones in the corners
- **carta_rubi**: red gem border with ruby stones and the most luxurious engraving of all

## PLANTILLA CARTA DE TIENDA (naipe español — producir cuando toque la UI de tienda)

> Empty Spanish playing card template (naipe español) for a video game shop UI: worn cream paper card with rounded cut corners, thin black inner frame with dashed corners, aged with stains and worn edges, empty center, small number area in top-left and bottom-right corners, flat colors, bold ink style like a traditional Argentine truco card, no text, plain background.

La figura central se compone en el juego (ícono del item encima de la plantilla). Generar 6 variantes de marco (una por rango, con el color del rango en número/borde). Referencia: foto de naipes de truco de Lau (carpeta `referencias/`).

## PROCESO POR TANDA
Generar 3-4 items por sesión → Lau elige 1 variante por item → guardar a cuenta (create-design-from-candidate) → exportar PNG → `assets/iconos/tipo_nombre.png` → Code los enchufa (el pipeline de la Fase 6 hace el resto).
