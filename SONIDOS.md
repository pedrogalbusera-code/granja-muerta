# SONIDOS — GRANJA MUERTA

## EL PRINCIPIO CLAVE: FAMILIAS + VARIACIÓN, NO 1 SONIDO POR ARMA

65 armas NO necesitan 65 sonidos. Necesitan ~14 FAMILIAS con 2-3 variantes cada una, y que el motor las varíe en pitch/volumen al reproducirlas. Así:
- Un arma que dispara 5 veces por segundo con el MISMO sample suena a ametralladora de juguete; con pitch aleatorio ±8% suena viva.
- Dos armas de la misma familia (Kar98k y Mosin) comparten sample pero con pitch base distinto (una más grave, otra más aguda) → se perciben distintas sin producir dos sonidos.
- Regla de oro del género: el sonido más repetido del juego (el arma principal) tiene que ser CORTO y no molestar tras 10.000 repeticiones. Mejor un "chac" seco que un estruendo épico.

## LISTA DE FAMILIAS — ARMAS (14 familias, 2-3 variantes c/u ≈ 35 archivos)

| # | Familia | Qué arma la usa | Carácter buscado |
|---|---|---|---|
| 1 | Melee ligero | cuchillos, facón, karambit, destornillador, hoz | "swish" corto de hoja + impacto húmedo |
| 2 | Melee pesado | hachas, maza, alabarda, martillo, llave, ancla | "whoosh" grave + golpe seco con peso |
| 3 | Melee de granja | horquilla, guadaña, pala, rastrillo, escoba | madera/metal viejo, más rústico y torpe |
| 4 | Melee cortante grande | espada, machete, cuchilla, espada láser (con capa) | corte largo y limpio |
| 5 | Pistola | P320, pistola reglamentaria | "pop" seco de 9mm |
| 6 | Rifle de cerrojo | Kar98k, Mosin | disparo potente + cerrojo metálico después |
| 7 | Rifle semiauto/asalto | Garand, StG44, M4A1, AK-12, Tavor | disparo medio, seco (el Garand suma su "ping" al 8º tiro) |
| 8 | Subfusil | PPSh, P90, Scorpion | disparo chico y rápido, muy corto |
| 9 | Ametralladora | MG42 | disparo grueso, cadencia brutal |
| 10 | Escopeta | Benelli, recortada del abuelo | "BOOM" + bombeo |
| 11 | Francotirador | Barrett, AWM | disparo enorme con cola/eco |
| 12 | Explosivo | granada, C4, RPG, dinamita, mina, garrafa, molotov | detonación grave con debris |
| 13 | Energía/ciencia | láser, tesla, aspiradora, microondas, rayo reductor | zumbido eléctrico/sintético |
| 14 | Improvisado/vicios | botella, jeringa, mechero, bong, cuchara | vidrio, fuego, sonidos sucios |

## ⭐ EL SONIDO DE MATAR ZOMBIES (la decisión de audio más importante del juego)

Referencia buscada: **un tomate reventando**. Satisfactorio, NO realista, sin gore de terror — cómico y adictivo. Cortísimo, gordito, sin cola.

**Anatomía del "pop" perfecto** (esto se le pide a la IA o se busca así en bancos):
- Duración: **80-150 ms**. Nada más. Si tiene cola, se acumula y ensucia.
- Forma: golpe húmedo con un toque de "aire" al final (como pisar una uva o reventar un globo de agua chico).
- Frecuencia: cuerpo en 200-500 Hz, chasquido en 2-4 kHz. **Sin graves profundos** (los graves son de los jefes y las explosiones — si el zombie común los ocupa, todo se empasta).
- Mono, sin reverb, sin eco.
- 6-7 variantes distintas (no solo pitch: variar el "material" — uno más aguado, otro más seco, otro con un crujidito).

**LAS 6 TÉCNICAS PARA QUE 100 MUERTES NO SEAN CAOS** (todas van al motor de audio):
1. **Cooldown global del pop**: máximo un pop cada ~60 ms. Si mueren 8 zombies en el mismo frame, suena UNO (el resto se descarta en silencio). El oído no distingue 8 pops simultáneos igual — solo escucha ruido.
2. **Agregación por multi-kill**: si mueren 5+ a la vez, en vez de 5 pops chicos → UN pop "gordo" (variante especial, un pelín más grave y fuerte). Matar en masa suena distinto y MEJOR que matar de a uno: eso premia las builds de área.
3. **Escalera de pitch por racha**: kills encadenados en menos de 1 seg suben el pitch ligeramente (+2% acumulativo, tope +20%, se resetea al segundo sin matar). Es EL truco adictivo — la racha se vuelve una melodía ascendente. Igual que el combo de Vampire Survivors.
4. **Límite de voces simultáneas**: máx. 4 pops sonando a la vez; el 5º roba el canal del más viejo. Nunca saturación.
5. **Prioridad por distancia**: los que mueren lejos del jugador suenan más bajo y, si hay que descartar, se descartan primero.
6. **Volumen bajo de base**: el pop individual va a ~-12 dB. Es un sonido que acompaña, no que protagoniza. Su fuerza está en la repetición rítmica, no en el volumen.

## ⭐ 6 ARMAS DISPARANDO A LA VEZ SIN TAPAR NADA

1. **Los disparos son CORTOS y SECOS** (60-120 ms). Nada de cola épica ni reverb: el arma que suena 5 veces por segundo tiene que ser un "chac", no un trueno.
2. **Slotting de frecuencias** (la clave anti-barro): cada familia vive en su banda propia — melee en medios-agudos (1-4 kHz), pistolas/subfusiles en medios (500-2k), rifles en medios-graves con un pico agudo, escopeta/explosivos en graves (80-250 Hz, y SOLO ellos), láser/ciencia en agudos sintéticos (3-8 kHz). Así seis armas suenan a la vez y cada una se escucha en su lugar.
3. **Cooldown por familia**: cada familia no puede sonar más de X veces por segundo (ej.: melee 8/s, subfusil 10/s, escopeta 3/s). Los disparos descartados siguen haciendo daño — solo no suenan.
4. **Un arma "líder"**: el arma de mayor daño de la build suena a volumen pleno; las otras 5 a -6 dB y con un filtro suave. El oído sigue una, siente las demás.
5. **Ducking con la música**: cuando hay ráfaga intensa, la música baja 2-3 dB automáticamente y vuelve. Nunca compiten.
6. **Presupuesto de mezcla** (jerarquía de volumen, de más fuerte a más bajo): avisos de jefe y grito de Llorona > daño recibido por el jugador > level-up y pickups importantes > disparos del arma líder > pops de zombie > resto de armas > ambiente. **Todo lo que le avisa algo al jugador manda sobre lo decorativo.**

## LISTA — ENEMIGOS (decisión de Lau, 19/07: POCOS SONIDOS COMPARTIDOS, no uno por bicho)

**REGLA MADRE: un sonido existe solo si le dice algo ÚTIL al jugador.** Todo lo decorativo se elimina — con 100 enemigos en pantalla, el sonido "de ambiente" no suma color, tapa lo importante. Los 12 tipos de enemigo NO tienen sonido propio: comparten pools y se diferencian por PITCH (gratis, cero densidad extra).

**A. Pool de MUERTE compartido — 6-7 variantes** (el "pop de tomate", ver sección ⭐). Lo usan TODOS los enemigos comunes. La diferenciación es por pitch según el tamaño del bicho: gallina = pop agudo, caminante = pop medio, gordo = pop grave. Mismo archivo, distinto tono.

**B. Pool de SPAWN compartido — 6-7 variantes** de tierra agrietándose/removiéndose. Con dos filtros duros:
- **Solo suena si el spawn ocurre CERCA del jugador** (dentro de un radio configurable). Un zombie emergiendo a 800px no te importa; uno a 150px es información de peligro real.
- Cooldown global (~150 ms) y máximo 2-3 voces simultáneas. Si spawnean 10 juntos, se oye un "crujido de tierra" y no diez.

**C. Impacto/golpe — 2-3 variantes**, muy cortas y con cooldown agresivo. Suenan solo en golpes al enemigo más cercano al jugador; los lejanos, silencio.

**D. Élites — NO tienen sonido propio**: usan el pop de muerte en variante "gorda" (más grave + un pelín más fuerte). Se percibe distinto sin agregar archivos.

**E. LOS ÚNICOS CON SONIDO PROPIO** (porque son avisos, no decoración, y suenan poco):
| Sonido | Por qué se justifica |
|---|---|
| Grito de la Llorona | Es LA señal de "matala primero" — sin él, la mecánica no se comunica |
| Explosión del Hinchado | Avisa la zona tóxica que queda: información de supervivencia |
| Aparición de jefe | Momento dramático, ocurre 3 veces por run |
| Muerte de jefe | La recompensa sonora más grande del juego |
| Jefe recibe daño | Feedback de que le estás pegando a la mole (con cooldown fuerte) |

Total enemigos: **~20 archivos**, casi todos compartidos. Nada de cacareos, ladridos ni escupitajos individuales — el perro, la gallina y el escupidor usan los pools comunes con su pitch.

## LISTA — JUGADOR, UI Y AMBIENTE (≈ 22 archivos)

Jugador: recibir daño (2), morir (1), curarse (1), subir de nivel (1), tick de Enfermedad (1, sutil y desagradable).
Recolectar: moneda (2), gema XP (2), corazón (1), pickup de item/reliquia (1, más "importante").
Tienda: abrir tienda (1), comprar (1), reroll/barajar (1), lock (1), fusionar/mejorar (1), no alcanza el oro (1).
Ronda: empieza ronda (1), termina ronda (1), aparece jefe (1, telegráfico), victoria (1), derrota (1).
Casa: reconstruir sector (1), mejorar (1), desbloquear personaje (1, celebratorio).
Ambiente (loops suaves): viento de campo, grillos de noche, crepitar de chimenea en la casa.

**TOTAL ≈ 75 archivos** para cubrir el juego entero.

## DE DÓNDE SALEN (opciones, se pueden mezclar)

1. **Bancos CC0 gratis** (uso comercial libre, sin atribución obligatoria):
   - **freesound.org** filtrando licencia CC0 — el más completo, tiene de todo.
   - **Kenney.nl** (packs "Impact Sounds", "Digital Audio", "UI Audio") — CC0, hechos para juegos, muy limpios.
   - **Sonniss GDC Bundle** — packs gigantes profesionales gratis y libres para uso comercial.
   - **OpenGameArt.org** filtrando CC0.
2. **IA de sonido** (para lo específico: "cacareo de gallina zombie", "mugido monstruoso"): ElevenLabs Sound Effects u similares — Lau genera con prompt de texto. VERIFICAR la licencia comercial del plan antes de usarlo en un juego que se venda.
3. **Grabados por Lau** (opción divertida y muy Granja Muerta): el sifón, el mate, una puerta de campo, tu propia voz para gruñidos. Con el celular alcanza para SFX cortos que después se procesan.

## AUTOMATIZACIÓN — QUÉ HACE CODE

- **Descarga en lote**: puede bajar packs CC0 (Kenney, freesound con API) y ordenarlos en `assets/audio/<familia>/`. Le damos la lista, él busca y trae candidatos.
- **Normalización**: script que empareja volumen (loudness), recorta silencios y convierte todo a .ogg — para que ningún sonido reviente más fuerte que otro.
- **Sistema de audio en el juego**: pool de reproductores (nada de crear nodos por disparo), pitch aleatorio por familia, límite de instancias simultáneas por sonido (que 100 zombies muriendo no saturen), prioridad (el jefe se escucha sobre la horda), buses SFX/Música/Ambiente con volumen en opciones, y mapeo arma→familia EN DATOS (un campo `sfx` por arma, como el campo `icon`).
- **Reemplazo sin código**: si después cambiás un sonido, pisás el archivo y listo.

## PLAN DE TRABAJO SUGERIDO

**Etapa 1 (la que más se nota)**: los 10 sonidos que suenan todo el tiempo — disparo del arma inicial, melee ligero, muerte de zombie, recibir daño, moneda, XP, subir de nivel, comprar, empezar ronda, morir. Con eso el juego ya "suena".
**Etapa 2**: el resto de familias de armas + enemigos especiales + tienda completa.
**Etapa 3**: jefes con sonido propio, ambiente, y música (aparte — ver recordatorio de música).

## ACTUALIZACIÓN — fix de CALIDAD y DISTANCIA (fase 19.G-fix)

El primer pase funcionaba pero sonaba mal y la atenuación estaba mal calibrada. Cambios:

**1. Distancia (bug de jugabilidad).** Las **armas del jugador ya no se atenúan** por distancia — suenan SIEMPRE a volumen pleno (son tus armas, no dependen de dónde esté el enemigo). Los **pops de muerte e impactos** ahora se oyen en **todo el radio visible de la cámara**: con viewport 1280×720 y zoom 1, el jugador ve ~640px a los lados (esquina ~734px), así que `full_px` pasó de **280 → 720** (todo lo visible = 0 dB) y la caída fuera de pantalla es SUAVE hasta un piso de **−9 dB** (antes −20) en `silent_px` = 1600. El gate de impactos, que estaba en `full_px*0.6 = 168px` (sólo si el zombie estaba pegado), ahora es `silent_px` → todo impacto en pantalla suena.

**2. Síntesis por capas.** Se reescribió `make_sfx.py`: cada sonido se arma con **ataque (transiente/crack) + cuerpo (banda propia) + aire/cola**, envolventes de ataque suave (medio coseno, no escalón), saturación suave y variación de "material" entre variantes. Se acabó el tono hueco ("picar en Minecraft").

**3. Las 14 familias de armas están pobladas** (antes sólo 3 → 11 armas iniciales quedaban MUDAS). Carácter distinto por familia: pistola seca, escopeta con más grave + boom, subfusil chico y rápido, rifle de cerrojo con su tick metálico, francotirador con cola/eco, explosivo con debris, energía sintética, etc. — cada una en su banda de frecuencia (slotting anti-barro).

**4. Moneda y XP**: ataque suavizado (menos áspero) + brillo de campanita agradable, con un lowpass que recorta el filo.

**5. Bug del level-up**: el menú de subida de nivel hace `get_tree().paused = true`; el autoload `Audio` corría en `PROCESS_MODE_INHERIT` y se **congelaba al pausar**, cortando el sonido a media reproducción. Fix: `Audio` ahora corre en `PROCESS_MODE_ALWAYS` (sigue sonando con el árbol pausado).

Evidencia: hoja de contacto (`tools/audio_sheet.py`) + render offline de una ronda (`tools/audio_demo.py`) para escuchar el conjunto sin abrir el juego. Test: `GM_AUDIOTEST` (28 asserts).

## ACTUALIZACIÓN — momentos que pasaban en SILENCIO (fase 19.G-fix2)

Cuatro momentos importantes no sonaban (o sonaban flojos). Todos son eventos `positional:false` en categoría `meta` (base −1 dB), respetando el presupuesto de mezcla (van sobre las armas y los pops, debajo de avisos de jefe y daño al jugador). Se ajustan en `data/audio.json` (`gain_db`, `cooldown_ms`) y se re-sintetizan en `tools/make_sfx.py`.

| Momento | Evento | Sonido | Volumen | Dónde suena |
|---|---|---|---|---|
| **Fin de ronda** | `wave_complete` | logro SUTIL: dos notas que suben (campanita suave) + chispa muy leve, ~260 ms. NADA estridente (suena ~20×/run) | `gain_db −4` (por debajo del resto de la meta) | `Audio._on_wave_ended` (skip ronda final). Cartel "RONDA COMPLETADA" 2 s en `hud._on_wave_ended_banner` + respiro de 2 s antes de la tienda en `main._begin_intermission` |
| **Subir de nivel** | `level_up` | POWER-UP: whoosh ascendente + estallido de acorde mayor brillante, ~500 ms (antes era un arpegio lento) | `gain_db 0` | `Audio._on_level_up` |
| **Compra** | `shop_buy` | CAJA REGISTRADORA: chunk mecánico del cajón + campanita metálica (ding!), ~170 ms | `gain_db 0` | `shop._on_buy → Audio.play_event("shop_buy")` |
| **Escalón de categoría** | `tier_up` | MEJORA/REFUERZO: swell de "quinta de poder" que crece + acorde brillante que resuelve arriba, ~520 ms. Distinto a la compra y un pelín más fuerte (es un hito) | `gain_db +2`, `cooldown_ms 250` | `player.gd` emite `tier_activated` (1ª vez de cada escalón) → `Audio._on_tier_activated` |

El respiro de 2 s entre ronda y tienda sólo corre en juego normal; en tests/capturas (`_headless_flow`) la tienda abre al toque para no alterar timings. Test: `GM_AUDIOTEST` (28 asserts, 11 eventos), smoke `GM_AUTOTEST+GM_FAST` VICTORY oleada 20 sin errores.

## ACTUALIZACIÓN — SONIDOS REALES, no sintetizados (fase 22.B)

**Regla nueva de Pedro: prohibido sintetizar audio.** Los 48 SFX sintéticos se reemplazaron por grabaciones REALES de bancos libres. `make_sfx.py` queda de legado; el nuevo staging lo arma **`tools/real_sfx.py`** (copia archivos de Kenney + extrae UN disparo limpio de grabaciones reales de armas) → `normalize_audio.py` → `.ogg`. **El sistema de familias/pitch/mezcla NO cambió: solo los archivos.**

**Fuentes y licencias** (guardadas en `assets/audio/licencias/`, detalle por sonido en `assets/audio/LICENCIA.txt`):
- **34 archivos CC0** — packs de **Kenney.nl** (RPG Audio, Interface Sounds, Impact Sounds, Sci-Fi Sounds, Digital Audio). Uso comercial libre, sin atribución. Cubren: muerte (slime recortado + impactSoft = splat corto), impactos, daño/muerte del jugador, moneda (monedas reales) / XP (pluck), level-up (powerUp), compra (monedas), escalón (powerUp), fin/inicio de ronda, **melee** (knifeSlice/chop/impactos de madera-metal), **explosivo** (explosionCrunch), **energía** (láser), **improvisado** (vidrio).
- **14 archivos CC-BY 3.0** — las **armas de fuego** (pistola, rifle semiauto/cerrojo, subfusil, ametralladora, escopeta, francotirador): "Gunshot Sounds" de **Vincent Sevedge** (OpenGameArt), disparos reales de CZ-52 / SKS / Mosin-Nagant / escopeta. Kenney no tiene disparos realistas (solo láseres). **Requiere crédito** si se publica; es drop-in si Pedro prefiere CC0 propio (ElevenLabs/grabado).

**FALTANTES / a criterio de Pedro** (no aparecieron limpios y CC0 — punto 3 del prompt):
- **Caja registradora** real (ka-ching con campana): se usó "monedas" (Kenney rpg) como proxy. Un "cash register" propio quedaría mejor (freesound CC0 / ElevenLabs).
- **Armas de fuego CC0**: hoy son CC-BY (atribución). Si Pedro quiere CC0 puro, generarlas con ElevenLabs o grabar.
- **Splat/gore más húmedo** para la muerte: se usó slime (Kenney) recortado + impactSoft; un splat "tomate reventando" dedicado sería ideal.

No puedo escuchar los sonidos: la selección se hizo por nombre (Kenney tiene nombres descriptivos y calidad consistente) y análisis numérico (duración/banda/transiente). **Pedro juzga con los oídos** y reemplaza lo que no le guste (drop-in). Evidencia: hoja de contacto + demo de una ronda + demo de las 7 armas de fuego.

## ACTUALIZACIÓN — sonidos ELEGIDOS por Pedro + revisión de agudos (fase 22.B-fix)

Pedro descargó sus propios sonidos a `referencias_audio/` (mapeo en `SONIDOS_DESCARGA.md`). **Code ya no elige ni sintetiza: solo integra** (loudness + recorte de silencios + .ogg, pisando por nombre). Reemplazados: `compra` (caja registradora real), `moneda` (×2), `nivel` (level_up), `ronda_completa`, daño jugador (hombre→hurt_1, mujer→hurt_2), `muerte_jugador` (recortado a los primeros 8 s, por su nombre), muerte zombie 1/2/3, y disparos **pistola / rifle_semiauto / escopeta / subfusil** (un archivo por arma → pisa las variantes _a y _b). **XP restaurado** a la versión 19.G original (`31590e9`) por pedido de Pedro. Quedaron SIN cambiar (no descargados): rifle_cerrojo, ametralladora, francotirador, energía, explosivo, improvisado, muerte_4, muerte_gorda, y **todos los melee** (Pedro los quiere como están).

**Revisión de agudos** (varios sonidos molestaban por estridentes):
- **Pasa-bajos suave global** en el bus SFX: `buses.sfx_lowpass_hz = 8000` en `audio.json` (aplicado en `Audio._setup_sfx_lowpass`, 12 dB/octava). Recorta los agudos por encima de ~8 kHz de TODOS los SFX de una. Ajustable (subir = más brillo; 0 = desactivado).
- **Volumen de los más chillones** (medido por energía de alta frecuencia): la **moneda** elegida es extremísima (99 % de energía >8 kHz → el pasa-bajos ya la apaga) `coin.gain_db = -2`; la **caja registradora** brilla en 5-8 kHz `shop_buy.gain_db = -2`. Ambos ajustables en `audio.json`.

**A tener en cuenta** (duraciones largas de algunos elegidos): muerte zombie 2 ≈ 1000 ms, escopeta ≈ 1180 ms, compra ≈ 1830 ms, ronda_completa ≈ 4700 ms. Se integraron tal cual (Pedro los eligió); si molestan al superponerse en combate, recortar/re-elegir es drop-in.
