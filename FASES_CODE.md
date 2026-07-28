# FASES DE CODE — ESTADO Y PROMPTS PENDIENTES

## Estado (18/07/2026) — ACTUALIZADO

- COMPLETO: Fases 1-16, mini-fases 17.1-17.4 (balance integral auditado), Fase 18 (marcos de carta por calidad: artefactos por rareza, armas por rango, arnés verde, AUTOTEST VICTORY), **mini-fase 17.5 = Fase 19** (tarjeta de pickup: imagen + nombre + qué hace + costo + humor).
- PENDIENTE INMEDIATO: playtest grande de Lau con todo lo nuevo.
- DESPUÉS (a elección de Lau): Etapa C fondo blanco (13 hojas de personajes + piloto de animación del Granjero — arte ya generado), mini-fase tipografía (cuando Lau elija fuentes), diseño del arte de LA CASA (sesión de diseño con Claude), MODO INFINITO (diseño fino pendiente), polish final (mesa de truco animada, música, build).
- GAP DE ARTE REAL (F20-d, `python tools/art_coverage.py`): solo **6 ids** sin arte, TODOS sin hoja fuente (nada descargado): cuernos, fusil_asalto (armas), cerveza (Canva nunca subida), gorra_vieja/campera_comun/pantalon_comun (genéricas). TODO lo demás integrado: reliquias 7/7, drops 6/6, vestimenta 54/57, **items argentinos 16/16**, **jefes 7/7**, enemigos 12/12. "Descargado = en el juego" ✔ (0 hojas sin integrar).
- **COMPLETO (25/07/2026): mini-fase TIPOGRAFÍA** — identidad tipográfica centralizada, adiós a la fuente default de Godot. Ver "REPORTE MINI-FASE TIPOGRAFÍA" abajo.
- **COMPLETO (25/07/2026): FASE JEFES** — los 7 jefes se ven como MOLES amenazantes (arte real ya integrado en F20-d, pero chico y sin animación). Ver "REPORTE FASE JEFES" abajo.
- **COMPLETO (25/07/2026): FASE 21.B — BALANCE PROFUNDO** (crítico, HP, jefes, arquetipos). El juego se ganaba fácil y DESPAREJO. Ver "REPORTE FASE 21.B" abajo.
- **COMPLETO (26/07/2026): FASE 22.A — PANEL DE AJUSTE EN VIVO** (F1, solo dev). CAMBIO DE MÉTODO: el balance se ajustó 4 veces contra modelos/bots y las 4 el jugador humano lo encontró roto igual. A partir de ahora Code construye la HERRAMIENTA y Pedro decide los números JUGANDO. Ver "REPORTE FASE 22.A" abajo.

## REPORTE FASE 22.A (panel de ajuste en vivo)

**Por qué**: el método de balance por modelo/bot falló 4 veces (ver 21.B y anteriores). El humano siempre encontró el juego roto igual. Nueva regla: Code hace tooling, Pedro calibra jugando en tiempo real y GUARDA lo que se siente bien.

**Qué se construyó** (`scripts/ui/debug_panel.gd`, instanciado por `main._spawn_dev_panel`):
- **F1 abre/cierra** un panel superpuesto disponible en cualquier momento, también con el juego PAUSADO (`process_mode = ALWAYS`; tienda/level-up no lo congelan).
- **11 sliders en vivo** que mutan `GameData.run_config` EN MEMORIA (mismo Dictionary que leen los sistemas por referencia → aplican al instante en systems vivos, o al próximo enemigo en spawn/HP): HP jugador, daño armas, HP enemigos (global + pendiente geométrica/ronda), daño enemigos, velocidad enemigos, spawn densidad + spawn/ronda, HP jefes, crit chance (techo del soft-cap) y daño crítico.
- **3 knobs NUEVOS** que antes no existían, leídos en vivo: `player_hp_mult` (`player._sync_max_hp`), `crit_damage_mult` (escala el BONO de crítico en `weapon._roll_damage`), `enemy_speed_mult` (`enemy.setup`). Los otros 8 ya vivían en `run_config`.
- **Lecturas en vivo** (refresco 5 Hz, del EventBus): enemigos activos, DPS del jugador (ventana 5 s), kills/s, TTK del enemigo común (≈ HP efectivo / DPS, vía `wave_manager.debug_common_hp`), daño recibido /min, HP del jefe en %.
- **Atajos**: ir a ronda N (limpia horda/jefe, cierra menús, reanuda), matarme, curarme, +1000 oro, forzar jefe ahora (`wave_manager.debug_jump_to_wave` / `debug_spawn_boss`; `main.debug_jump_to_wave` / `debug_force_boss` coordinan menús+pausa).
- **GUARDAR ESTOS VALORES**: escribe TODO `run_config` a `res://data/run_config.json` (pretty JSON) — lo que Pedro calibra queda fijado sin transcribir a mano.
- **Solo dev**: se instancia si `OS.is_debug_build()` o `GM_DEVPANEL`. En la build final (export release, no-debug) `is_debug_build()=false` → el panel NO se crea y F1 no hace nada.

**Verificación**: `GM_PANELTEST` (arné headless, 15 asserts: knobs escriben el tipo correcto, HP jugador se re-aplica en vivo, JSON de guardado re-parseable, lecturas calculan, métodos debug responden) → PANELTEST PASS. Captura windowed con el panel abierto sobre una ronda real (lecturas pobladas: activos 34, DPS 86, TTK 0.9 s, daño/min 283). Smoke `GM_AUTOTEST+GM_FAST` VICTORY oleada 20 sin errores (el panel se instancia también en autotest y no molesta).

**Notas**: HP-enemigos/velocidad/spawn se aplican al PRÓXIMO enemigo (los ya vivos conservan sus valores; como son de vida corta, el cambio se siente en segundos). Daño de armas, crítico, HP jugador y densidad de spawn aplican de inmediato. Flags dev extra: `GM_PANELSHOW` (arranca visible, para capturas), `GM_PANELTEST` (auto-test).

## REPORTE FASE 21.B (balance profundo: crítico, HP de enemigos, jefes y ARQUETIPOS)

**Diagnóstico de Lau (playtesting)**: el juego se gana fácil (mata al Chancho r8 en segundos, ronda 9 ya con 50% de crítico, r11 sin peligro) y —lo peor— es DESPAREJO: con el Granjero (melee de área) arrasa, con el Policía (pistola de objetivo único) murió al principio dos veces. Marcador de restauración: commit `pre-balance-profundo`.

**Método — auditoría con MODELO ANALÍTICO (`tools/balance_audit.py`), no el god-bot.** El AUTOTEST es god-mode (+200% daño, AoE, farmeo) → su DPS está inflado y NO sirve para medir dificultad (límite ya documentado en Balance pase 3). El modelo encode las FÓRMULAS REALES (`weapon.gd _roll_damage`, `wave_manager _hp_mult`, `boss.gd setup`, `stats.gd`) y modela un jugador con "build decente" y otra "enfocada al crítico" para reportar por ronda: crítico acumulado, HP de enemigo/horda/jefe, DPS, TTK, y **DPS efectivo de cada arquetipo contra la horda real**. Corre `before`/`after` para el antes/después. Números clave abajo.

**1. CRÍTICO — rendimiento decreciente + nerf de fuentes.** La chance era LINEAL sin tope (`randf() < crit_chance/100`): un build enfocado llegaba a **~82% a r9** (modelo) y **>100%** al final (siempre crítico). Fix:
  - **Soft-cap** (`stats.gd crit_chance_effective`): `eff = ceiling·raw/(raw+scale)` con `ceiling=60, scale=90` (run_config). TODAS las fuentes (categorías, level-ups, artefactos, pasiva del Policía, Karambit, `high_crit`) pasan por acá — es la ÚNICA tirada de crítico del juego (`weapon._roll_damage`).
  - **Nerf de fuentes**: categorías LEY/PRECISO crit `4/8/14/21/30 → 4/7/11/15/20`; escalones 2darios (VICIOS-10/CIENCIA-10/FORTUNA-8/ANTIGUO-8) `8-10 → 6`; level-up "Ojo agudo" `+3 → +2`.
  - **Resultado (modelo, build enfocada)**: r9 **82% → 25.5%**, r10 27%, techo r20 ~33% (build maxeada absoluta ~38-40%). Objetivo del prompt (15-20% a r10 enfocado, techo 35-40%) cumplido: el crítico es ahora un objetivo de build, no algo que se junta solo.

**2. HP de enemigos — MID empinado.** La curva `_hp_mult` tenía una meseta aditiva en r8-14 (+0.30 sobre base ~4 = poco %) mientras la build crecía. Ahora hay UN knee (`pinch_start=8`): early aditivo r2-7, **geométrico** `×1.16/ronda` de r8 a r20 (% constante que no se aplana). Enemigo común r14 `104 → 142 HP` (+37%), r20 `343 → 345` (fin preservado), pero el MID r10-14 sube parejo. HP de horda total r14 `3869 → 5274`.

**3. JEFES — mucho más tanque.** `boss_hp_mult 5 → 55` + `boss_hp_wave_geom 1.04` (escala extra por ronda de jefe compuesta, en `boss.gd`). El hitbox NO cambia. **TTK del Chancho r8 (build decente, modelo): ~seg → 44s** (objetivo 40-60 ✓). Verificado también: Vaca r14 ~40s, Cosechadora r20 ~36s. HP efectivo dif1: Chancho `3500 → 38500`, r14 `7500 → 98500`, r20 `12000 → 188000`.

**4. ARQUETIPOS — EL HALLAZGO. Las armas de ÁREA tenían tope de objetivos INFINITO.** Con el spawn 2.8× (hordas densas), un arco de 360° (Guadaña) o un aura golpeaban a TODOS los enemigos en rango → su DPS escalaba con la densidad; las de objetivo único (pistola/ráfaga) pegan a UNO → planas. Medido: **ratio mejor/peor a r20 = 18.9×** (arco 20621 DPS vs pistola 1088). Fix SIN aplanar identidades:
  - **`archetype_max_targets`** (run_config, aplicado en `weapon.gd`): tope de enemigos golpeados por activación — `melee_arc:6, melee_orbital:4, explosive:10, aura:6, flame_dot:5, shoot_pierce:10`. Siguen siendo AoE (pegan a varios) pero con techo. Cono/estocada ya estaban acotados por `projectile_count`/`pierce` (no se tocaron). Tesla ya por `chain`.
  - **`single_target_damage_mult=1.6`** (compensación de las de objetivo único: más daño POR GOLPE, ya que no escalan con la densidad). Aplica a `shoot_single`/`shoot_burst` en `_roll_damage`.
  - **Resultado (modelo, DPS-vs-horda r20)**: ratio **18.9× → 3.1×**. La pistola del Policía `1088 → 1701` (viable), la Guadaña `20621 → 3903` (ya no es rey automático). Las de área siguen mejores contra multitud (su identidad), las de objetivo único brillan contra blanco único/jefe (la suya). Perforante (Barrett, línea) y orbital quedan arriba (~5300) como corresponde a su identidad de "fila/área concentrada".

**5. Daño base de armas (punto 6 del prompt)**: NO se bajó `weapon_damage_mult` (queda 0.8). El tope de AoE + el nerf de crítico ya recortan el DPS efectivo del jugador a la mitad (modelo: dps_hoard build decente r8 `888 → 481`); bajar el daño base encima castigaría a las de objetivo único recién compensadas.

**Herramientas nuevas**: `tools/balance_audit.py` (modelo antes/después, guard de balance reproducible), `tools/archtest.ps1` + arnés in-game `GM_ARCHTEST=<arma>` (build forzada de un solo arquetipo, stats decentes NO god, mide hasta qué ronda aguanta), `tools/balance_validate.ps1` (suite integral secuencial). El watchdog del autotest ahora respeta `GM_TEST_TIMEOUT` (game-seconds) e imprime la ronda alcanzada al cortar (Godot bufferea stdout hasta salir → hay que cerrar limpio).

**Verificación in-game**:
- **Integridad**: WEAPONTEST OK (las 61 armas disparan con los topes/soft-cap, sin errores de script). Smoke GM_FAST dif1 y dif3: VICTORY oleada 20 (el flujo completo corre con todos los cambios).
- **Ganable dif1**: AUTOTEST real (god-bot) dif1 → **VICTORY oleada 20**. Sigue ganable.
- **dif3**: AUTOTEST real dif3 → VICTORY oleada 20. El **god-bot NO es oráculo de dificultad** (god-mode: +200% daño; su crit +30 ahora TAMBIÉN soft-capea a ~15%): no muere ni en dif3. La losabilidad real (dif3 "poder perderse") la valida Lau jugando; el modelo muestra la curva mucho más dura (crítico ~1/3, DPS ~½, HP mid empinada, jefes ~10× tanque).
- **ARQUETIPOS (arnés nuevo `GM_ARCHTEST`, bot que KITEA con stats decentes NO god, dif1, tope ~r9)** — el hallazgo, VALIDADO jugando. Antes el Policía "moría al principio"; ahora:

  | arquetipo | arma | llega a | kills |
  |---|---|---|---|
  | **single (Policía)** | pistola reglamentaria | **r9 vivo** | 566 |
  | burst | M4A1 | r9 vivo | 1048 |
  | perforante | Barrett | r9 vivo | 852 |
  | **arco/área (Granjero)** | Guadaña | **r9 vivo** | 629 |
  | estocada | Horquilla | r9 vivo | 367 |
  | orbital | Maza | r9 vivo | 106 |
  | tesla | Cañón Tesla | r9 vivo | 466 |
  | explosivo | Granada | DIED r8 | 810 |
  | aura | Bong | DIED r7 | 35 |
  | cono/escopeta | Escopeta | DIED r6 | 278 |

  **7/10 arquetipos llegan a r9 vivos**; la **pistola single-target del Policía (566 kills) va a la par de la Guadaña arco del Granjero (629 kills)** — exactamente el equilibrio pedido: empezar con la pistola es viable y el melee de granja ya no es la mejor build automática. Los outliers bajos: Bong (aura pura de control/slow, no es matadora solo — brilla combinada) y Escopeta (cono de rango corto 300: el bot que HUYE mantiene a los enemigos lejos, donde el cono rinde poco — artefacto del kiteo más que del arma). Ningún arquetipo domina; el ratio catastrófico 18.9× quedó en ~3× (modelo).

**Deuda/notas 21.B**: (a) el god-bot no puede demostrar la losabilidad de dif3 — lo valida Lau jugando una run normal (¿siente peligro en r10-12? ¿necesita el kit completo al final?). (b) La Escopeta/Bong quedan flojas en el arnés de kiteo (por posicionamiento del bot, no necesariamente por balance real); revisar si Lau las siente débiles jugando. (c) Los knobs son triviales de tunear en `run_config.json`: `crit_softcap_*`, `hp_late_geom`, `boss_hp_mult`/`boss_hp_wave_geom`, `archetype_max_targets`, `single_target_damage_mult` — todo con antes/después reproducible en `balance_audit.py`.

## REPORTE FASE JEFES (los 7 jefes por fin se ven como moles: escala, bamboleo pesado, telegraphs legibles, códice)

**Punto de partida (contradicción resuelta con captura)**: el prompt decía "los jefes SIGUEN siendo cuerpos redondeados", pero la F20-d ya había integrado el arte real (`assets/sprites/boss_*.png`, `boss.gd _setup_boss_art`) y una captura `GM_BOSSSHOT` lo confirmó: **el sprite SÍ renderizaba**. El problema real no era "placeholder", era que el jefe se veía **chico** (oversize 2.4, apenas ~2x un zombie), **sin animación** (nunca recibió el bamboleo), **con el telegraph detrás del arte** (`z_index=-1`) y **sin ficha en el códice**. O sea: integrado pero no "imponente". Esta fase lo arregla.

**1. Escala e imposición (agrandé el SPRITE, no el hitbox)** — `boss.gd`: `BOSS_ART_OVERSIZE` 2.4 → **3.4** (el arte mide 3.4x la caja de colisión; el enemigo común usa 2.1). Resultado medido contra un caminante (hitbox 13, oversize 2.1 → ~55px): los jefes quedan **~3-6x más altos y ~6-9x más anchos** que un zombie. El **hitbox NO cambia** (`shape.scale` intacto) → balance idéntico, como pedía el prompt. Campo opcional `art_oversize` por jefe en `bosses.json` para empujar casos raros sin tocar la colisión (hoy ninguno lo necesita; el Chancho es ancho y bajo pero a 3.4 ya impone). Sombra de contacto **proporcional al ARTE** (no al hitbox): se reescala a la huella visible del sprite (`_shadow.scale` = ancho_arte·0.72). Contorno de tinta 1.5 → **1.9** (legibilidad a gran tamaño y de noche).

**2. Bamboleo procedural PESADO** — `boss.gd _animate_boss` (nuevo, corre cada frame si hay arte): misma técnica que `enemy.gd` (mide el desplazamiento REAL del frame, así sirve para perseguir y para embestir sin tocar patrones) pero **más lento y pesado** porque son moles: `BOB_SPEED` 3.4 rad/s (zombie 9.0), squash 0.06, rotación 0.045, **+ un "heave" vertical** (la mole se alza y cae al pisar) que el zombie no tiene. Espeja el sprite hacia donde camina (`_face`). Sin arte de poses (procedural puro), como pedía el prompt.

**3. Telegraphs legibles SOBRE el arte** — con una mole tapando el suelo, los avisos chicos (charge r70, summon r80) quedaban ocultos detrás del sprite. Fix: el `Telegraph` sube a `z_index=1` (por encima del arte) cuando hay sprite. Verificado en dif 6: el aviso de **stomp** (anillo grande) se lee alrededor y sobre el jefe, y el de **charge** (disco chico, el peor caso) se lee **encima** del sprite grande. El aviso previo ya no queda tapado.

**4. Legibilidad dif 6 (noche)** — 6 de 7 jefes son claros (Chancho rosa, Capataz/Espantapájaros/Patrón tierra, Vaca crema, Novia blanca) y **resaltan muy bien** sobre el piso nocturno oscuro. La **Cosechadora** (metal oxidado, oscura) es el único caso dark-on-dark: se distingue por el contorno de tinta 1.9, sus ojos incandescentes, la barra de HP y el nombre arriba. Aceptable (no se pierde con el fondo; en horda densa de r20 el combate es caótico por diseño).

**5. Códice** — el códice no tenía sección de jefes. Nueva sección **"Jefes (7/7)"** en `house.gd _build_collection_content` (`GameData.bosses_list()` aplana los datos por-ronda; `collection_icon("bosses")` → `boss_sprite`; descripciones ya estaban en `descriptions.json` "bosses"). Los jefes se **descubren** al enfrentarlos (`SaveManager.discover("bosses", id)` en `boss.gd setup`). `GM_CODEX_ALL` los revela para la captura; `GM_CODEX_SCROLL="max"` baja al fondo (fix: fijar el scroll contra `max_value` real tras asentar el layout — antes clampeaba a mitad).

**Fixes de arnés/captura descubiertos**:
  - **`GM_DIFF` no aplicaba en shots que arrancan por la casa**: `house._on_play` pisaba la dificultad con la seleccionada (default 1) → los shots de jefe/oleada salían siempre de día aunque pidieras dif 6. Fix: `GM_DIFF` manda sobre `selected_diff` al navegar (solo en captura; el juego normal nunca setea `GM_DIFF`).
  - **`GM_BOSSSHOT`** mejorado: el jefe entra EN PANTALLA (antes spawneaba a -300, medio cortado arriba) + un caminante COMÚN al lado como referencia de escala + `GM_BOSSTELE=stomp|charge|summon` congela un aviso para verificar legibilidad.
  - **`GM_BOSSCAP`** parametrizado por ronda (8/14/20) para capturar combate real en cada slot.
  - Herramienta nueva `tools/boss_contact.py`: contact sheet de los 7 sobre fondo oscuro con damero (delata cualquier crema/halo).

**Recorte (verificado, NO se regeneró)**: los 7 sprites de F20-d están **limpios** (rembg full-frame): cero crema, cero halo, multi-parte completos. Solo un resto tenue de sombra de piso bajo la panza del Chancho / pies de un par — lee como parte del arte, no como defecto. No hizo falta re-recortar.

**Verificación**: **BOSSTEST OK** (21 combos jefe×modificador: base/furioso/fértil — todos liberan, sin leaks, sin errores de script → valida escala+bamboleo+telegraph+discover). **SAVETEST OK** (el ERROR/WARNING de stderr es el sub-test de recuperación de save corrupto, esperado). Capturas en `capturas_jefes/`: `contact_bosses.png` (los 7 sobre fondo oscuro), `combat_r8.png` (El Chancho), `combat_r14.png` (El Espantapájaros), `combat_r20_clear.png` (El Patrón) y `combat_r20.png` (La Cosechadora [Tóxico] de noche, stress de r20) = **4 jefes distintos en combate real** cubriendo los 3 slots, `codex_jefes.png` (sección Jefes 7/7), `night_chancho_stomp.png` / `night_cosechadora_charge.png` (telegraphs legibles de noche), `scale_chancho.png` / `scale_patron.png` (mole vs zombie de referencia), `baseline_chancho_r8.png` (el "antes": jefe chico y cortado). No re-corrí AUTOTEST: el cambio es 100% visual (arte/escala/animación/UI), el hitbox y los patrones no se tocaron y BOSSTEST cubre la lógica de jefe.

**Deuda FASE JEFES**: la Cosechadora es el único jefe dark-on-dark; si Lau lo quiere más legible de noche haría falta un rim-light claro en el shader (fuera de alcance, riesgo). El bamboleo se validó por código + BOSSTEST (no se ve en un still); si Lau quiere, se puede grabar un gif.

## REPORTE MINI-FASE TIPOGRAFÍA (identidad tipográfica centralizada)

**Problema**: el juego usaba la fuente default de Godot en TODOS lados (nada de `default_font` ni theme registrado — solo `add_theme_font_size_override` sueltos) y se notaba.

**OJO — cruce de fuentes resuelto**: la primera pasada implementó Alegreya (yo elegí las fuentes por mi cuenta). Lau ya las había elegido en `ESTILO.md` "TIPOGRAFÍA OFICIAL": la definitiva es **Vollkorn + Vollkorn SC + Cabin Condensed** (+ Rye y Smokum para display). Segunda pasada = swap a las fuentes correctas. Las Alegreya se borraron (sin uso).

**Fuentes** (`GranjaMuerta/assets/fonts/`, con licencia por familia; libres/comerciales; ver `FUENTES.md`): **Vollkorn** (variable regular/bold + itálica variable, OFL), **Vollkorn SC** (Bold+Regular versalitas, OFL), **Cabin Condensed** (Regular+Bold, OFL), **Rye** (display, OFL) y **Smokum** (display, Apache-2.0 — está bajo `apache/` en el repo de Google, no `ofl/`). Cada `.ttf` con su `OFL-*.txt`/`LICENSE-*.txt` al lado, para publicar.

**Verificación de idioma (obligatoria)** — `tools/font_glyphcheck.py` (lee el cmap de cada TTF con fontTools): las **8 fuentes** (2 pasadas) soportan el castellano rioplatense completo — tildes min/MAY (á é í ó ú Á É Í Ó Ú), diéresis, **ñ/Ñ** y apertura **¿ ¡**. Vollkorn/Vollkorn SC/Cabin Condensed/Rye/Smokum todas OK; ninguna se descartó. Corre offline; queda como guarda si se agrega una fuente sin glifos.

**Sistema centralizado** — autoload nuevo `scripts/autoload/Fonts.gd` (registrado primero en `project.godot` para que el theme aplique antes de la escena). UN solo lugar decide el rol de cada fuente. Construye un `Theme` en código y lo aplica a la **Window raíz** (`get_tree().root.theme`), que persiste entre cambios de escena (casa/arena/tienda/overlays) — nada de fuentes hardcodeadas por escena. Roles (config de Lau):
  - **Cabin Condensed = DEFAULT** del theme → cubre HUD, botones, stats, números, panel Tab y todo texto sin rol. También `TooltipLabel` (tooltips nativos) y `RichTextLabel` (panel Tab/detalle) se setean en el theme.
  - **Vollkorn SC Bold (versalitas)** → nombres de items/armas: carta de tienda (`shop.gd` `name_l`), ficha de colección (`house.gd` `_collection_card`), nombre de la tarjeta de pickup (`hud.gd`).
  - **Vollkorn serif** → descripciones (carta `desc_l`), y por theme el códice/tooltips/panel Tab. **Itálica** → humor/flavor (flavor del pickup).
  - **Cabin Condensed Bold + contorno de tinta** → números de daño flotantes (`damage_number.gd` `_ready` → `Fonts.as_damage`).
  - **Rye (display)** `as_display` → "RONDA X" (`hud.gd` banner, fuente por-llamada en `_show_message`), ¡VICTORIA!/MORISTE (`end_screen.gd`), nombre de jefe (`hud.gd` `boss_name`), títulos de menú de pausa. (ESTILO.md decía Vollkorn SC acá; Lau lo refinó a Rye el 25/07 — actualicé la fila de ESTILO.md.)
  - **Smokum (display) `as_game_title`** → SOLO el título del juego en la pantalla de inicio. Cambié el texto del label de "LA GRANJA" a **"LA GRANJA MUERTA"** (Lau lo escribió así; si prefiere solo "LA GRANJA" es una línea en `house.gd`). Ningún otro uso de Smokum, para que no pierda fuerza.

**Contorno de tinta** (coherente con el entintado del arte, Fase 13): `Fonts.INK_OUTLINE` (#171210) en todo texto sobre el mundo — números de daño, banner central, nombre de jefe, nombre de la tarjeta de pickup, títulos de fin. Se leen sobre cualquier fondo (piso dorado de día, negro de noche).

**Re-verificación de layout de cartas (Fase 19.B, DOS veces — las métricas cambian con cada fuente)** — `GM_CARDTEST` = **0 fallas / 487**. Con Vollkorn SC Bold (más alta que Alegreya SC) 5 nombres larguísimos ("Pistola de laboratorio láser", "Cuchillo afilado en la vereda") fallaban por **1px de alto** (envolvían a 2 líneas de 18px sobre un área útil de 17px). Fix: **bajar el contorno del nombre de 3→2 px** en `shop.gd` — el área útil descuenta 2·outline, así recuperan el alto justo para entrar a 6px (piso legible) sin tocar los rects ni el arte. Legibilidad en chico verificada: fichas 132×128 (nombres Vollkorn SC limpios a 12px, "GUADAÑA"/"CAÑON TESLA" con ñ) y panel Tab (serif con miniaturas).

**Fixes de arnés de captura descubiertos**:
  1. `GM_CARDTEST` **no tenía branch en `house.gd`** → la casa nunca navegaba a Main y el test se colgaba (por eso F20-c debió correrse por otra vía). Agregado a la navegación (junto con `GM_SHOT`) → ahora corre headless por `run_test.ps1`.
  2. Los captures `GM_SHOT` necesitan **render real**: en `--headless` no hay frame y `frame_post_draw`/`get_texture` cuelgan. `tools/capture.ps1` los corre **en ventana** (sin `--headless`), como notaba la Fase 9. Modos nuevos: `GM_ENDSHOT` (pantalla de fin), `GM_DMGSHOT` (equipa arma rápida en `GM_WAVECAP` para garantizar números de daño en la captura).

**Verificación**: `GM_CARDTEST` 0/487 (con Vollkorn SC) · SAVETEST/ENEMYTEST/WEAPONTEST/BOSSTEST **OK** · **AUTOTEST VICTORY oleada 20** (la tipografía no toca el gameplay; corrido en la 1ª pasada, el swap de fuentes no cambia lógica). Capturas en `capturas_tipografia/`: `type_system.png` (los roles), `inicio.png` (título "LA GRANJA MUERTA" en Smokum), `tienda_mix.png`/`tienda_largos.png` (versalitas Vollkorn SC en los banners, serif en desc, Cabin en HUD), `arena_danio.png` (números de daño Cabin Bold entintados), `codex.png` (fichas 132×128 legibles), `victoria.png` (¡VICTORIA! en Rye). Herramientas nuevas: `tools/font_glyphcheck.py`, `tools/type_specimen.py`, `tools/capture.ps1`.

## Estado histórico (15/07/2026)

- Fases 1-8 (incl. 5.5): COMPLETAS. Arnés en verde (ENEMYTEST/WEAPONTEST/BOSSTEST OK, AUTOTEST VICTORY oleada 20). Ver "REPORTE FASE 8" abajo.
- Fase 9 (integración arte del mapa): COMPLETA (15/07). Arnés en verde + capturas en `capturas_fase9/`. Ver "REPORTE FASE 9" abajo.
- Fase 10 (2do playtesting + íconos de armas): COMPLETA (15/07). Arnés en verde (incl. GM_SAVETEST nuevo) + capturas en `capturas_fase10/`. Ver "REPORTE FASE 10" abajo.
- Fase 11 (integración del arte restante): COMPLETA (15/07). Arnés en verde + capturas en `capturas_fase11/`. Ver "REPORTE FASE 11" abajo.
- Fase 12 (3er playtesting: rarezas, color de cartas, items faltantes, halos): COMPLETA (16/07). Arnés en verde + capturas en `capturas_fase12/`. Ver "REPORTE FASE 12" abajo.
- Fase 13 (coherencia visual de la arena, 100% estética): COMPLETA (16/07). Arnés en verde + antes/después en `capturas_fase13/`. Ver "REPORTE FASE 13" abajo.
- Fase 15 (quitar el fondo crema de los sprites del MAPA, definitivo): COMPLETA (17/07). Solo el mapa. Arnés en verde + `capturas_fase15/`. Ver "REPORTE FASE 15" abajo. ESPERANDO APROBACIÓN DE LAU para seguir con personajes/enemigos/íconos.
- Mini-fase 17.3 (más escalones de categorías + arreglo del arnés colgado): COMPLETA (18/07). Ver "REPORTE 17.3" abajo. Commits `3f8f201` (escalones) y `e9d5bcc` (arnés).

## REPORTE BALANCE PASE 3 (con datos: TTK/DPS medidos, late-game empinado)

**Evidencia de Lau**: un jugador NUEVO limpiaba en ronda ~15. Diagnóstico: la curva de HP se aplana en rondas altas vs el crecimiento de la build.

**Instrumentación** (`GM_TTK`, `wave_manager`): por ronda loguea HP efectivo del enemigo normal, DPS del jugador (daño total repartido), TTK, killpower (enemigos/seg matables), spawn_rate, kills, nivel. `tools/ttk_plot.py` grafica antes/después (PIL, sin matplotlib) → `capturas_fase20/ttk_curvas.png` + tabla.

**Lo que mostró el baseline** (`ttk_before.log`): el cruce está en **r16-17**. HP enemigo r14→r20 solo **+10%** (87→96) mientras el DPS de la build **+134%** (3669→8578). killpower salta de ~40 (r8-16) a **89** (r20); el margen (spawn_rate/killpower, cuánto exige la ronda) CAE de ~0.25 a **0.17** en r17-20 → el late-game se vuelve MÁS trivial justo cuando debería endurecerse. Causa: `hp_slope_late` era ADITIVO 0.10 sobre una base ya ~4.0 = +2%/ronda.

**Fix (data-driven)**:
- **HP late-game ADITIVO → GEOMÉTRICO** (`_hp_mult`): tras `pinch_end`, `hp_late_geom`=1.22 (=+22%/ronda compuesto, NO se aplana al crecer la base). hp_mult r20: **4.54 → 13.0** (enemigos ~3× más HP al final). r14=3.94 sin cambio (el pinch queda igual).
- **Densidad de spawn late** (`spawn_late_mult`=1.4 desde `late_spawn_from`=15): hordas +40% densas en r15-20 para que el rodeo no baje aunque la build mate rápido.

**Validación con datos** (`ttk_after.log`, AUTOTEST **VICTORY** oleada 20 → sigue GANABLE con build fuerte): killpower AISLADO (mismo DPS de la build del baseline ÷ la HP nueva, para sacar el ruido) r20 **89 → 28** (−69%); el late-game queda ~28-42 (nivel del mid) en vez de explotar. Margen r20 **0.17 → ~0.68**: el jugador usa ~68% de su capacidad (antes 17%). Curvas antes/después en `capturas_fase20/ttk_curvas.png`.

**LÍMITE HONESTO del método**: el bot del AUTOTEST es GOD-MODE (+200% daño, 400 HP) y su "DPS medido" está inflado por el AoE (que escala con el tamaño de la horda: más enemigos, más tanques → más daño total) y porque farmea más nivel con hordas densas. Por eso el killpower CRUDO del after también sube — hay que aislarlo con el DPS del baseline (lo que hace el chart). El bot sirve para probar que sigue GANABLE, NO para decir "es lo bastante difícil": **eso lo valida Lau jugando** una run nueva (build normal) y viendo si r16-20 ya exigen el kit completo. El knob es trivial de tunear: `hp_late_geom` (1.22) sube/baja la dureza final; `spawn_late_mult` la densidad.

**PENDIENTE**: validación de Lau jugando (feel r16-20 con build normal, no god-bot).

## REPORTE FASE 20-d (descargado = en el juego: items argentinos + jefes + guarda)

**Reporte de Lau**: items sin imagen aunque el arte estaba descargado. Se cruzó TODO `referencias/` (70 archivos) contra el manifest + `ICON_SHEETS` + `BOSS_SHEETS` + `SHEETS`. Descargadas y SIN integrar: **items argentinos 1/2/3** (17 artefactos) y **7 hojas de jefe**. (`9k.png` = foto de naipes de truco de Lau, referencia de diseño, no es hoja de items. `carta *`/`boceto` = fuentes ya convertidas a `marco_*.png`. `casa a modificar` = mockup.)

**Integrado (nuevo)**:
- **16 items argentinos** (`ICON_SHEETS`, prefijo artefacto): mate, termo, choripán, parrilla, fernet, alfajor, dulce_leche, facturas, sube, sifón, quiniela, ñoquis, amuleto_gauchito, baraja_truco, rapé, asado_domingo. rembg-por-caja unió los multi-parte (fernet=botella+vaso). La 5ª pieza de la hoja 3 (botella de vino "Viñas de Balbo") NO se integró: no hay id que le calce (vino_caja=tetra ya arteado; licor_casero=frasco de tela CONFIRMADO por Lau en F12; cerveza es otra cosa) → extra descartado.
- **7 jefes** (`build_boss_sprites`, rembg full-frame → `assets/sprites/boss_<id>.png`): chancho, capataz, vaca_gigante, espantapajaros_vivo, novia_silo, cosechadora, patron. `boss.gd` ahora usa el sprite real (mismo patrón que enemy.gd: shader `actor_art` para tint/flash/contorno, creado EN CÓDIGO — sin tocar Boss.tscn); el hitbox NO cambia (`BOSS_ART_OVERSIZE` solo escala el arte) → balance idéntico. Sin arte cae al polígono placeholder. Reemplaza el cuadrado/círculo de la Fase 13.

**El gap REAL restante = 6 ids, TODOS sin hoja fuente** (nada que integrar, no es bug):
- `cuernos`, `fusil_asalto` (armas): no están en 'armas personaje' ni en ninguna hoja.
- `cerveza` (artefacto): iba de Canva (cerveza.png) y nunca se subió.
- `gorra_vieja`, `campera_comun`, `pantalon_comun` (vestimenta genérica de relleno): ninguna hoja las trae.
Cobertura: Armas 59/61 · Artefactos 113/114 · Vestimenta 54/57 · Enemigos 12/12 · **Jefes 7/7** · Reliquias 7/7.

**Guarda "descargado = en el juego, SIEMPRE"** (dos chequeos complementarios):
1. `tools/art_coverage.py`: cruza `referencias/` + ids de datos vs arte integrado. Reporta hojas descargadas sin integrar (hoy **0**) y cada id sin arte con su POR QUÉ. Corre offline; es el guard de que no quede arte descargado afuera.
2. `GM_INTEGRITY` (in-game) extendido: ahora chequea también **vestimenta** y **jefes** (antes solo armas/artefactos). `no_icon` = 6 (los de arriba), matchea art_coverage.

**Verificación**: `GM_INTEGRITY` no_icon=6 (era 19). BOSSTEST OK (7 jefes con sprite, patrones + flash + free correctos). Contact sheets `capturas_fase20/contact_{argentinos,bosses}.png` + jefes in-game `boss_chancho.png` (sprite real, escala/contorno/piso OK). Import OK. SAVETEST OK.

## REPORTE FASE 20-c (nombres de carta rotos — auto-test de TODAS las cartas)

**Reporte de Lau jugando**: pese al fix de la F18-b, nombres que se salían del banner o quedaban mal puestos. La F18-b "probó 5 nombres" y no alcanzó.

**Herramienta nueva (lo que pidió Lau)** — `GM_CARDTEST` (`main.gd _run_card_test` + `shop.gd debug_*`): renderiza **las 487 cartas** por el camino REAL de la tienda (`_apply_frame` + `_set_card_name`, no una maqueta) — cada arma en los 6 marcos de rango (el rango se rolea), cada artefacto en su marco de rareza, cada reliquia en boss_relic — y verifica automáticamente que el nombre entre en su rect. Con `GM_CARDSHOT` saca grilla-captura (peor caso por marco / las fallas). Queda como **guarda de regresión**: si se agrega un nombre que no entra en algún banner, el test tira `FALLO` (exit≠0).

**Causa raíz (por qué la F18-b no bastó)**: el chequeo "texto dentro del rect" pasaba, pero el **rect era más grande que el ribbon** del arte → el nombre entraba "en el rect" pero se derramaba sobre el marco/pergamino. Además el **contorno** (outline 3px) no se descontaba: el glifo entraba pero su halo se salía. La F18-b probó pocos nombres y ninguno destapó el gap.

**Fixes**:
1. **Rects `name` recalibrados a la BANDA PLANA ESCRIBIBLE de cada ribbon** (`data/card_layouts.json`), medidos con `tools/marco_grid.py` (montaje de los 10 marcos con grilla 0.05 → `capturas_fase20/marcos_grid.png`). Angostos a propósito: un nombre largo ENVUELVE dentro del ribbon en vez de correrse a las puntas/el marco.
2. **`_set_card_name` descuenta el contorno** (área útil = rect − 2·outline) y **baja hasta 6px** (antes 7); envuelve y mide contra el área útil, así glifo+contorno quedan DENTRO del ribbon. Devuelve bool (entró / no entró) para el auto-test.

**Verificación**: `GM_CARDTEST` = **0 fallas / 487** (armas×6 + 114 artefactos + 7 reliquias). Capturas del peor caso (nombre más largo) por cada uno de los 11 marcos: `capturas_fase20/cardkey_00..02.png` — todos sobre su banner, sin derrame. Camino REAL con datos reales (íconos/stats/precio): `shop_real_long.png` (los 5 nombres más largos en marcos ornados, `GM_SHOPMIX+GM_SHOPLONG`). SAVETEST OK. Los nombres larguísimos ("Cuchillo afilado en la vereda", 29 chars) rinden chicos (6px) pero LIMPIOS en el ribbon; achicarlos menos exigiría banners más grandes (cambio de arte, fuera de alcance).

## REPORTE FASE 20 (integración de 3 bloques de arte: reliquias, drops, vestimenta)

**Qué se integró** (67 piezas nuevas, todas de `referencias/`):
- **Reliquias de jefe (7/7)**: `reliquias jefe.jpg` → `assets/iconos/artefacto_reliquia_{jamon,silbato,cencerro,sombrero,velo,bujia,reloj}.png`. Cierra el gap: las 5 que caían al emblema (jamón, cencerro, sombrero, velo, bujía) ya tienen arte; silbato/reloj dejaron de reusar el ícono del **artefacto homónimo** (`silbato`/`reloj_bolsillo` SON artefactos reales, id 114) y ahora usan su arte de reliquia propio.
- **Drops (6/6)**: `drops.jpeg` → `assets/iconos/drop_{moneda,gema,corazon,bolsita,semilla,medallon}.png`. Reemplazan el dibujo por código de la Fase 13. In-game se usan **moneda** (GOLD) y **gema** (XP); corazón/bolsita/semilla/medallón quedan extraídos y listos pero SIN spawn (como el corazón dibujado de la F13 — no hay drop de vida/otros todavía).
- **Vestimenta (54/57)**: 9 hojas `vestimenta A..I` → `assets/iconos/vestimenta_<clothing_id>.png`. Cierra 0/57 → **54/57**. Faltan 3 genéricas SIN hoja: `gorra_vieja`, `campera_comun`, `pantalon_comun` (la hoja I solo trae 3 de las 6 genéricas: gorro/remera/zapatillas comunes).

**Pipeline nuevo** (`tools/prepare_assets.py` `build_icon_sheets()`, flag `--icons`): recorte por **rembg por caja de celda**, NO por el manifest de componentes. Por qué NO el detector:
  1. Las hojas D-I traen **etiquetas de texto grandes** ("1) Holey Knitted Beanie") que el detector agarraría como componentes → rompe conteo/orden. Las cajas se recortan por debajo de la banda de etiqueta.
  2. Muchas piezas son **pálidas** (velo, delantal blanco, alpargatas, chaleco de lana, botas/guante blancos, bombacha, remera): su color cae a <30 del crema y el detector (`dist>=30`) las perdería o fragmentaría. rembg es saliency → las separa igual (probado con los animales blancos de la F15).
  3. Celdas **multi-pieza** (guantes/botas/sandalias/pantuflas ×2, herraduras) → rembg une todo el contenido de la caja.
  Config declarativa `ICON_SHEETS` (grilla 2×3 con `_grid6`, cajas a medida para reliquias). Verificación a ojo: `capturas_fase20/contact_{reliquias,drops,vestimenta}.png` — las 67 salieron limpias (cero crema, cero halo, cero residuo de etiqueta, multi-parte completas, pálidas perfectas).

**Cableado** (sin tocar llamadas existentes):
- `GameData.clothing_icon(id)` → `vestimenta_<id>.png`; enchufado en `item_icon(kind="clothing")` y `collection_icon("clothing")` (antes devolvían null). El popup de pickup, el panel Tab y la colección ahora muestran el arte real de vestimenta.
- `GameData.drop_icon(name)` → `drop_<name>.png`; `DropGfx._draw` dibuja el sprite si existe, con **fallback** al dibujo por código si falta el arte.
- `boss_relics.json`: campo `icon` de las 7 → `reliquia_<x>` (resuelto por `_icon_alias`, ya existente de la Fase 19).

**Hoja F — ids corregidos contra el diseño** (los docs son la fuente de verdad): `clothing.json` tenía ids que CONTRADECÍAN VESTIMENTA.md/PERSONAJES.md. El Carnicero (PERSONAJES.md l.95) es **delantal manchado (+melee) / guante de malla (+armor) / botas blancas (+life_steal)**, pero los datos inventaban una "Cofia" y corrían los nombres un lugar. La Bruja estaba "a definir" en los docs y sus 3 nombres (Sombrero/Capa/Botas) eran inventos; se definió = **pañuelo con cintas / chal de amuletos / faldas oscuras** (calza con el arte). Correcciones (id+nombre+desc, **stats/slots/categorías intactos → balance idéntico**):
  - `carnicero_cofia` → `carnicero_delantal` ("Delantal manchado", +melee) · viejo `carnicero_delantal` → `carnicero_guante` ("Guante de malla", +armor) · `carnicero_botas` sin cambio.
  - `bruja_sombrero` → `bruja_panuelo` · `bruja_capa` → `bruja_chal` · `bruja_botas` → `bruja_faldas`.
  Ahora el arte de la hoja F calza 1:1 con los nombres (cero arte que mienta, mismo criterio que el Sombrero de la reliquia). Referencias sólo en `clothing.json` + `descriptions.json` (verificado por grep: nada en characters/scripts/scenes). `GM_INTEGRITY` post-cambio: `no_desc 0`, sin dangling.

**Verificación**: contact sheets de los 3 bloques + capturas in-game `capturas_fase20/popup_reliquia.png` (silbato de reliquia dedicado), `popup_vestimenta.png` (overol REAL, ya no el emblema) y `arena_drops.png` (monedas y gemas sprite en el piso). Arnés: SAVETEST/ENEMYTEST OK, `GM_INTEGRITY` sin hallazgos nuevos (mismos 19 art gaps: armas + items argentinos; la vestimenta no rompió nada), **AUTOTEST VICTORY oleada 20** (kills 8539, oro 10051, nivel 17, stderr 0 líneas — corrido sobre `66e9c13`; la corrección de F es data-only y no toca el camino del autotest, cubierta por `GM_INTEGRITY`).

**Deuda F20**: 3 genéricas sin arte (gorra_vieja, campera_comun, pantalon_comun) + los 19 art gaps de siempre (10 armas de personaje, 17 items argentinos, cerveza). Las 4 sobras de drops (corazón/bolsita/semilla/medallón) esperan mecánicas que las usen.

## BUG DEL IMÁN DE DROPS (inf/NaN) — el `pull` sin piso se volvía un EMPUJADOR

**Síntoma**: una run completa escupía miles de `WARNING: Vector2 cannot be normalized, the elements must be finite` desde `pickup.gd` (una corrida real: **21.916** warnings de UN SOLO drop). Aparecía ~1 de cada 3 runs.

**NO era** (las tres hipótesis obvias, las tres descartadas con evidencia):
- *División por distancia cero*: todos esos sitios ya estaban guardados (`dist > 1.0`, `dl > 0.01`).
- *Normalizar un vector nulo*: Godot devuelve `(0,0)` en silencio para eso. El texto del warning dice "must be finite" → solo salta con NaN/inf.
- *El `lerp` sin clamp de la línea 55* (era la sospecha más linda: es el ÚNICO lerp sin clamp del proyecto y está justo arriba). Falso: con un frame de 200ms el peso es 1.2 y el lerp ACHICA el vector (×0.2); para crecer haría falta >333ms sostenidos ~250 frames seguidos. Quedó sin tocar.

**Causa raíz real** (`pickup.gd` `_process`): `pull` tenía techo (`minf(..., 650)`) pero **NO piso**.
```
var pull: float = 260.0 + (range - dist) * 2.0     # <- podía ser NEGATIVO
```
Con un drop magnetizado a `dist > range + 130`, `pull` se vuelve negativo y **el imán pasa a empujar**. Es auto-alimentado: empuja → `dist` crece → `pull` más negativo → acelera. A los ~20s (1173 frames) la posición desborda el float: `length()` → `inf` → `pull` → `-inf` → `normalized()` da `(0,0)` y `(0,0) * -inf` = **NaN**. Desde ahí el drop es un zombi: nunca se recolecta (`dist=NaN` nunca es `< COLLECT_DIST`) y tira el warning cada frame para siempre. `normalized()` era el mensajero, no el culpable — la corrupción pasaba una línea antes y ~1100 frames atrás.

**Por qué era intermitente**: hay que entrar a la rama del imán estando LEJOS. `_magnet` es pegajoso (una vez true, siempre true) y sobre todo la **Bujía de la Cosechadora** (`always_magnet`) mete a TODOS los drops en la rama sin mirar distancia → correlaciona con runs que llegan a la ronda 20.

**Fix**: `clampf(260.0 + (range - dist) * 2.0, 260.0, 650.0)` — mantiene la intención (tira más fuerte cuanto más cerca, con techo) y nunca se invierte.

**Diagnóstico** (cómo se cazó): instrumentación temporal que imprime `self/player/dist/range/pull/born_at` en la primera ocurrencia. La línea que lo resolvió: `self=(-1.85e19, 1.06e18) self_fin=true player_fin=true dist=inf pull=-inf born_at=(-404, 135)` → ni el jugador ni el drop eran NaN al principio; el drop había VOLADO lejísimos desde una posición normal.

**Repro determinista**: `tools/nan_repro.gd` (`godot --headless --path GranjaMuerta --script res://tools/nan_repro.gd`) — arranca de los valores reales del diagnóstico y muestra las dos ramas: sin clamp la posición deja de ser finita en el frame 1173; con clamp el drop se recolecta en el frame 135. Sirve para re-verificar sin esperar 15 min de AUTOTEST.

**Verificación**: 4 AUTOTEST en paralelo post-fix → **0 warnings** en las 4, VICTORY oleada 20 en las 4 (antes saltaba ~1 de cada 3). OJO con el método: correr instancias de Godot EN PARALELO hace que compitan por el mismo `user://` save y ensucia stderr con errores de `SaveManager` (.tmp pisado) — es artefacto del test, no del juego; la verificación limpia se hace secuencial.

## REPORTE FASE 19 / mini-fase 17.5 (tarjeta de pickup) — cerrada en 2 pasadas

**Pasada 1 (commit `6d6e60d`)**: el rediseño en sí. El popup viejo tiraba stats crudas en una línea y NO mostraba los efectos especiales de las reliquias (`player_flags`) — por eso "no se entendía". Quedó como TARJETA: imagen grande + nombre (color de rareza/rango) + UNA línea de qué hace + UNA de `Costo:` + el humor de `descriptions.json`, 2.6s arriba y fade. Piezas: `EventBus.pickup_notice` pasa un Dictionary `{title,icon,effect,cost,flavor,accent}`; `GameData.pickup_lines()` separa positivos (efecto) de negativos/Enfermedad (costo) y traduce `player_flags`/`grant_structure` a frases humanas; `hud.gd _build_pickup_popup`. Aplica a reliquias, vestimenta de élite y **cualquier pickup futuro** (quien emita la señal ya hereda la tarjeta).

**Pasada 2 (esta sesión)** — la tarjeta funcionaba pero la captura la delataba: mostraba el EMBLEMA de reserva, no el ícono real. Tres arreglos:
1. **El ícono real no salía nunca en las reliquias** (causa raíz): las reliquias se llaman `silbato_capataz`/`reloj_patron` pero su arte es `artefacto_silbato.png`/`artefacto_reloj_bolsillo.png` → `artifact_icon()` devolvía null y caía al emblema. Fix DATA-DRIVEN: campo opcional `"icon"` en `boss_relics.json` + `_icon_alias` en `GameData`, resuelto DENTRO de `artifact_icon()` → el ícono real aparece en la tarjeta, el panel Tab y la colección **sin tocar una sola llamada**. Las otras 5 reliquias (jamón, cencerro, sombrero, velo, bujía) no tienen arte todavía: siguen con emblema a propósito, no es bug.
2. **La tarjeta tapaba el combate**: un `TextureRect` sin `expand_mode` pide el tamaño NATIVO del PNG (~400px), así que `custom_minimum_size` actuaba de piso y la tarjeta crecía a ~400px de alto. `EXPAND_IGNORE_SIZE` + cuadro fijo `PICKUP_EMBLEM` (72→128) la deja compacta con el arte grande adentro.
3. `offset_top` 88→56 (la tarjeta rozaba al jugador, que está en el centro) y el glifo ◆ del emblema ahora escala con la caja (`PICKUP_EMBLEM*0.45`) en vez de quedar fijo en 34px.

**Verificación**: SAVETEST/ENEMYTEST/WEAPONTEST/BOSSTEST OK + AUTOTEST VICTORY. `GM_INTEGRITY` sin hallazgos nuevos (solo el `horquilla` intencional + 19 art gaps conocidos). Capturas `capturas_fase19/popup_reliquia.png` (Silbato del Capataz, con el silbato de verdad) y `popup_vestimenta.png` (Overol, emblema porque la vestimenta sigue 0/57 de arte).

**Nota de arnés**: `run_test.ps1 -ExtraEnv` NO se puede invocar con `powershell -File` (el hashtable se stringifica y el script aborta). Hay que llamarlo en la MISMA sesión: `& tools/run_test.ps1 -Test ... -ExtraEnv @{...}`.

**Deuda F19**: cuando llegue el arte de las otras 5 reliquias y de la vestimenta, alcanza con nombrar el PNG como el id (o agregarle `"icon"`) — la tarjeta lo toma sola.

## REPORTE 17.3 (escalones 2/4/6/8/10 + el arnés ya no se cuelga)

**1. Escalones ampliados (datos)** — `data/categories.json`: cada categoría pasó de 3 escalones (2/4/6) a 5 (2/4/6/8/10). Los nuevos 8 y 10 son los **poderosos**, definidos por categoría siguiendo el espíritu de SINERGIAS.md: el **8** suma una stat de FIRMA de la categoría (ej.: GRANJA gana +HP; VICIOS +vel. ataque; LEY +daño crítico; ANTIGUO +chance crítico) y el **10** desata un pago que **define la build** (casi todas rematan con un +% de Daño global o su stat estrella), con la anti-sinergia (el costo) creciendo en paralelo (GRANJA -14 esquiva, LEY -19 suerte, CIENCIA -31 HP, etc.). Todos los stats usados son claves válidas de `STAT_INFO`.

**2. UI — cero cambios de código, ya era data-driven**: la barra de tienda (`shop.gd` `_render_synergies`, muestra `count/next` y `N MAX`), los tooltips de categoría (`GameData.category_tooltip`/`category_tiers`), el panel Tab (`build_panel.gd`, `category_next_count` + MAX) y el popup didáctico (`player.gd refresh_synergies` → `EventBus.tier_activated`) leen los escalones DIRECTO de los tiers en datos → ahora muestran 2/4/6/8/10 y activan los niveles 8 y 10 solos. La línea "Suma X (escalones 2/4/6)" de `shop.gd _category_lines` se arma con `"/".join` de los counts → ahora dice 2/4/6/8/10. Solo se actualizaron comentarios y SINERGIAS.md (la tabla ahora dice 2/4/6/8/10 y explica los 8/10 poderosos).

**3. EL ARNÉS QUE SE COLGABA — causa raíz** (esto es lo que se comió las 2 horas): los tests de arena (`GM_ENEMYTEST/WEAPONTEST/BOSSTEST/FPSTEST`) corren DENTRO de `arena._ready`, pero la escena principal es `House.tscn` y **solo auto-navegaba a la arena para `GM_AUTOTEST`**. Corriendo un test de arena solo con su env, el juego headless se quedaba clavado en la pantalla de la casa PARA SIEMPRE (no hay input que apriete "Jugar") → el test nunca arrancaba, nunca imprimía, nunca salía. **NO era un loop infinito ni el spawn 2.8× de la 17.1** (esa hipótesis era incorrecta: el test de enemigos usa `EnemyPool.spawn` con cantidades fijas, no el spawn rate de las oleadas, y `wave_manager` se apaga con esos envs). Fix en `house.gd`: esos envs ahora hacen `call_deferred("_on_play")` como el AUTOTEST → entran directo a la arena. Con el fix: **ENEMYTEST OK en 34s**.

**4. Blindaje anti-cuelgue (para que NUNCA MÁS pase)**:
  - **Watchdog in-engine** por test: `arena.gd _arm_test_watchdog` (enemy/weapon/boss) y `main.gd _arm_autotest_watchdog`. Si un test no llega a su `quit()` en `TEST_TIMEOUT_SEC` (600s de arena / 1200s autotest; override con env `GM_TEST_TIMEOUT`), imprime `<TEST> TIMEOUT active=.. total=..` + `FALLO` y aborta con código ≠ 0. El timer ignora pausa/time_scale. LÍMITE conocido: es un `SceneTreeTimer`, así que NO dispara si el hilo principal está 100% congelado (loop sincrónico) — para ese caso está el punto siguiente.
  - **AUTOTEST se auto-cierra**: al ganar/morir en modo autotest ahora llama `get_tree().quit()` (antes el `EndScreen` quedaba pausado eternamente → el proceso no salía nunca aunque el juego "terminara").
  - **Runner externo con timeout DURO**: `GranjaMuerta/tools/run_test.ps1 -Test GM_X -TimeoutSec N`. Usa `Start-Process -PassThru`/`WaitForExit`; si se pasa, MATA el proceso y reporta FALLO con el log. Es el backstop definitivo (cubre el hilo congelado). Notas del entorno: el .exe de Godot (WinGet) retorna enseguida con `& $g` (hay que usar Start-Process), y Godot block-buffea stdout al redirigir (no ves nada hasta que sale).

**Verificación 17.3** (solo lo relevante a este cambio, como pidió Lau): **SAVETEST OK**, **AUTOTEST VICTORY oleada 20** (kills 8450, nivel 17, oro 10532 — dif 1 sigue ganable con los escalones nuevos, la build llega a 8/10 sin romperse ni crashear) y, ya con el arnés arreglado, **ENEMYTEST OK** (34s). No se re-corrieron WEAPON/BOSS (irrelevantes a escalones; el fix de boot aplica igual a ellos).

**Deuda 17.3**: WEAPONTEST/BOSSTEST no se re-corrieron esta sesión (deberían pasar con el fix de boot, verificar en la próxima). El watchdog in-engine no cubre el hilo congelado (por diseño lo cubre el runner externo).

## REPORTE FASE 15 (fondo crema fuera de los sprites del mapa — técnica nueva)

**Restore point**: el proyecto NO es repo git → backup a filesystem en `JUEGO/_backup_pre_fase15/` (los 16 PNG del mapa + `prepare_assets.py` de antes). Para restaurar: copiar de vuelta.

**Técnica ganadora = rembg** (removedor con IA, u2net local; `pip install rembg`). Ganó la evaluación 13/15 de un saque, con bordes limpios y —lo importante— resuelve los huecos ENCERRADOS que NINGUNA técnica de conectividad alcanza: el enrejado del molino quedó ver-a-través perfecto, cosa que el flood-fill y los umbrales de color nunca lograron. Distinguió los animales BLANCOS (chiva, oveja, vaca) del fondo crema sin comerse la lana ni dejar halo — imposible con umbral de color.

**Por qué rembg y no lo demás** (probado y descartado, no asumido):
- Flood-fill desde bordes en LAB: FALLA en la cerca (el crema entre travesaños está encerrado, no toca el borde) Y en el molino (enrejado encerrado). Peor que rembg.
- Umbrales de color caseros: ya habían fallado 3 veces (comen claros legítimos / dejan parches) — no se insistió.

**La única excepción = la CERCA** (poste, tramo, roto, esquinero) → `global_lab`: rembg le deja opaco el crema ENCERRADO entre travesaños (hace saliency, no conectividad). Como la cerca es 100% madera (sin claros legítimos), quitar TODO el crema por distancia en espacio LAB es seguro y correcto — mata el hueco encerrado que rembg y el flood-fill no alcanzan. Verificado: los pastitos de la base (amarillo/oliva) se conservan.

**Pipeline** (`tools/prepare_assets.py`): campo `technique` por hoja en `SHEETS` (`rembg` | `global_lab`). Funciones `_rembg_cut()` (sesión u2net persistente) y `_lab_global_cut()` (LAB deltaE + feather + decontaminación vía `_finish`). `build_map()` regenera SOLO el mapa; flag nuevo `python tools/prepare_assets.py --map`. NO tocó personajes/enemigos/íconos (siguen igual).

**Dependencia nueva**: `rembg` (+ onnxruntime, scikit-image, pymatting; bajó numpy 2.5→2.4, sin efectos). El modelo u2net (~176MB) se cachea en `~/.u2net/`. Solo se necesita para REGENERAR arte, no para correr el juego.

**Criterio de aceptación**: `capturas_fase15/contact_sheet_mapa.png` — las 15 piezas del mapa sobre `#2a2a2a` a 2x con nombre de archivo. TODAS limpias, cero crema. Sin piezas dudosas (nada quedó para arreglo manual).

**Verificación in-game**: `arena_dif1_mediodia.png` y `arena_dif6_noche.png` (borde este: se ven cerca + molino + chiva + espantapájaros) + zooms `zoom_cerca/molino/animal(.png)` y `zoom_cerca_noche/molino_noche.png`. La prueba estricta (dif 6: cualquier crema BRILLARÍA sobre el fondo oscuro): sin halo. Arnés: SAVETEST/ENEMYTEST/WEAPONTEST/BOSSTEST OK.

**Modo de captura nuevo**: `GM_PX`/`GM_PY` reposicionan al jugador para encuadrar bordes/decoración.

**NO se avanzó más allá del mapa** — personajes, enemigos e íconos de items quedan para después de la aprobación de Lau (mirando la hoja de contactos).

## REPORTE FASE 13 (coherencia visual de la arena — sin arte nuevo)

Todo se resolvió con los assets que YA estaban + código. Infra compartida nueva: `scripts/fx/fx.gd` (sombra), `scripts/fx/actor_gfx.gd` (silueta), `scripts/fx/drop_gfx.gd` (drops), `scripts/map/yard_decor.gd` (decoración). Único asset generado: `assets/fx/shadow.png` (una elipse difusa por código — primitiva de render, no "arte").

**1. Jugador — silueta de granjero en código** (`actor_gfx.gd`, en `Player.tscn` como nodo `Gfx`): cuerpo redondeado + ala de sombrero dibujados con `draw_colored_polygon`. Técnica de contorno: se dibujan las primitivas DILATADAS y oscuras primero (se fusionan en un contorno de tinta) y el relleno encima (sin líneas internas). Color por personaje (campo `color` nuevo en `characters.json`, 13 colores). Bamboleo procedural (el cuadrado no se animaba) + sombra de contacto. `body.color` (flash) → `_gfx.set_flash()`.

**2. Drops — formas en código** (`drop_gfx.gd`): moneda dorada (aro oscuro + oro + rim + glint), rombo XP **VERDE** (era azul) con contorno, y un corazón LISTO por si suman drops de vida (no se spawnea: sería contenido). Sombra chica + hover/pulse barato (sin redraw por frame — hay muchos gems). Solo existen XP y GOLD como drops; no agregué el de vida (mecánica nueva).

**3. Piso — des-embarrado** (`map_art.gd` `_build_floor`): (a) modulate más claro/cálido (era muddy `0.62` → `0.86,0.78,0.60`) + **velo dorado** semitransparente encima que levanta los oscuros y baja el contraste; (b) rompí el tiling: 3 variantes `AtlasTexture` de zonas distintas de `piso.png` (sin archivos nuevos) + flip + rotación 90° por tile con hash de la celda; (c) el resultado es dorado, bajo contraste, no compite con enemigos/drops.

**4. Sombras de contacto** (`Fx.add_shadow`): elipse difusa compartida, escalada por entidad, bajo jugador, enemigos, jefes, estructuras y drops. Ancla los recortes al piso y mata el look pegatina. Los enemigos son POOLED → la sombra se crea una vez y se re-escala por activación (no se duplica).

**5. Arena no vacía**: la CERCA SÍ se dibuja — estaba fuera del viewport (cámara muestra ~1200px de mundo desde el centro; la cerca está a ±990, se ve al acercarse a los bordes; las capturas de centro la perdían). Verificado con `GM_NORTH` (se ve la cerca + el maizal al norte). Además `yard_decor.gd`: matas de pasto y piedritas dibujadas en código, esparcidas por el patio (sutiles, bajo contraste, sin colisión, no bloquean el movimiento).

**6. Contorno unificador**: los enemigos ya tenían el shader de contorno (Fase 11) — se subió `ART_OUTLINE 1.0→1.5` para legibilidad nocturna. El jugador y los drops tienen contorno de tinta propio (dibujado). Los jefes pasaron de cuadrado plano a cuerpo REDONDO con anillo de contorno oscuro (matchea la colisión y unifica con los zombies). Verificado en dif 6.

**7. Halo en movimiento — verificado, sin cambios**: importación ya correcta — `fix_alpha_border=true` en TODOS los sprites del mundo (sangra el color del borde, neutraliza el fringe del filtro lineal) y el upscale del SubViewport de pixelado es NEAREST (`texture_filter=1`). Los sprites internos quedan en lineal a propósito (el look "pintado con toque pixelado leve" de la Fase 9; nearest los volvería pixel-art puro). Zoom sobre enemigos EN MOVIMIENTO en dif 6: sin halo. `premult_alpha` queda en OFF: activarlo exigiría reescribir el blend del shader de contorno (`actor_art.gdshader`) y `fix_alpha_border` ya resuelve el fringe.

**Arnés**: SAVETEST/ENEMYTEST/WEAPONTEST/BOSSTEST OK + **AUTOTEST VICTORY oleada 20** (kills 3737, nivel 14), 0 errores de script — la estética no tocó el gameplay.

**Capturas** (`capturas_fase13/`): `ANTES_dif1/6.png` y `DESPUES_dif1/6.png`. El antes: cuadrado azul, rombos planos, piso muddy sobre-tileado, sin sombras, vacío. El después: granjero con sombra, monedas/gemas con relieve y sombra, piso dorado con pasto y piedritas, enemigos y jefes anclados y con contorno.

**Deuda Fase 13**: los jefes/estructuras siguen siendo placeholders (redondeados + contorno, pero sin sprite propio — su arte no existe aún, como personajes/vestimenta). La silueta del jugador es la misma para los 13 personajes (cambia el color); cuando lleguen las hojas de personajes, se reemplaza por sprite. El corazón de vida está dibujado pero no se usa (no hay drop de vida).
- HALLAZGO Fase 9: el shader de pixelación HD-2D, la iluminación por dificultad y el pipeline de assets que la "Fase 6" daba por hechos NO estaban en el código — se construyeron en la Fase 9.
- HALLAZGO Fase 11: el "bamboleo procedural" de los ENEMIGOS que la Fase 6 (punto 8) daba por hecho tampoco existía — los zombies se deslizaban sin animación. Se hizo en la Fase 11 (el del jugador/animales sigue sin verificarse).
- HALLAZGO Fase 12: la categoría MODERNO que 5 armas usaban NO existía en categories.json (SINERGIAS.md agrupa las armas modernas en MILITAR) — era un tag muerto sin sinergia. Y la curva de rarezas NO escalaba con la ronda, solo con Suerte.

## REPORTE FASE 12 (correcciones del 3er playtesting)

**1. Items que no aparecen — chequeo de integridad nuevo** (`GameData.integrity_check()`, corre con `GM_INTEGRITY=1`): por cada arma/artefacto/item de datos verifica que sea ALCANZABLE en algún pool, tenga descripción propia, ícono (si corresponde), rareza válida y categorías existentes. Halló y arreglé: **la categoría `MODERNO` no existe** — la usaban m4a1, fusil_asalto, sig_p320, ak12, p90 como 2do tag muerto (sin escalón, sin sinergia). SINERGIAS.md pone las armas modernas en MILITAR, así que `MODERNO → MILITAR` (dedup) en weapons.json y ARMAS.md. Ahora sig_p320/p90 ganan MILITAR real; m4a1/ak12/fusil ya lo tenían. Otros hallazgos (no bugs): `horquilla` sale en tienda además de ser arma inicial del Granjero (intencional, es genérica); 27 sin ícono = los art gaps conocidos (10 armas de personaje + 17 items argentinos).

**2. "Todo azul" — era CONTRASTE, no lógica** (`shop.gd`): el color de rango/rareza SÍ se aplicaba, pero los tonos tierra (marrón Tierra, gris Plata/Común, dorado Oro/Legendario) se perdían en el papel crema del naipe; solo el azul (Raro) y el rojo (Rubí) resaltaban. Fixes: (a) `_card_color()` baja el brillo y sube la saturación preservando el matiz, con los neutros a gris oscuro legible — reemplaza al viejo `_ink_of`; (b) filete más grueso (4px); (c) **emblema de esquina para TODO**: número de rango en las armas, pip de rareza en artefactos/items (● común/raro/épico, ★ legendario), del color de la rareza. Ahora se distinguen los 6 rangos y las 4 rarezas de un vistazo (captura `tienda_rarezas.png`).

**3. Curva de rarezas — reescrita y en datos** (`run_config.json` → `rarity_curve`): antes dependía SOLO de la Suerte (leg 2%+luck, epic 5%+luck, rare 25%+luck) sin mirar la ronda → legendarios en ronda 7. Ahora escala con la RONDA: `chance% = max(0, prog - wave_start) * wave_slope + base + luck*luck_mult` (prog 0..1 de ronda 1 a total_waves). Curva nueva (artefactos, por roll):
  - Ronda 7 base: **legendario 0%**, épico 1.6%, raro 15%, común 83%.
  - Ronda 7 build de Suerte (40): legendario 2.4%, épico 6.4% (los adelanta, como pide el diseño).
  - Legendario recién ~ronda 12 (0.3%), sube a 2.2% (r15) → 5.4% (r20).
  - **Máx 1 legendario OFRECIDO por run**: ya estaba (`GameState.legendary_offered`, reset en `reset_run()`) y quedó verificado — leg=0 una vez que apareció uno. Los items de stats no tienen tier legendario.

**4. Tooltip de tienda simplificado** (`shop.gd` `_category_lines`): fuera la línea de Fusión (se entiende jugando) y fuera el detalle de escalón/nivel; ahora por categoría: "Suma MILITAR (escalones 2/4/6)". Corto y claro.

**5. Feedback de compra** (`shop.gd` `_flash_categories`): al comprar, la(s) categoría(s) que subieron parpadean en VERDE en la barra + un "+1" flotante sube sobre ellas, sin necesidad de hover. La barra procesa en pausa (`process_mode=ALWAYS`), así que el tween corre.

**6. Popup de pickup de élite/jefe mejorado** (`hud.gd` + `clothing_drop.gd` + `boss_relic_drop.gd`): el popup ahora muestra foto (si el item tiene arte) + nombre + qué suma (stats + categorías). La reliquia de jefe usa el mismo popup rico (antes solo un mensaje central; se quitó la duplicación). La vestimenta sigue sin arte → sin foto, pero muestra stats/categorías.

**7. Halos blancos — alpha matting** (`tools/prepare_assets.py`): el halo era el BLEND item↔crema de los 2-3px del borde del JPG; erosionar se comía el sprite. Solución (la que pedía el prompt): DECONTAMINACIÓN de color — `_decontaminate()` extiende el color INTERIOR sobre 3 anillos del borde (edge-extend iterativo), así el borde nunca muestra el tinte crema. Alpha duro (estilo pixelado) pero limpio. Verificado con zoom sobre fondo oscuro (la Llorona pálida, peor caso, sin fringe en dif 6 noche).
  - **BUG de holes arreglado de paso**: el modo `holes` de la Fase 11 estaba SIEMPRE activo y punzaba claros legítimos (el glare de la lupa quedó como agujero de 1099px). No se puede distinguir un glare de un hueco de fondo por color (son el mismo crema). Solución: holes ahora es OPT-IN por item en el manifest (`"holes": [...]`). Solo lo usan los 5 con hueco REAL: neumático, carrito, esposas, silbato, ancla. El resto usa flood-fill seguro → el glare de la lupa (y todo claro interno) se conserva.
  - Se regeneraron TODOS los assets (mapa, enemigos, íconos) con el pipeline nuevo.

**Arnés**: SAVETEST/ENEMYTEST/WEAPONTEST/BOSSTEST OK + **AUTOTEST VICTORY oleada 20** (kills 3776, nivel 14) — dif 1 sigue ganable tras el rebalanceo de rarezas y el fix de MODERNO. `GM_INTEGRITY` limpio (solo el horquilla intencional + art gaps).

**Capturas** (`capturas_fase12/`): `tienda_rarezas.png` (6 rangos/4 rarezas + tooltip simple), `arena_dif6_noche.png` (sprites sin halo de noche), `sprites_sin_halo_holes.png` (lupa con glare intacto + rueda/esposas/silbato/ancla con hueco limpio).

**Modos de captura nuevos**: `GM_SHOPMIX` (tienda forzada con rangos/rarezas; +`GM_SHOPBUY` para el flash de compra), `GM_PICKUP` (popup de pickup), `GM_INTEGRITY`(+`GM_INTEGRITY_QUIT`).

**Deuda Fase 12**: sigue sin arte lo mismo que en Fase 11 (vestimenta 0/57, jefes 0/7, personajes 0/13, 17 items argentinos, 10 armas de personaje, cerveza sin subir). El feather de alpha se descartó a propósito (riesgo con features finas); si se ve dentado en zoom, es el estilo pixelado buscado.

## REPORTE FASE 11 (integración del arte restante)

**Cómo se recortó (lo importante)**: las hojas NO respetan el orden de `PROMPTS_CANVA.md`. Varias salieron con layout libre (`armas granja`: las herramientas en diagonal), con VARIANTES (2 tazas y 2 ceniceros en "items vicios B", 2 tractores en "granja B", 2 bolsas de semillas en "granja A") y con EXTRAS (la hamburguesa de vicios A repetida en vicios B). Mapear por posición habría metido el ícono equivocado en media docena de items. Por eso:
- `tools/segment.py`: detecta las piezas como componentes conexas y dibuja un overlay NUMERADO por hoja (`capturas_fase11/debug_segmentacion/*_seg.png`). Cada hoja se verificó MIRANDO ese overlay contra su lista del prompt.
- `data/art_manifest.json`: mapeo VERIFICADO pieza→id **en orden del detector** (no del prompt), con `"-"` para variantes/extras descartados y `regions` para lo que el detector no separa. Cada decisión rara está comentada en el propio manifest.
- `tools/prepare_assets.py` → `extract_from_manifest()`: recorta con la MÁSCARA de cada componente, no con la caja. En las hojas diagonales las cajas se pisan (la hoz cae dentro de la caja de la horquilla) y un recorte por caja arrastra al vecino.
- Fondo: modo `holes` nuevo — el flood-fill desde los bordes no alcanza los huecos ENCERRADOS (el agujero del neumático, la rejilla del carrito, los aros de las esposas, el enrejado del molino) y quedaban tapados de crema; el modo `global` sí los mata pero se come los claros LEGÍTIMOS (glaseado de las donas, papel del mapa del tesoro, los dados, la cara del reloj). El criterio nuevo mata un hueco solo si es casi exactamente el crema del fondo Y es PLANO (sin textura). Verificado en `contact_artefacto.png`: los huecos limpios y los claros legítimos intactos.
- Verificación final a ojo: `tools/contact_sheet.py` arma una lámina de TODOS los recortes sobre un damero (`contact_artefacto/arma/enemigo.png`).

**Casos concretos** (todos anotados en el manifest):
- "items ciencia A": el microchip duplicado pegado al dron **ya no está** — Lau regeneró la hoja, hay un solo chip limpio. El aviso de la Fase 10 quedó viejo.
- "items ley B": la sirena y la radio SE TOCAN (el resplandor de la sirena llega a la antena) — no hay dilatación que las separe, van por `regions` a medida.
- "items fortuna B": la galleta de la fortuna está PARTIDA en dos mitades (2 componentes) → una región `mode:"all"` las une.
- "enemigos avanzados": la Llorona traía dibujada una sombra ovalada del piso; con `dilate:5` se le pegaba al sprite. Va con `dilate:2` para que la sombra quede suelta y se descarte (flota, y el juego le pone su propia sombra).
- **A CONFIRMAR por Lau**: el frasco con tapa de tela de "items vicios B" lo mapeé a `licor_casero`, pero podría ser `dulce_leche`. Es UNA línea del manifest si está mal.

**Armas de la Fase 10 re-recortadas**: el recorte viejo por cajas arrastraba pedazos del arma vecina (se veían restos sueltos en barrett, mariposa, minas, p90, sierra_electrica). Las 6 hojas viejas se pasaron al manifest y ahora TODO (armas, artefactos, enemigos) sale del mismo pipeline por máscara. Se borró `data/weapon_icons_manifest.json` (lo reemplaza `art_manifest.json`) y el camino viejo `extract_weapons()`.

**Enemigos in-game** (`enemy.gd` + `Enemy.tscn` + `assets/shaders/actor_art.gdshader`): sprite real escalado a la caja de colisión (`ART_OVERSIZE 2.1` — el hitbox NO cambió, así que el balance queda igual), con contorno oscuro para la legibilidad (dif 5-6 verificado en captura). Todo lo que antes se hacía con `body.color` (tierra al emerger, color de élite, flash blanco al golpe) pasa por `_set_tint`/`_set_flash`, que le escriben al Polygon2D o al shader según haya arte o no — sin arte el juego sigue igual que antes. El élite tiñe apenas (`ELITE_TINT 0.45`), si no tapaba el dibujo.
- **BUG evitado**: el ShaderMaterial es sub-recurso de la escena → los 200 enemigos del pool COMPARTÍAN un material y el flash de uno blanqueaba a toda la horda. `resource_local_to_scene = true` + test que lo comprueba.
- **Bamboleo procedural** (no existía, ver HALLAZGO): rotación + squash & stretch + inclinación + espejado según hacia dónde camina, medido del desplazamiento REAL del frame (sirve para todos los comportamientos sin tocar ninguno). Knobs: consts `BOB_*`/`LEAN_ANGLE` en `enemy.gd`. El Colectivo fantasma no bambolea (es un bondi), solo se espeja.

**Íconos en la UI**: `GameData.artifact_icon/enemy_sprite/item_icon/collection_icon` con fallback a null y CACHE (incluso de los fallos). Carta de tienda (la rama de artefactos nunca seteaba el ícono), ficha de colección (armas + artefactos + enemigos; la vestimenta sigue con "?") y panel Tab con miniaturas `[img]` al lado de cada nombre (la vestimenta muestra un ▢ gris para no desalinear la fila).

**Carta de tienda → naipe** (`shop.gd`): fondo con el papel de Lau (`assets/ui/carta_naipe.png`, recorte de "boceto de carta para la tienda 1.jpg" al aspecto final 176x260 ≈ el naipe español real), filete del color del rango, ícono del item de figura central y el NÚMERO DE RANGO en las esquinas (arriba-izq y abajo-der invertido) pintado del color del rango, dentro de los recuadros impresos del papel. Los artefactos/items no llevan número (tienen rareza, no rango). Texto pasado a TINTA oscura (`_ink_of` oscurece los colores claros: el gris "Común"/"Plata" desaparecía sobre el crema). Sin animación de entrada (sigue anotada para el polish final).

**Arnés**: SAVETEST OK (persistencia + recuperación de corrupción), ENEMYTEST OK, WEAPONTEST OK, BOSSTEST OK, **AUTOTEST VICTORY oleada 20** (kills 3876, nivel 14) — dif 1 sigue ganable, sin cambios de balance en esta fase.

**Capturas** (`capturas_fase11/`): `arena_zombies_dif1.png`, `arena_zombies_dif6_noche.png` (legibilidad de noche), `tienda_naipe.png`, `ficha_codice_enemigo.png`, `tab_miniaturas.png`, + `debug_segmentacion/` (overlays por hoja y contact sheets).

**Modos de captura nuevos**: `GM_BUILD` (panel Tab con build cargado) y `GM_CODEX` (+`GM_CODEX_ALL` para descubrir todo, `GM_CODEX_SCROLL` para la sección).

**QUÉ QUEDÓ SIN ARTE** (exacto — sale de `python tools/art_report.py`):
- **Enemigos 12/12** ✅ · **Artefactos 97/114** · **Armas 51/61** · **Vestimenta 0/57** · **Jefes 0/7** · **Personajes 0/13**
- **Artefactos (17)** = los items argentinos que esperan las fotos de Lau: `asado_domingo, mate, termo, choripan, parrilla, cerveza, rape_abuelo, fernet, alfajor, dulce_leche, facturas, sube, sifon, quiniela, baraja_truco, noquis, amuleto_gauchito`. OJO: `PROMPTS_CANVA.md` dice que **la cerveza ya tiene ícono hecho en Canva** pero nunca se subió al repo — es el más fácil de cerrar. (`licor_casero` SÍ quedó con arte, ver "a confirmar" arriba.)
- **Armas (10)**: `pistola_reglamentaria, gomera, pistola_laser, sarten, cuernos, botella_rota, fusil_asalto, bongo, escopeta_abuelo, cuchilla_carnicero`. Son casi todas armas de PERSONAJE (no salen en tienda) + 4 sueltas. Falta una hoja: pistola reglamentaria, fusil de asalto, escopeta recortada, cuchilla de carnicero, sartén, gomera, botella rota, bongó, cuernos, pistola láser de laboratorio.
- **Vestimenta (57)**: ninguna hoja generada todavía (13 conjuntos de personaje + drops + genéricas).
- **Jefes (7)**: `chancho, capataz, vaca_gigante, espantapajaros_vivo, novia_silo, cosechadora, patron` — siguen con placeholder in-game.
- **Personajes (13)**: los 13 jugables + sus lugares en la casa.
- Sobrantes de las hojas SIN item en el juego (no son deuda): boleadoras, rebenque, martillo, y las variantes descartadas.
- BUG CRÍTICO Fase 10 arreglado: el save se perdía por escritura no-atómica (ver REPORTE FASE 10).
- PENDIENTE DE CALIBRAR JUGANDO (Lau): `boss_hp_mult` (objetivo 45-60s el jefe de r8), feel del spawn continuo, `xp_mult`/`gold_mult`.
- NOTA: el "+1 Peligro" del Velo de la Novia quedó como flavor — la stat Peligro de `ESTADISTICAS.md` no está implementada. Decidir a futuro: implementarla (con eventos/apuestas que la usen) o cambiarle el costo al Velo.
- Después de la 9: Fase 10 polish final (mesa de truco animada, música, hojas de personajes/íconos cuando se generen, build para compartir).

## REPORTE FASE 10 (2do playtesting + íconos de armas)

**BUG del save (raíz + fix)**: `save_game()` truncaba el archivo sin atomicidad ni backup; una escritura interrumpida (cierre/crash a mitad del guardado de fin de ronda) dejaba el JSON vacío → el siguiente `load_game()` caía a `default_data()` y el próximo guardado pisaba todo. Fix en `SaveManager.gd`: escritura ATÓMICA (`.tmp` → verify → rename), backup `.bak`, recuperación desde `.bak` si el principal está corrupto, y guardado al cerrar la ventana (`NOTIFICATION_WM_CLOSE_REQUEST`). Test nuevo `GM_SAVETEST` (persistencia + recuperación de corrupción) en el arnés.

**Cámara/mapa**: mapa vuelto al tamaño pre-Fase9 (consts ARENA restauradas ×1.25). Cámara ahora SIGUE al jugador con suavizado (`Camera2D` de vuelta en el Player, `position_smoothing`); zoom por `arena._fit_camera` para mostrar `VISIBLE_WIDTH≈1200` de mundo (compensa `pixel_shrink`). Casa al NORTE, fuera de vista desde el centro y MÁS grande (scale 0.62); banda de trigo/maíz alto al norte; animales ESTÁTICOS. Piso ahora TILEADO (map_art `_build_floor`). Obstáculos del patio: siguen fuera (MAPA.md).

**Recorte sin bordes blancos** (`prepare_assets.py`): umbral de crema más agresivo (flood tol 42), erosión 2px del borde y despill (edge-extend del color interior). Regenerados los 16 assets del mapa. 

**Íconos de armas** (`prepare_assets.py` `extract_weapons` + `data/weapon_icons_manifest.json`): 6 hojas en `referencias/` recortadas por grilla/cajas (mapeo VERIFICADO mirando cada imagen) → 32 `assets/iconos/arma_<id>.png` (antiguas, modernas, explosivos, cuchillos, herramientas, melee antiguas). `GameData.weapon_icon(id)` con fallback; se muestran en las cartas de tienda y fichas de colección. Faltan hojas: granja, ciencia, vicios → placeholder.

**Balance 2do pase** (`run_config.json`): `spawn_rate_mult 1.35` (+35% densidad), `enemy_damage_mult 1.15`, `boss_damage_mult 1.25`, `boss_speed_mult 1.15`, `xp_mult 0.55→0.5` y `gold_mult 0.6→0.54` (-10%). Run automática: **VICTORY oleada 20** → dif 1 sigue ganable (con build fuerte; el feel real lo valida Lau).

**Tienda — tooltips de verdad + tipo + Enfermedad**: los tooltips nativos de Control NO andaban en la tienda porque el árbol está PAUSADO (su timer de delay no avanza). Reemplazados por un PANEL DE DETALLE que se llena al hover (event-driven, funciona en pausa): muestra rasgo del arma, tipo, stats, y categorías con detalle de escalones. La barra de categorías bajo la tienda también actualiza el detalle al hover. El "· Cobre" de la carta ahora es TIPO + Daño (el rango lo da el color/borde). Marca de ENFERMEDAD: ☠ en verde enfermizo en la carta + línea verde en el detalle.

**Feedback**: números VERDES "+N" de curación sobre el jugador (`player_healed`, mismo tope que los rojos). Mini-popup "¡Agarraste: X!" con ícono al levantar un drop de élite (`pickup_notice` → HUD).

**Capturas**: `capturas_fase10/` (arena cámara-sigue, arena norte con casa/trigo, tienda con detalle). Arnés: SAVETEST/ENEMYTEST/WEAPONTEST/BOSSTEST OK + AUTOTEST VICTORY.

**Deuda Fase 10**: íconos de vestimenta/artefactos/enemigos y hojas de armas faltantes (granja/ciencia/vicios) siguen placeholder; el mapeo facón→cuchillo_turro y martillo/boleadoras/rebenque sin arma se saltearon.
→ **CERRADA en la Fase 11** salvo la vestimenta: artefactos (97/114), enemigos (12/12) y las hojas granja/ciencia/vicios ya están integrados. Los recortes de armas de esta fase se REHICIERON en la 11 (los viejos arrastraban pedazos del arma vecina).

## REPORTE FASE 9 (integración del arte del mapa)

**Pipeline** (`tools/prepare_assets.py`, requiere Pillow+numpy+scipy): recorta cada hoja de `referencias/` (grilla o cajas a medida en `SHEETS`), quita el fondo crema (flood-fill desde bordes por defecto —protege zonas claras internas como la lana de oveja—; modo `global` para la cerca, que no tiene claros legítimos y así limpia los huecos entre travesaños), crop al contenido y guarda PNGs RGBA en `assets/sprites/mapa/` con convención `tipo_nombre.png`. 16 piezas (piso, 4 valla, 4 animales, 6 fondo, casa). REUSO para personajes/íconos: agregar entrada nueva a `SHEETS`.

**Integración** (`scripts/map/map_art.gd`, nodo `MapArt` en `Arena.tscn`, todo procedural): piso cubriente modulado bajo (`FLOOR_MODULATE 0.62`) para legibilidad; cerca perimetral con tramos sanos + rotos (~1 de 5) + esquineros, lados verticales rotados 90°; decoración fuera de la cerca (árbol/arbusto/maíz/silo/molino/espantapájaros); animales (vaca/oveja/chiva/gallina) con bamboleo + huida barata si hay horda cerca (no hay animales en dif≥4, "noche eterna"); casa al horizonte (arriba-izq) con humo de chimenea (CPUParticles2D) y resplandor cálido en ventanas.

**Cámara**: fija centrada (`Camera2D` en Arena, no sigue al jugador) con zoom-out para ver TODO el patio de un vistazo (MAPA.md). El zoom se calcula en `arena._fit_camera` como `BASE_ZOOM(0.56)/pixel_shrink`. Se quitó la Camera2D del Player. Se quitaron los obstáculos del patio (MAPA.md pedía patio limpio).

**Shader HD-2D** (`Main.tscn`: `World` SubViewportContainer → SubViewport → Arena): el mundo se renderiza a resolución interna reducida con filtro nearest y se escala; la UI queda fuera, siempre nítida. Knob `pixel_shrink` en `run_config.json` (1 = sin pixelar/crisp, 2 = por defecto, "toque pixelado" HD-2D). Se aplica en `main._ready`.

**Iluminación por dificultad** (`arena.gd` const `LIGHTING` + `CanvasModulate` "Lighting" en Arena): mediodía(1) → media tarde(2) → atardecer dorado(3) → crepúsculo azul(4) → anochecer(5) → noche pura(6). Solo tiñe la capa del mundo; la UI no. Verificado en capturas dif1/3/6.

**Capturas**: `capturas_fase9/arena_dif1_mediodia.png`, `_dif3_atardecer.png`, `_dif6_noche.png`. Harness de captura: `GM_SHOT=<path> GM_DIFF=<n>` bootea la arena, deja spawnear la horda, tira drops y guarda un PNG (en ventana, no headless).

**Pendiente/deuda Fase 9**: aspas del molino estáticas (rotarlas necesita el rotor como sprite aparte); en dif6 los drops/fuego no "brillan" sobre la oscuridad (falta un sistema de Light2D/aditivo para los resplandores); `pixel_shrink` no es ajustable en vivo desde Opciones todavía (se lee al bootear); personajes/enemigos/íconos siguen placeholder (sus hojas no se generaron aún).

## REPORTE FASE 8 (valores nuevos y dónde ajustarlos)

Todos los knobs de balance viven en `data/run_config.json` salvo donde se indique.

**Balance global**
- `weapon_damage_mult: 0.8` (armas -20%) → aplicado en `weapon.gd` `_roll_damage`.
- `enemy_hp_mult: 1.2` (enemigos +20%) → `enemy.gd` `activate`.
- `boss_hp_mult: 5.0` (jefes ×5 sobre su `hp` base de `bosses.json`) → `boss.gd` `setup`. El Chancho pasa de 700 a 3500 HP (dif 1); un élite a ronda 8 ronda los ~340 HP → el jefe es ~10× un élite. **Este es EL knob para calibrar el "45-60s": subir/bajar `boss_hp_mult`.**
- `boss_wave_duration: 75` → la ronda de jefe dura 75s (hay que darle tiempo a matarlo).

**Enfermedad** (`player.gd` `_illness_tick`): `illness_drain_per_point: 0.25`, `illness_drain_cap: 4.0`, `illness_soft_points: 3`, `illness_floor_frac: 0.10`. Con ≤3 puntos no baja del 10% del HP máx. El Vagabundo invierte la misma escala (cura).

**Spawn continuo** (`wave_manager.gd`): `_to_spawn=999999` (nunca se agota). Consts `TAPER_SECONDS=7.0` y `TAPER_INTERVAL_MULT=4.0` (los últimos 7s el intervalo se estira ×1→×4). Ronda maldita: intervalo ×0.5.
- Compensación por más enemigos: `xp_mult: 0.55`, `gold_mult: 0.6` → `arena.gd` `_on_enemy_died` con acarreo fraccional (para no perder los valores chicos de 1).

**Vender/combinar**: `weapon_sell_frac: 0.5` (vender recupera 50% del precio del rango) → `player.gd` `sell_weapon_at`. Fusión MANUAL (se sacó la auto-fusión de armas).

**Mapa -20%**: consts de arena escaladas ×0.8 — `wave_manager ARENA(736,400)`, `player ARENA_HALF(768,432)`, `boss/structure ARENA(752,416)`, y `Arena.tscn` (Ground/Fence/escenografía).

**Pool de level-ups** (`data/level_upgrades.json`) — completo, con peso:
| id | nombre | efecto | peso |
|---|---|---|---|
| dmg | Adrenalina | +4% daño | 10 |
| atkspd | Manos rápidas | +5% vel. ataque | 10 |
| hp | Vitalidad | +6 HP máx | 10 |
| speed | Piernas ágiles | +3% velocidad | 9 |
| ranged | Puntería | +3 daño a distancia | 8 |
| crit | Ojo agudo | +3% crítico (chance) | 7 |
| regen | Descanso | +0.4 regen | 7 |
| armor | Piel dura | +3 armadura | 7 |
| **critdmg** | **Golpe brutal** | **+5 daño crítico (era +12)** | 6 |
| magnet | Imán | +10% imán | 6 |
| xp | Aprendizaje | +6% XP | 6 |
| range | Largo alcance | +6% rango | 6 |
| dodge | Reflejos | +4% esquiva | 6 |
| luck | Trébol | +6% suerte | 5 |
| harvest | Buena cosecha | +2 cosecha | 5 |
| lifesteal | Sanguijuela | +4% robo de vida | 4 |
Las únicas de crítico son `crit` (+3% chance) y `critdmg` (+5, nerfeado de 12). Ninguna >+5%.

**Drops (respuesta a la pregunta del punto 10)**: son ROLLS SEPARADOS E INDEPENDIENTES, no un roll conjunto:
- XP: determinístico (cada enemigo suelta su `xp_value` como gema), escalado por `xp_mult` con acarreo fraccional en `arena.gd`.
- Oro: determinístico (`gold_value` → moneda), escalado por `gold_mult` (global) + mults de ronda/evento/apuesta en `wave_manager._mods`.
- Vestimenta: roll PROBABILÍSTICO, solo al morir un ÉLITE (`arena._on_elite_died`): `ELITE_DROP_BASE 0.30 + luck*0.006 + bonus meta + Silbato 0.5`.
- Reliquia de jefe: drop GARANTIZADO al matar al jefe, única por run (`data/boss_relics.json`).

**Reliquias de jefe** (`data/boss_relics.json`, 7): Jamón (Chancho), Silbato (Capataz), Cencerro Colosal (Vaca), Sombrero (Espantapájaros), Velo (Novia), Bujía (Cosechadora), Reloj (Patrón). Efectos vía stats + `player_flags` (élites marcados/+loot, cuervos no roban, velo 1HP/ronda, +slot y reroll gratis) + `grant_structure`.

**Descripciones/colección** (`data/descriptions.json`, 251 items) con humor rural. Tooltips por hover en tienda, panel de build (Tab) y fichas de colección.

## PROMPT FASE 7 (listo para copiar y mandar — EN SESIÓN NUEVA de Code)

---

SESIÓN NUEVA — contexto: venís de completar las Fases 1-6 de este proyecto en sesiones anteriores. TODO lo que necesitás está descargado en archivos, nada depende de conversaciones viejas: los documentos de diseño (.md) están en la raíz de esta carpeta, el proyecto Godot completo en `GranjaMuerta/`, las imágenes de referencia de arte en `referencias/`, y el estado de fases en `FASES_CODE.md`. Antes de arrancar: leé `FASES_CODE.md` y explorá la estructura del proyecto para reconstruir contexto.

Fase 7 — CONTENIDO COMPLETO: hasta ahora cada sistema tiene muestras; ahora se carga todo lo diseñado. Es la fase más larga de datos — andá por bloques, corré el arnés tras cada bloque, cero errores. Los docs son la fuente de verdad: `PERSONAJES.md`, `ARMAS.md`, `ARTEFACTOS.md`, `VESTIMENTA.md`, `ENEMIGOS.md`, `CASA.md`, `SINERGIAS.md`.

1. **Menú de ESC (pausa)**: pausa real del juego con 5 botones — Continuar, Opciones (el menú existente), Reiniciar run, Volver al menú (la casa), Cerrar el juego. Reiniciar, Volver al menú y Cerrar piden CONFIRMACIÓN ("¿Seguro? Vas a perder el progreso de esta run") antes de ejecutar. ESC de nuevo = continuar. Verificá que la pausa congela todo (spawns, timers, proyectiles, eventos) y que al reanudar no hay saltos.
2. **Los 13 personajes** con pasiva, arma inicial, conjunto propio, categorías afines/enemiga y desafío de desbloqueo real (contadores persistentes). Casos especiales a cuidar: Vaca (embestida, cencerros), Vagabundo (Enfermedad invertida, curación normal anulada), Hippie (armas de fuego bloqueadas, Vicios sin Enfermedad), Hijo (+2% daño por personaje desbloqueado), Turro (item gratis por tienda, precios +10%).
3. **Las 65 armas** de `ARMAS.md` con sus rasgos (el sistema de hooks ya existe — esto es mayormente datos + algún hook nuevo). Armas de personaje excluidas del pool de tienda.
4. **Los 114 artefactos** de `ARTEFACTOS.md` con rarezas, incluidas las 17 estructuras [E] y los items "cruce". Máx. 1 legendario por run en tienda.
5. **Vestimenta completa**: los 13 conjuntos de personaje + 5 de drop + piezas genéricas de relleno, con rangos y fusión. Drops de élite según Suerte.
6. **La casa completa**: los 9 sectores con todas sus mejoras y costos (curva creciente), respec al 80%, tope de poder meta ~+35%, personajes visibles en sus lugares al desbloquearse (placeholder), desbloqueos por sector (Mujer→Cocina, Abuelo→Biblioteca, Bruja→Altarcito, Turro→Sótano). El Sótano con las 4 Apuestas apilables.
7. **Bosses restantes**: El Capataz (r8), El Espantapájaros Viviente y La Novia del Silo (r14), El Patrón (r20) — pools rotativos completos.
8. **Eventos restantes**: Apagón y El camión de las gaseosas volcó.
9. **Sacar el modo sandbox del save**: desbloqueos reales desde cero (solo Granjero, dif 1). Agregá un flag de dev (variable de entorno) para desbloquear todo en pruebas.
10. Al terminar: arnés completo + una run real desde save nuevo (Granjero, dif 1, ganarla) y reporte con: qué quedó fuera, qué hooks nuevos hiciste, y una lista de los 10 valores que más miedo te dan para el balance.

---

## PROMPT FASE 6 (listo para copiar y mandar — actualizado 14/07 con bug de input, mapa chico sin obstáculos y animación procedural)

---

Fase 5.5 recibida. Fase 6 — pero ANTES, un bug crítico y un rework del mapa. Misma regla de calidad: un sistema a la vez, cero errores de consola, el arnés de tests completo debe pasar al final.

0. **BUG CRÍTICO PRIMERO — el jugador se mueve solo y no responde al control.** Lo más probable: quedó activo por defecto algún autopilot/modo sandbox del arnés de tests, o algo (¿el vacuum de gemas? ¿un tween?) está pisando la velocidad del jugador. Encontrá la causa raíz (no lo tapes), arreglalo, y asegurate de que los modos de test SOLO se activen por variable de entorno, nunca en ejecución normal. Verificá el control manual (teclado y, si está mapeado, joystick) antes de seguir con nada.

0.5. **Rework del mapa (decisión de diseño nueva — actualizá tu lectura de `MAPA.md`):**
   - **La arena entra casi entera en UNA pantalla**, con sus bordes visibles: la cerca alrededor del patio, el campo con animales y vegetación fuera, y la casa al costado con su humo. Cámara casi fija (seguimiento suave mínimo). Estilo Brotato: toda la batalla legible de un vistazo.
   - **Eliminá TODOS los obstáculos del patio** (tractor, fardos, pozo): el interior de la arena queda limpio para el kiting. Esos elementos pasan a ser decoración fuera de la cerca.
   - Reajustá spawns, anillo de exclusión y posiciones de boss al tamaño nuevo. Corré el arnés completo después del cambio (la densidad de horda en arena chica cambia todo — reportá si alguna ronda se vuelve imposible físicamente por espacio).

1. **Shader global de pixelación (look HD-2D)**: renderizá el juego a resolución interna reducida vía SubViewport con filtrado nearest (o shader pixelate equivalente). Parámetro de tamaño de píxel EN DATOS y ajustable en vivo desde opciones, para calibrarlo contra nuestras referencias (arte pintado con toque pixelado leve, NO pixel art puro). La UI (tienda, HUD, menús) queda FUERA del shader: nítida siempre.
2. **Pipeline de assets**: carpeta `assets/iconos/` con convención `tipo_nombre.png` (ej.: `arma_horquilla.png`, `artefacto_mate.png`). Los Resources/JSON de items ganan campo `icon`; si el archivo no existe, fallback automático al placeholder sin errores. Ídem sprites (`assets/sprites/`). Objetivo: enchufar arte nuevo sin tocar código.
3. **UI de tienda — cartas de NAIPE ESPAÑOL**: leé la sección "LA TIENDA = LA MESA DE TRUCO" de `ESTILO.md`. Cada slot es un naipe: papel crema desgastado, marco negro fino, ícono del item como figura central, chips de categoría, precio, y el RANGO como número de esquina (1-6, arriba-izquierda y abajo-derecha invertido) PINTADO del color de su rango: 1 marrón tierra, 2 naranja cobre, 3 gris plata, 4 amarillo oro, 5 verde esmeralda, 6 rojo rubí (borde con filete sutil del mismo color). Estructura con placeholder gráfico por ahora. La animación de entrada a la tienda (mesa, reparto de cartas, mercader que se ríe, sonidos de bolsas y cadenas) queda ANOTADA para el polish final — NO la hagas ahora. El panel de build (Tab) usa las mismas cartas en chico.
4. **Iluminación/hora por dificultad** (deuda de Fase 5): tabla de `MAPA.md` — mediodía (dif 1) a noche pura (dif 6), con CanvasModulate/overlay por dificultad. En dif 5-6 visibilidad reducida real (oscuridad + luz alrededor del jugador y fuentes: drops, fuego, láser, ventanas de la casa).
5. **Game feel pass**: hit-stop breve (2-3 frames) en críticos y kills de élite, screen shake sutil escalado al daño (con tope), flash leve al level-up, números de daño con pop, partículas de sangre mejoradas con manchas persistentes (tope por performance, fade de las viejas).
6. **Audio placeholder**: sonidos CC0 para golpe, crítico, muerte de zombie, spawn de la tierra, compra, reroll, level-up, daño al jugador, inicio/fin de ronda. Bus de audio con volúmenes en opciones. Música para después.
7. **Menú de opciones**: volumen (master/SFX), tamaño de píxel del shader, toggle "menos sangre", pantalla completa.

8. **Animación procedural v1** (decisión: plan A de `ESTILO.md`, estilo Brotato — nada de frames dibujados): jugador y enemigos con bamboleo al caminar (rotación leve + squash & stretch) e inclinación hacia la dirección de movimiento; armas melee con arco visible al atacar; sacudida al recibir daño; muerte de enemigo = 2-3 pedazos del sprite volando con física simple + sangre (con pooling y tope). Parámetros (amplitud, velocidad del bamboleo) en datos para calibrar el feel.

Al terminar: captura o video corto de la tienda con naipes y del combate con shader + iluminación de dif 3 (atardecer), y qué valor de píxel quedó por defecto.

---

## PROMPT FASE 8 (balance + UX del primer playtesting de Lau — mandar en sesión nueva cuando la 7 esté aprobada)

---

SESIÓN NUEVA — leé `FASES_CODE.md` y explorá el proyecto para reconstruir contexto. Fase 8 — BALANCE Y UX, basada en el primer playtesting real. Regla de calidad de siempre: un punto a la vez, arnés completo al final.

1. **Balance global** (en datos): daño de TODAS las armas -20%, HP de TODOS los enemigos +20%. Bosses: MUCHA más vida — que un jugador nivel 8 con build decente tarde 45-60 segundos en matar al Chancho, no 6. Que se sienta la diferencia entre jefe y élite.
2. **Mapa más chico**: el jugador llegó a ronda 5 sin recibir un golpe. Achicá el patio ~20% (mantené todo en pantalla). Si sigue fácil después de probar, lo vemos con velocidad de spawn, no de zombies.
3. **La ronda de jefe NO termina al matarlo**: termina por TIEMPO, como todas. El jefe muerto dropea su ITEM DE JEFE — están diseñados en `ENEMIGOS.md` (sección "ITEMS DE JEFE"): 7 items únicos, calidad especial "Reliquia de jefe", drop garantizado, único por run.
4. **Tooltips en la tienda y el panel de build** (hover del mouse, sin click): sobre cada CATEGORÍA de un item (GRANJA, FORTUNA, etc.): 1 renglón (máx 2) diciendo qué bonus da, con nivel previo → nivel actual (flecha) y cuántos escalones faltan (ej.: "GRANJA 2/4 → +5% Cosecha ▸ próximo bonus con 4 items"). Sobre ARMAS y VESTIMENTA: lo mismo con el rango (Cobre → Plata) y cuántas fusiones más se pueden hacer con lo que hay en juego.
5. **Vender y fusionar manualmente**: panel debajo de la tienda con tus armas: botón VENDER (recuperás % del precio según rango) y COMBINAR (2 iguales del mismo rango → 1 del rango siguiente, elegís vos cuándo). Que cambiar de build a mitad de run sea viable.
6. **Estructuras [E] repartidas por el mapa**: al comprarlas/al inicio de ronda aparecen distribuidas por TODO el patio (no apiladas), con animación de aparición (surgen de la tierra con polvo, como los zombies pero amistoso).
7. **Enfermedad — nueva escala** (mató al jugador demasiado rápido): en vez de 1 HP/seg por punto, cada punto drena 0.25 HP/seg con TOPE de 4 HP/seg total (valores en datos). Además: la Enfermedad no puede bajarte del 10% de tu HP máx por sí sola durante los primeros 3 puntos acumulados — que sea una presión creciente, no una ejecución. El Vagabundo invierte la escala nueva igual que antes.
8. **Porro**: cambiar a calidad RARO (azul).
9. **Colección con fichas**: cada arma, artefacto, vestimenta y enemigo tiene descripción de máx. 3 renglones + espacio reservado para su imagen (placeholder hasta que llegue el arte). La descripción SOLO aparece al pasar el mouse por encima (hover, sin click). Para el texto: usá el perfil/efecto de los .md como base y dale una vuelta de humor rural argentino, tono socarrón del juego. Ejemplos del tono: Escoba → "Barre zombies. Técnicamente los golpea, pero el efecto es el mismo. El arma menos respetada de la granja."; Caminante → "El clásico. Lento, tonto y siempre acompañado. Nadie sabe de qué murió la primera vez."; Mate → "Cura, despierta y da razones para seguir. La bombilla no se comparte ni en el apocalipsis." — TODO item sin descripción: INVENTALE una siguiendo ese tono. Ninguno queda vacío.
10. **Spawn continuo — los zombies NUNCA se agotan**: hoy la ronda se queda sin enemigos antes del timer. La horda spawnea sin parar toda la ronda; SOLO en los últimos 7 segundos la frecuencia baja gradualmente (para no terminar con multitud viva). Como habrá más enemigos por ronda, compensá bajando la ganancia de XP y oro por enemigo (valores en datos). PREGUNTA a responder en tu reporte: ¿cómo estás resolviendo las probabilidades de drop — un roll conjunto por enemigo o rolls separados para XP/oro/vestimenta? Explicalo y decí dónde se ajusta cada una.
11. **Level-ups — auditoría y nerf**: el daño crítico de las mejoras de nivel está muy alto. Reportá el pool COMPLETO de mejoras de level-up: cada opción, su valor exacto y su peso de aparición. Nerfeá las de daño crítico (que ninguna opción individual supere ~+5%) y dejá todo el pool en datos balanceables.
12. **Daño recibido visible**: número flotante ROJO sobre el jugador por cada golpe recibido Y por cada tick de Enfermedad/veneno, mostrando cuánto te sacó. Con tope de números simultáneos para legibilidad.
13. **Tooltips en TODO el panel de build (Tab)**: hover sobre CUALQUIER cosa muestra su descripción — cada estadística (qué hace, ej. "Cosecha: oro pasivo al final de cada ronda"), cada arma, artefacto, pieza de vestimenta y categoría. Nada sin explicar.
14. **Claridad del sistema de categorías en la UI** (confundió al jugador tanto en el panel Tab como en la barra bajo la tienda — "Granja 6 MAX", "Antiguo 3 →4"): esa info está bien PERO no se explica sola. Arreglo en dos partes: (a) tooltip al hover sobre cada categoría de la barra: "ANTIGUO: 3 items equipados. Con 4 activás: +X% daño crítico" — el bonus CONCRETO del próximo escalón; (b) cuando comprar el item que estás mirando activaría un escalón, resaltá la categoría en la barra (brillo/animación sutil) — que la tienda te muestre la jugada. Además, primera vez que se activa un escalón en una run: mini-popup de 2 seg "¡GRANJA nivel 2! +5% Cosecha" para enseñar el sistema jugando.
15. Al terminar: arnés completo + reportá los valores nuevos de balance y dónde ajustarlos, el pool de level-ups (punto 11) y el funcionamiento de drops (punto 10).

---

## PROMPT FASE 9 (integración del arte del mapa — mandar en sesión nueva)

---

SESIÓN NUEVA — leé `FASES_CODE.md` y explorá el proyecto para reconstruir contexto. Fase 9 — INTEGRACIÓN DEL ARTE DEL MAPA. En `referencias/` están las imágenes fuente generadas con IA: `piso.png` (textura de pasto tileable), `valla.png` (hoja con poste, tramo, tramo roto y esquinero), `animales.png` (vaca, oveja, gallina, chiva), `cosas del fondo.png` (árbol, arbusto, maíz, molino, silo, espantapájaros) y `CASA.jpeg` (la casa del horizonte). Personajes, enemigos e íconos SIGUEN placeholder — sus hojas aún no se generaron.

1. **Pipeline de preparación de assets**: script reutilizable en el repo (ej. `tools/prepare_assets.py`) que: recorte cada hoja en piezas individuales, elimine el fondo crema (rembg o chroma por color con tolerancia), haga crop al bounding box y guarde PNGs transparentes en `assets/sprites/mapa/` con la convención de nombres del pipeline de Fase 6. Documentalo — se va a reusar con las hojas de personajes e íconos que vienen.
2. **Integración del patio**: piso tileable en la arena (si se notan costuras, rotación/offset aleatorio por tile o blending); cerca perimetral armada con los segmentos (mezclá tramos sanos, rotos y esquineros para que se vea orgánica); decoración FUERA de la cerca: árboles, maíz, arbustos, silo, espantapájaros, molino (aspas rotando lento); animales pastando con bamboleo sutil (la huida ante hordas de `MAPA.md` si es barata, si no anotala); la CASA a un costado del horizonte con ventanas iluminadas y humo de chimenea (partículas).
3. **Legibilidad ante todo**: el arte no puede romper la lectura del combate. El piso va en bajo contraste (si compite con enemigos/drops, bajale saturación con un modulate). Los placeholders de enemigos deben leerse perfecto encima. Reportá cualquier cosa que compita visualmente.
4. **Calibración del shader HD-2D**: con arte real puesto, ajustá el tamaño de píxel hasta lograr "pintado con toque pixelado leve" (referencia oficial en `ESTILO.md`). Que quede el valor por defecto calibrado.
5. **Iluminación sobre arte real**: verificá los tintes por dificultad (mediodía → noche pura) sobre las texturas nuevas; ajustá si algún tinte rompe la paleta.
6. Al terminar: arnés completo verde + CAPTURAS de la arena en dif 1 (mediodía), dif 3 (atardecer) y dif 6 (noche) con el arte integrado.

---

## PROMPT FASE 10 (segundo playtesting + integración de íconos — mandar en sesión nueva)

---

SESIÓN NUEVA — leé `FASES_CODE.md` y explorá el proyecto. Fase 10 — corrección del segundo playtesting + integración de íconos de armas. Un punto a la vez, arnés al final.

0. **BUG CRÍTICO — EL GUARDADO SE PIERDE ENTRE SESIONES**: el jugador desbloqueó un personaje e hizo compras en la casa; al volver al día siguiente no había nada. Encontrá la causa raíz (¿se guarda en user://? ¿el flag de dev pisa el save? ¿versión de formato?), arreglala, y agregá al arnés un test de persistencia: guardar → cerrar → reabrir → verificar que todo está.

1. **Rework de cámara y mapa** (releé `MAPA.md`, actualizado): volvé el mapa al tamaño PRE-Fase 9 (revertí el -20%). CÁMARA QUE SIGUE AL PERSONAJE con suavizado — ya no estática. La casa queda al norte fuera de vista (caminás hacia arriba para verla) y agrandala: se ve muy chica, tiene que imponer. Agregá campos de trigo altos tapando parte del fondo. Los animales del fondo ESTÁTICOS (sin moverse). Reajustá spawns/exclusión al tamaño nuevo.
2. **Recortes de sprites con bordes blancos** — se ven feos: mejorá el pipeline de recorte (`tools/prepare_assets.py`): umbral de alpha más agresivo + erosión de 1-2px del borde + despill del halo claro. Regenerá TODOS los assets del mapa con el pipeline corregido y compará.
3. **Integración COMPLETA del arte de items, armas y enemigos** (la parte grande de esta fase — en `referencias/` está casi todo):
   - **Hojas disponibles**: armas ("armas de fuego antiguas", "armas de fuego nuevas", "MELEE ANTIGUAS" = medievales+vikingas, "CUCHILLOS" = cuchillos+criollas, "HERRAMIENTAS", "armas explosivos", "armas ciencia" — pueden faltar armas granja y armas vicios: placeholder sin errores), **20 hojas de artefactos** ("items <categoria> A/B" — granja, vicios, ley, militar, antiguos, ciencia, pesado, preciso, chatarra, fortuna) y **2 de enemigos** ("zombies basicos", "enemigos avanzados").
   - **El orden de cada hoja está en `PROMPTS_CANVA.md`** (secciones "HOJAS DE ARMAS" y "HOJAS DE ARTEFACTOS": cada prompt lista los items numerados en el orden en que aparecen en la imagen, filas de izquierda a derecha). Armá un MANIFEST JSON por hoja (archivo → grilla → id de arma/artefacto/enemigo) y el pipeline recorta cada pieza (fondo crema fuera, sin bordes blancos) a `assets/iconos/arma_<id>.png`, `assets/iconos/artefacto_<id>.png`, `assets/sprites/enemigo_<id>.png`. VERIFICÁ los mapeos MIRANDO cada imagen contra su lista — algunas hojas pueden tener variaciones (ej.: un chip duplicado en items ciencia A: usá el chip limpio de abajo-izquierda e ignorá el duplicado pegado al dron).
   - **Cada imagen se usa en TRES lugares**: (a) la COLECCIÓN/códice — versión grande y detallada en la ficha de cada item/arma/enemigo (el espacio ya está reservado de Fase 8); (b) la TIENDA — el ícono como figura central de la carta naipe (hay un boceto de referencia de Lau: "boceto de carta para la tienda 1.jpg"); (c) el PANEL TAB en partida — cada arma, artefacto y pieza de vestimenta de tu build muestra su foto en miniatura junto al nombre.
   - **Enemigos**: el recorte de cada zombie reemplaza su placeholder in-game (escalado a su tamaño + shader, con el bamboleo procedural existente) Y va a su ficha del códice. Los items argentinos y la vestimenta siguen sin arte: placeholder.
4. **Balance — segundo pase** (todo en datos): spawn de enemigos +35%, drops -10% adicional, daño de enemigos +15%, daño de JEFES +25%, velocidad de jefes +15%. Contexto: el jugador llegó a ronda 18 sin sentirse en peligro nunca. Después de aplicar, corré la run automática y reportá si la dif 1 sigue siendo ganable.
5. **Tooltips de tienda — completos de verdad**: al hover sobre una carta de arma/item debe verse TODO: qué hace el arma (su rasgo), su tipo (melee/distancia/estructura), sus stats, y sus categorías con el detalle de escalones (cuántos tenés, qué da cada escalón, cuánto falta). La barra de categorías bajo la tienda TAMBIÉN con tooltip por categoría (esto se pidió en Fase 8 punto 14 y no está andando en la tienda — verificá por qué).
6. **Reemplazo del "-Cobre" a la derecha de las armas**: en vez del nombre del rango, mostrá tipo de arma (melee/distancia) + sus atributos principales, chico pero legible. El rango ya se comunica con el color/número de esquina del naipe.
7. **Marcar la ENFERMEDAD**: todo item que dé Enfermedad lleva un indicador visual inconfundible en su carta (ícono de calavera/biohazard chico + el stat en verde enfermizo en el tooltip). Que nadie compre Enfermedad sin saberlo.
8. **Feedback de curación**: números flotantes VERDES con "+" sobre el jugador por cada tick de curación (regeneración, robo de vida, comidas), igual que los rojos de daño. Mismo tope de simultáneos.
9. **Feedback de pickup de élite**: al agarrar un drop de élite (pieza de vestimenta, etc.) tiene que decirte QUÉ agarraste (mini-popup con nombre e ícono, 2 seg) — hoy solo se ve el efecto y no se entiende.
10. Al terminar: arnés completo (incluido el test de persistencia nuevo) + reporte de balance con la run automática + captura de la tienda con tooltips completos y de la arena con la cámara siguiendo al jugador.

---

## PROMPT FASE 11 (integración del arte restante — mandar en sesión nueva)

---

SESIÓN NUEVA — leé `FASES_CODE.md` y explorá el proyecto. Fase 11 — INTEGRACIÓN DEL ARTE RESTANTE: después de tu Fase 10, Lau subió MUCHO más arte a `referencias/`. Un punto a la vez, arnés al final (incluido GM_SAVETEST).

1. **Re-escaneá `referencias/`** — ahora están: **20 hojas de artefactos** ("items <categoria> A.jpg/B.jpg" para granja, vicios, ley, militar, antiguos, ciencia, pesado, preciso, chatarra, fortuna), **2 hojas de enemigos** ("zombies basicos.jpg", "enemigos avanzados.jpg"), y de armas: "armas ciencia.jpeg" ya está (¿y quizás granja/vicios — verificá). El ORDEN de cada hoja está en `PROMPTS_CANVA.md` (secciones "HOJAS DE ARMAS" y "HOJAS DE ARTEFACTOS": items numerados, filas de izquierda a derecha).
2. **Artefactos**: manifest por hoja → recorte → `assets/iconos/artefacto_<id>.png`. VERIFICÁ los mapeos MIRANDO cada imagen contra su lista del prompt. Caso conocido: en "items ciencia A" hay un microchip duplicado pegado al dron — usá el chip limpio de abajo-izquierda e ignorá el duplicado. Los íconos van a: carta de tienda, ficha de colección, y panel Tab.
3. **Enemigos**: recorte de los 12 zombies → `assets/sprites/enemigo_<id>.png`. Mapeo hoja básicos: 1 caminante, 2 corredor, 3 gordo, 4 gallina, 5 escupidor, 6 perro. Hoja avanzados: 1 hinchado, 2 chancho blindado, 3 enterrador, 4 cuervo, 5 llorona, 6 colectivo fantasma. Reemplazan sus placeholders IN-GAME (escalados a su tamaño de colisión + shader + bamboleo procedural existente) y van a su ficha del códice. Cuidá la legibilidad: si algún zombie se confunde con el fondo, ajustale contraste/outline.
4. **Panel Tab con fotos**: cada arma, artefacto y pieza de vestimenta del build muestra su miniatura junto al nombre (la vestimenta sigue placeholder — no tiene arte aún).
5. **Carta de tienda — acercala al naipe**: hay una referencia de Lau en `referencias/` ("boceto de carta para la tienda 1.jpg") + la foto de naipes reales ("9k.png") + la sección "LA TIENDA = LA MESA DE TRUCO" de `ESTILO.md`. Ajustá el marco, las esquinas con el número de rango y el papel crema al estilo naipe (sin la animación de entrada — sigue anotada para el final).
6. Al terminar: arnés completo + reporte de qué quedó SIN arte (lista exacta) + capturas de: la arena con zombies reales, la tienda naipe con íconos, una ficha del códice de enemigo, y el Tab con miniaturas.

---

## PROMPT FASE 12 (tercer playtesting: bugs de arte/tienda + rarezas — mandar en sesión nueva)

---

SESIÓN NUEVA — leé `FASES_CODE.md` y explorá el proyecto. Fase 12 — correcciones del tercer playtesting. Un punto a la vez, arnés completo al final.

0. **Confirmación pendiente de Fase 11**: el frasco con tapa de tela de "items vicios B" queda mapeado a `licor_casero` (confirmado por Lau).
1. **HAY ITEMS QUE NO APARECEN**: el jugador reporta items faltantes (en tienda/colección). Diagnosticá: ¿ids del manifest que no matchean con los datos? ¿íconos que fallan al cargar? ¿items sin rareza válida que el pool filtra? Hacé un chequeo automático al arrancar en modo dev: por cada item/arma de datos, verificar que existe en pools, tiene descripción y (si corresponde) ícono — log de faltantes. Arreglá lo que encuentres y reportá la lista.
2. **LAS CARTAS NO CAMBIAN DE COLOR — solo se ve azul**: bug de rareza/rango. Regla de diseño: los ARTEFACTOS colorean por RAREZA (común gris/blanco, raro azul, épico violeta, legendario dorado) y las ARMAS/VESTIMENTA por RANGO (Tierra marrón → Rubí rojo) en el número de esquina + filete. Revisá por qué todo sale azul y verificá con capturas de una tienda con mezcla de rarezas.
3. **RAREZAS ROTAS — legendarios abundantes en ronda 7 nivel 7**: audit completo de la curva de rarezas: (a) reportá la fórmula actual (pesos por rareza vs nivel/suerte); (b) recordá la regla de diseño: MÁXIMO 1 LEGENDARIO POR RUN en tienda — verificá que esté implementada y funcionando; (c) rebalanceá: a ronda 7 con suerte base, ver un épico debería ser raro y un legendario casi imposible; los legendarios son para rondas 15+ o builds de Suerte dedicadas. Valores en datos, reportá la curva nueva.
4. **Tooltip de tienda — simplificar**: SACÁ la parte de fusión del tooltip (se entiende sola jugando). En su lugar, la categoría en simple: "Suma PRECISO (escalones 2/4/6)" por cada categoría del item. Corto y claro.
5. **Feedback de compra**: al comprar un item, SIN necesidad de hover, tiene que verse qué categoría subió — la categoría en la barra se ilumina en VERDE con una animación breve (+1 flotante sobre ella). Que comprar se sienta.
6. **Pickup del suelo (élite/jefe) — mejorado**: el popup ahora muestra la FOTO del item + nombre + qué stats/categorías te suma. Breve pero completo.
7. **FONDOS BLANCOS EN SPRITES — todavía se ven rotos**: pasada definitiva al pipeline de recorte. Si el umbral+erosión no alcanza, implementá alpha matting real (decontaminación de color en el borde: los píxeles de borde toman el color del interior, no del fondo crema) y regenerá TODOS los assets (mapa, enemigos, íconos). Verificá con zoom en capturas sobre fondo oscuro (dif 6, noche) que no quede halo.
8. Si Lau subió `cerveza.png` u hojas nuevas a `referencias/`: integralas con el pipeline (una entrada de manifest cada una).
9. Al terminar: arnés + reporte de: items faltantes arreglados (lista), curva de rarezas nueva, y capturas de tienda con rarezas variadas + zoom de sprites sin halo en la noche.

---

## PROMPT FASE 13 (EMERGENCIA DE COHERENCIA VISUAL de la arena — mandar en sesión nueva)

---

SESIÓN NUEVA — leé `FASES_CODE.md`. Fase 13 — COHERENCIA VISUAL DE LA ARENA. Contexto: la tienda quedó excelente, pero la arena se ve "rota": mezcla de arte pintado con placeholders planos, piso barroso sobre-tileado, sin sombras, vacía. Esta fase es 100% estética del gameplay — nada de contenido nuevo. Un punto a la vez, capturas de antes/después por punto.

REGLA DE LA FASE: NO se agrega arte nuevo — todo se resuelve con los assets que YA están en el proyecto + código. El arte de personajes/drops llega en fases futuras.

1. **EL JUGADOR — placeholder digno** (lo más urgente): el cuadrado azul plano no puede seguir entre arte pintado. Reemplazalo por un placeholder CONSTRUIDO en código que respete el estilo: silueta simple de granjero (cuerpo redondeado + ala de sombrero) dibujada con polígonos/formas de Godot, con contorno oscuro grueso (como la tinta de los sprites), color de relleno cálido, el bamboleo procedural aplicado, y sombra elíptica. Debe leerse como "el personaje" y convivir con los zombies pintados sin gritar. Los 13 personajes: la misma silueta con tinte/color distintivo cada uno.
2. **DROPS — placeholder digno**: los rombos vectoriales planos se reemplazan por formas con el mismo tratamiento: círculo dorado con borde oscuro y brillito animado (oro), rombo pequeño verde con contorno (XP), corazón simple (vida) — todos con outline grueso estilo tinta, mini-sombra y parpadeo sutil. Chicos y legibles, que no compitan con los enemigos.
3. **EL PISO — desbarrar**: (a) aclaralo y saturalo hacia el dorado del concept (`referencias/` tiene el concept del mapa como guía de color) con un modulate global; (b) rompé el patrón de tiling: rotación/flip aleatorio por tile + 2-3 variantes de tile recortadas de zonas distintas de `piso.png`; (c) bajale el contraste interno para que enemigos y drops resalten (regla de MAPA.md: el piso nunca compite).
4. **SOMBRAS DE CONTACTO**: elipse oscura semitransparente bajo jugador, enemigos, bosses, drops y estructuras. Es EL truco que ancla los recortes al mundo y mata el look "pegatina". Barata: un sprite de elipse compartido, escalado al tamaño de cada entidad.
5. **LA ARENA NO PUEDE VERSE VACÍA**: verificá que la CERCA perimetral se vea jugando (en las capturas actuales no aparece — ¿está fuera del viewport? ¿no se dibuja?). Esparcí decoración sutil DENTRO del patio que no bloquee movimiento: matas de pasto alto, piedritas, flores secas, huellas — recortadas del propio `piso.png` o de `cosas del fondo.png`, en posiciones aleatorias por run.
6. **OUTLINE unificador**: shader de contorno oscuro sutil (1-2px) en TODAS las entidades vivas (jugador, enemigos, bosses, drops). Unifica los recortes entre sí, tapa cualquier resto de halo, y mejora la legibilidad nocturna. Verificá en dif 6.
7. **Halo residual en movimiento**: verificá la importación de texturas — filter NEAREST bajo el shader de pixelado (linear produce fringe al escalar), y chequeá premultiplied alpha. Zoom sobre sprites EN MOVIMIENTO contra fondo oscuro.
8. Al terminar: arnés + capturas antes/después de la arena en dif 1 mediodía y dif 6 noche, con el granjero, drops reales, piso dorado, sombras y cerca visible. El objetivo: que la arena esté a la altura de la tienda.

---

## PROMPT FASE 14 (HOTFIX CRÍTICO: tienda bloqueada + regresiones visuales — mandar en sesión nueva)

---

SESIÓN NUEVA — leé `FASES_CODE.md`. Fase 14 — HOTFIX. Hay un bug BLOQUEANTE y regresiones visuales de la Fase 13. REGLAS DE SEGURIDAD DE TRABAJO antes de tocar nada: si el proyecto no está en git, inicializá git YA; commit del estado actual ("pre-fase-14") y un commit POR PUNTO terminado. El save del jugador no se toca (SAVETEST al final). Causa raíz siempre — nada de parches cosméticos.

0. **BLOQUEANTE — LA TIENDA NO DEJA CONTINUAR (reproducido en ronda 3)**: el jugador no puede pasar de la tienda de fin de ronda 3. Evidencia en captura: el popup didáctico de categoría ("¡MILITAR nivel 4! +9 Daño a distancia") aparece GIGANTE cruzando toda la pantalla — casi seguro mal escalado y encima bloqueando el input de los botones Reroll/Siguiente ronda (¿mouse_filter?). Diagnóstico completo: (a) reproducí jugando 3 rondas con compras; (b) verificá si los botones Reroll/Siguiente ronda existen, están visibles y reciben clicks en ese estado; (c) arreglá el popup: tamaño chico y fijo (el diseño era un toast de 2 seg sobre la barra de categorías), SIEMPRE con input passthrough, y con auto-destrucción garantizada. (d) Agregá al arnés un test de UI del flujo tienda→siguiente ronda si es viable headless; si no, dejá un chequeo de que ningún nodo de popup intercepta input.
1. **FONDOS BLANCOS — todavía visibles (oveja, zombies)**: el problema NO es el filtro — el RECORTE mismo conserva píxeles crema alrededor (mirá la oveja de las capturas de Lau: tiene un borde crema notorio). Auditoría programática: para cada sprite recortado, escaneá el anillo de borde del alpha y contá píxeles de tinte crema (RGB cercano a #f0ead2); listá los 20 peores. Endurecé el matte SOLO donde falla (más rango de chroma, cierre morfológico) y regenerá los que fallen la auditoría. Criterio de aceptación: cero píxeles crema detectables en el anillo de borde de TODOS los sprites, verificado por el script (no a ojo).
2. **EL PISO AHORA MUESTRA GRILLA DE CUADRADOS**: las 3 variantes rotadas de la Fase 13 crearon costuras visibles entre celdas (bordes que no matchean + diferencias de brillo). Arreglo: volvé a UN tile base seamless y lográ la variación SIN romper continuidad — opciones: (a) decals sueltos encima (manchas, pasto) en posiciones aleatorias que crucen los bordes de celda, (b) un overlay de ruido de baja frecuencia multiplicado sobre todo el piso, (c) variantes recortadas CON bordes idénticos compartidos. Lo que elijas: sin grilla visible en las capturas.
3. **VALLAS BORROSAS EN MOVIMIENTO**: shimmer/blur de la cerca al moverse la cámara — típico de subpíxel bajo el shader de pixelado. Arreglo estándar: SNAP de la cámara (y/o del render interno) a la grilla de texels de la resolución interna — la cámara suavizada calcula en float pero el render redondea a píxel entero. Verificá también filter NEAREST en la textura de la cerca. Probá moviéndote en círculos junto a la cerca: nítida siempre.
4. **Verificación final**: arnés completo + SAVETEST + jugá vos (headless no alcanza para esto): 5 rondas con compras, popups de categoría activándose, y confirmá el flujo de tienda. Capturas: tienda con popup arreglado, piso sin grilla, cerca nítida en movimiento, y zoom a la oveja/zombies sin crema. Reporte con los commits por punto.

---

## PROMPT FASE 15 (LA BATALLA FINAL CONTRA EL FONDO BLANCO — mandar en sesión nueva)

---

SESIÓN NUEVA — leé `FASES_CODE.md`. Fase 15 — UNA SOLA MISIÓN: eliminar el fondo crema/blanco de TODOS los sprites del juego, definitivamente. Lau entró a `assets/sprites/` y los recortes siguen llenos de fondo. Los intentos con umbrales de color caseros fallaron 3 veces — NO insistas con esa técnica. Commit "pre-fase-15" primero.

1. **Técnica nueva, dos herramientas en orden**:
   (a) **rembg** (removedor de fondos con IA, local): `pip install rembg` y procesá cada pieza recortada (o cada hoja antes de recortar). Con ilustraciones de fondo uniforme rinde excelente. Probalo primero con 10 sprites variados (oveja, zombies, molino, íconos) y evaluá.
   (b) Si rembg falla en algún tipo de imagen: **flood-fill desde los bordes** — el fondo es EL área crema CONECTADA al borde de la imagen (flood fill desde las 4 esquinas con tolerancia en espacio LAB), nunca los píxeles crema del interior. Esto elimina el fondo completo por construcción (no puede dejar parches) y no puede agujerear el interior (el bug de la lupa no puede pasar). + feather de 1px y decontaminación del borde.
2. **TRABAJO POR ETAPAS CON APROBACIÓN DE LAU ENTRE CADA UNA — en esta sesión, SOLO LA ETAPA A**:
   - **ETAPA A (esta sesión): SOLO EL MAPA.** Piezas: cerca (poste/tramos/esquinero), animales (vaca/oveja/gallina/chiva), vegetación y estructuras del fondo (árbol/arbusto/maíz/molino/silo/espantapájaros), la casa, y decoración del patio. NO toques personajes, enemigos ni íconos de items — nada más que el mapa.
   - ETAPA B (próxima sesión, tras aprobación): enemigos + íconos de armas y artefactos.
   - ETAPA C: las 13 hojas de personajes de `referencias/` (recorte limpio directo).
3. **CRITERIO DE ACEPTACIÓN — hoja de contactos de la etapa**: generá `capturas_fase15/contact_sheet_mapa.png`: TODAS las piezas del mapa en grilla sobre fondo OSCURO (#2a2a2a) a escala 2x, con el nombre de archivo bajo cada una. Ahí el crema residual canta al instante. Lau la revisa y da el veredicto — no el arnés. Si alguna pieza puntual resiste, listala para arreglo manual.
4. Verificación in-game de la etapa A: capturas de la arena en dif 1 mediodía y dif 6 noche con zoom a la cerca, un animal y el molino. SAVETEST + arnés al final. Reporte corto: qué técnica ganó (rembg vs flood-fill), qué piezas quedaron perfectas y cuáles dudosas. NO avances a la etapa B — esperá la aprobación de Lau.

---

## PROMPT FASE 15 — ETAPA A.2 (refinación del mapa: 3 defectos puntuales)

---

MISMA MISIÓN, tres defectos que quedaron (evidencia en capturas de Lau). Commit por punto. NO tocar personajes/enemigos/items todavía.

1. **PUNTOS BLANCOS EN ALGUNOS OBJETOS (ej. el molino)**: son BOLSILLOS DE FONDO ENCERRADOS — crema entre las aspas/huecos internos que no conecta con el borde de la imagen, así que el flood-fill desde las esquinas no los alcanza. Extensión del algoritmo: tras el flood-fill de borde, detectá las regiones interiores restantes cuyo color matchea el fondo (distancia al crema < tolerancia) y eliminalas TAMBIÉN — con protección para no repetir el bug de la lupa: solo regiones cuyo color sea estadísticamente indistinguible del fondo (el glare de la lupa es más brillante/azulado que el crema). Re-procesá todas las piezas del mapa y regenerá la hoja de contactos.
2. **LÍNEAS FINAS EN EL MEDIO DEL MAPA** (verticales/horizontales que aparecen sin razón): diagnosticá qué son — sospechosos habituales: (a) sangrado de texels entre tiles vecinos del piso (falta padding/extrusión en el atlas o posiciones no enteras), (b) los límites de la arena/regiones dibujándose (¿algún borde de CollisionShape o ReferenceRect visible en release?), (c) costuras del AtlasTexture. Identificá la causa real y eliminala — capturas de la misma zona antes/después.
3. **BLUR EN MOVIMIENTO (las vallas se ven borrosas al moverse)**: el snap de cámara de la Fase 14 quedó incompleto. Enforzá: la cámara puede CALCULAR en float (suavizado), pero la posición que se RENDERIZA se redondea al texel entero de la resolución interna en cada frame — y verificá que ningún nodo (parallax, cerca, decoración) quede en posición fraccionaria. Prueba de aceptación: moverse en círculos pegado a la cerca y que se vea SIEMPRE nítida, grabando un gif/video corto como evidencia.
4. Al terminar: hoja de contactos nueva + capturas del centro del mapa sin líneas + el video de la cerca nítida + arnés + SAVETEST. Esperá aprobación de Lau para la etapa B.

---

## PROMPT FASE 16 (cuarto playtesting: UX de tienda + balance + desbloqueos + fondos blancos restantes)

---

SESIÓN NUEVA — leé `FASES_CODE.md` y explorá el proyecto. Fase 16 — correcciones del cuarto playtesting. git commit "pre-fase-16", uno por punto. Arnés + SAVETEST al final.

0. **BLOQUEANTE — CON 6 ARMAS NO SE PUEDE CONTINUAR**: al comprar 6 armas (el máximo), la lista "TUS ARMAS (vender/combinar)" crece y TAPA los botones Reroll y Siguiente ronda. Arreglo: layout de tienda que garantice que Reroll/Siguiente ronda estén SIEMPRE visibles y clickeables sin importar cuántas armas/items tengas (barra de acciones fija abajo, o la lista de armas con scroll propio). Reproducí con 6 armas + inventario lleno y confirmá el flujo.
1. **ITEMS Y ARMAS SIN FOTO en la tienda**: quedan algunos con placeholder. Corré el chequeo de integridad (`GM_INTEGRITY`) y listá exactamente cuáles no tienen ícono; los que tengan hoja en `referencias/` ya generada, integralos; los que no, dejá placeholder digno y reportá la lista para que Lau los genere.
2. **REDISEÑO DE LA CARTA — el número se superpone con el nombre + la calidad no se lee**: (a) dale al nombre su propia franja/caja reservada arriba, que nunca se pise con el número de esquina; (b) la calidad tiene que gritar más que un numerito — hacé que el MARCO ENTERO de la carta cambie según calidad/rango: color de borde + textura/adorno distinto por nivel (común: papel simple; raro: borde azul; épico: borde violeta con esquinas ornamentadas; legendario: borde dorado brillante; y para armas el color por rango Tierra→Rubí). Que de un vistazo, sin leer, sepas la calidad. Capturas de una tienda con calidades mezcladas.
3. **DIFERENCIAR ARMA vs ITEM en la tienda**: al mirar/comprar no se distingue si es arma o artefacto. Agregá un distintivo claro: un ícono/etiqueta de tipo en la carta (ej. esquina con símbolo de arma vs de artefacto) y colores de acento distintos. Que comprar un arma se sienta distinto a comprar un item.
4. **FALTAN ENEMIGOS — mapa vacío, sobre todo en peleas de jefe**: el problema NO es daño, es CANTIDAD. Subí la densidad de spawn (empezá +40% sobre el valor actual y ajustá), y durante las rondas de JEFE que la horda de fondo NO baje tanto (hoy queda casi vacío). Objetivo: que nunca se sienta solo el mapa. Valores en datos; corré la run automática para confirmar que sigue estable.
5. **PANEL DE ATRIBUTOS — "1 item equipado" no dice CUÁLES**: al ver una categoría (ej. Preciso), listá los items/armas concretos que la aportan, no solo el conteo. Hover o expandible.
6. **RADIO DE VENENO DEL ÉLITE GORDO (Hinchado) muy chico**: agrandá el área tóxica que deja al morir — que se sienta la amenaza de "matarlo lejos". Valor en datos.
7. **PRECIOS POR CALIDAD**: los legendarios/alta calidad están baratos. Reescribí la fórmula de precio para que escale fuerte con rareza/rango: común barato → legendario MUY caro (y rango Rubí carísimo). Reportá la tabla nueva.
8. **DESBLOQUEOS DE DIFICULTAD ROTOS — gané 20 rondas y no desbloqueé nada**: diagnosticá por qué ganar no desbloqueó la dif siguiente para ese personaje (¿no se llama al desbloqueo al ganar? ¿no persiste?). Arreglá. Y en la pantalla de selección, ENCIMA de cada dificultad poné cómo se consigue ("Ganá dif 2 con este personaje para desbloquear dif 3") y marcá visualmente bloqueada/desbloqueada.
9. **FONDOS BLANCOS RESTANTES (solo los que fallan)**: la mayoría de sprites quedaron impecables y las vallas/piso están bien — NO los toques. Corré la auditoría de borde crema (la de Fase 15) sobre TODOS los sprites, listá solo los que todavía tienen crema, y aplicá la técnica ganadora (flood-fill + bolsillos interiores) SOLO a esos. Hoja de contactos únicamente con los reparados, sobre fondo oscuro, para que Lau apruebe.
10. Al terminar: arnés + SAVETEST + capturas de: tienda con 6 armas (botones visibles), cartas rediseñadas por calidad, panel de atributos con items listados, pantalla de dificultades con requisitos, y la hoja de contactos de sprites reparados.

---

## MINI-FASES 17.x (balance — UNA POR SESIÓN, en orden. No mandar juntas: Code rinde mejor con una sola misión)

**17.1 — EL SPAWN NO SUBIÓ (+ menos oro):**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN con dos partes ligadas: (A) en la Fase 16 se subió spawn_rate_mult 1.35→1.9, pero jugando NO se nota — sigue habiendo pocos enemigos. Diagnosticá si el multiplicador realmente se aplica en runtime (¿lo lee wave_manager? ¿otro valor lo pisa? ¿hay un tope de enemigos activos o del pool que lo limita antes de llegar al rate?). IMPORTANTE: la dificultad viene por CANTIDAD de enemigos, NO por daño — no toques el daño enemigo para nada. Mostrame números: enemigos spawneados por minuto en rondas 5, 10 y 15, antes y después del fix, y si el pool era el límite, agrandalo verificando FPS. Objetivo de feel: horda constante, el jugador rodeado en rondas medias. (B) Como habrá más enemigos, el jugador termina NADANDO en oro: bajá el oro por enemigo (gold_mult) para compensar — la XP déjala COMO ESTÁ, está bien. Objetivo: que el oro total por run quede parecido al actual aunque mates muchos más. Reportá oro total de una run automática antes/después. git commit. Arnés al final.

**17.2 — LA META-ECONOMÍA REGALA TODO:**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: con los materiales de UNA run alcanzó para comprar TODOS los sectores de la casa — la meta-progresión debe durar 40-60 runs (ver CASA.md). Reescribí la economía meta en datos: bajá el drop de Materiales/Semillas/Reliquias por run (mostrame cuánto da una run promedio de dif 1) y subí la curva de costos de sectores/mejoras (cada nivel más caro, curva creciente). Objetivo: la primera run paga la reconstrucción de 1 sector y 1-2 mejoras baratas, no todo. Tabla de costos nueva en el reporte. git commit. Arnés + SAVETEST.

**17.3 — MÁS ESCALONES DE CATEGORÍAS:**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: los escalones de categorías (2/4/6) se maxean muy fácil combinando armas+items. Ampliá a 5 escalones: 2/4/6/8/10 items, con bonus crecientes (los nuevos 8 y 10 son los poderosos — definilos por categoría siguiendo el espíritu de SINERGIAS.md, en datos). Actualizá la UI en todos lados donde se muestren escalones (barra de tienda, tooltips, panel Tab, popup didáctico). git commit. Arnés al final.

**17.4 — PASADA DE CONSISTENCIA DE ITEMS (incluye reliquias de jefe):**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: hay items disparejos — algunos dan demasiado para su rareza y otros son inútiles. Casos reales del playtesting de Lau: un item ÉPICO daba +25% daño crítico y ganó la run solo ("botón de ganar"), y una RELIQUIA DE JEFE se percibía como que solo daba -2 de suerte (¿su efecto positivo no se aplica o no se muestra?). Hacé una auditoría comparativa: tabla de TODOS los artefactos Y las 7 reliquias de jefe con: rareza, stats/efectos que da (verificando que los efectos especiales REALMENTE se apliquen en runtime, no solo figuren en datos), costo, y un "valor por oro" calculado. Reglas de diseño a validar: (1) NINGÚN item individual puede ganar una run solo — los outliers tipo +25% crítico se reparten en escalones o se nerfean; (2) las RELIQUIAS DE JEFE deben ser claramente SUPERIORES a cualquier épico de tienda — son el premio por matar un jefe: si alguna se siente débil o su costo pesa más que su beneficio, proponé su buff; (3) todo item debe tener efecto + costo (nunca solo costo). Marcá los 10 más pasados y los 10 más flojos y proponé el ajuste de cada uno SIN implementarlo — Lau revisa la tabla y aprueba. Formato: tabla ordenada por desvío + sección aparte con las 7 reliquias verificadas una por una. git commit solo de la herramienta de auditoría.

---

## PROMPT FASE 18 — CARTAS DE ARTE POR CALIDAD (mandar en sesión nueva, SOLO cuando las 10 imágenes estén en referencias/)

---

SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: reemplazar los marcos de carta dibujados por código por las 10 PLANTILLAS DE ARTE que están en `referencias/`: `carta_comun/raro/epico/legendario.png` (artefactos, por rareza) y `carta_tierra/cobre/plata/oro/esmeralda/rubi.png` (armas, por rango). git commit "pre-fase-18" primero.

1. **Integración**: recortá cada plantilla (mismo pipeline de fondo) y usala como fondo de la carta de tienda según el tipo: artefacto → marco de su rareza; arma → marco de su rango. El contenido (ícono del item, nombre, stats, precio, botones) se superpone ENCIMA en las zonas vacías.
2. **Calibración por plantilla**: las 10 imágenes generadas no son pixel-perfect idénticas — creá un JSON de layout por plantilla (rect de la franja del nombre, rect del centro para el ícono, rect de la banda inferior) calibrado mirando cada imagen, así el texto nunca pisa los adornos del marco. Si alguna plantilla tiene proporciones muy distintas, escalala al tamaño estándar de carta.
3. **Conservá** los badges de tipo (⚔/✦/◈) y el indicador de Enfermedad ☠ encima del marco nuevo. El número de rango en esquina puede quedar si no choca con los adornos — decidí mirándolo y mostrame ambas opciones en captura.
4. **Alcance**: tienda con marcos completos. Para el panel Tab y la colección usá los mismos marcos escalados si se leen bien; si a tamaño mini se empastan, mantené ahí el estilo simple actual y decímelo.
5. Al terminar: capturas de una tienda con calidades mezcladas (mínimo: un común, un raro, un arma Cobre y un arma Rubí) + arnés + SAVETEST. Nada más — esta fase no toca balance, spawns ni ningún otro sistema.

---

**17.5 — POPUP DE PICKUP CON DESCRIPCIÓN DIGNA:**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: cuando recogés un drop del piso (reliquia de jefe o pieza de élite), el popup actual muestra stats crudas y no se entiende. Rediseñalo: imagen del item (su ícono real, grande) + nombre + UNA línea clara de qué hace y UNA de su costo (ej.: "Jamón serrano del Chancho — +20 HP y cura 2/seg · Costo: +1 Enfermedad"), legible 2-3 segundos, sin tapar el combate. Usá los textos con humor de descriptions.json donde quepan. Aplica a: reliquias de jefe, vestimenta de élite y cualquier pickup futuro. Capturas del popup con una reliquia y una pieza de vestimenta. git commit. Arnés al final.

## 🗺️ HOJA DE RUTA VIGENTE (19/07 — leer esto primero)

**EN CURSO**: 19.G Audio (Code trabajando).

**COLA DE CODE, en orden:**
1. **20.A** — stat DIFICULTAD (riesgo voluntario; el riesgo pesa más que la recompensa).
2. **20.B** — materiales de late-game (Chapa/Hueso/Ceniza) + niveles MAX de la granja + auditoría anti-rotura obligatoria.
3. **20.C** — auditoría de tipos de recompensa de la granja (te devuelve tabla, vos decidís).
4. **Etapa C** — los 13 personajes con sus 4 poses + piloto de animación del Granjero (arte listo en `referencias/`; ver `ANIMACIONES.md`).
5. **Arte de la casa** — pendiente de diseño Lau+Claude ANTES de codear.
6. **Modo infinito** — pendiente de diseño fino.
7. **Polish final** — mesa de truco animada, música, build exportada.

**LO QUE TIENE QUE EXAMINAR LAU (jugando):**
- **Audio** (cuando entregue la 19.G): con auriculares, ronda 12+. ¿El pop de zombie es satisfactorio y rítmico o fatiga? ¿Con 6 armas se escucha todo o es barro? ¿Los avisos (Llorona, jefe) se imponen sobre la horda?
- **Jefes agrandados**: llegar a ronda 8. ¿El Chancho impone o quiere más tamaño? (`art_oversize` por jefe es un número).
- **Balance general**: ¿en qué ronda te apretó? ¿Terminaste nadando en oro?
- **Tipografía**: ¿los nombres entran bien en las cartas? ¿El título en Smokum te gusta?
- **Cuando salga 20.B**: ¿la granja con todos los MAX te hace fuerte o invencible?

**ARTE PENDIENTE DE LAU (4 imágenes, todas con prompt listo en `PROMPTS_CANVA.md`):**
`cerveza.png` (descarga de Canva) · `armas_personaje_2.png` (cuernos+fusil) · `vestimenta_genericas.png` (3 prendas) · `turro_poses.png` (Turro rediseñado).

**DECISIONES DE DISEÑO PENDIENTES DE LAU:**
- ¿El Ropero desbloquea algún personaje? (es el único sector grande sin uno)
- Diseñar los 15 items "rotos" desbloqueables por logros de run (ver RECORDATORIOS).
- Diseñar el modo infinito.

## 🚨 FASES 22.x — CAMBIO DE MÉTODO (20/07). LEER ESTO PRIMERO.

**Contexto para Code**: el balance se ajustó 4 veces contra modelos y bots, y las 4 veces el jugador humano encontró el juego roto igual. El método falla, no el esfuerzo. A partir de ahora: **Code construye las herramientas, Pedro decide los números jugando**. Y el audio deja de sintetizarse: se usan sonidos reales.

**22.A — PANEL DE AJUSTE EN VIVO (lo más importante: destraba todo lo demás)**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: construir un panel de debug que permita a Pedro ajustar el balance JUGANDO, en tiempo real, sin reiniciar ni tocar archivos. git commit "pre-panel".
> 1. Tecla dedicada (F1) abre/cierra un panel superpuesto, disponible en cualquier momento de la run (también con el juego pausado).
> 2. **Sliders/campos en vivo** para los knobs que más importan, aplicándose al instante: HP del jugador, daño global de armas, HP de enemigos (multiplicador global y pendiente por ronda), daño de enemigos, cantidad de spawn (global y pendiente por ronda), HP de jefes, chance y daño de crítico, velocidad de enemigos.
> 3. **Lectura en vivo** en el mismo panel: enemigos activos ahora, DPS real del jugador en los últimos 5 s, TTK promedio del enemigo común, daño recibido por minuto, HP restante del jefe en %.
> 4. **Botón "GUARDAR ESTOS VALORES"** que escribe los knobs actuales a `run_config.json` — así lo que Pedro calibre jugando queda fijado, sin que nadie transcriba nada a mano.
> 5. Atajos: saltar a la ronda N, matarme, curarme, +1000 oro, forzar aparición de jefe. Todo para poder probar una situación específica en segundos en vez de jugar 8 rondas.
> 6. El panel NO debe estar accesible en la build final (flag de dev).

**22.B — SONIDOS REALES, NO SINTETIZADOS (Code NO vuelve a sintetizar audio)**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: reemplazar los sonidos sintetizados por sonidos REALES. Los sintetizados suenan huecos y secos; el de compra es un "ding" agudo molesto. git commit "pre-audio-real".
> 1. **REGLA NUEVA**: prohibido generar audio por síntesis. Todos los sonidos vienen de bancos con licencia libre para uso comercial. Descargalos vos de: **freesound.org** (filtrar licencia CC0), **Kenney.nl** (packs Impact Sounds, UI Audio, Digital Audio — todo CC0), **Sonniss GDC Bundle** (gratis, profesional, libre comercial), **OpenGameArt** (filtro CC0). Guardá los archivos de licencia.
> 2. Prioridad de reemplazo (los que Pedro señaló como peores): **compra en tienda** (buscar "cash register" / "coin register" — NO un ding agudo), **moneda y XP** (buscar "coin pickup", "collect", "chime" — cálidos, no secos; a Pedro le gustaban los originales así que buscá algo parecido pero de mejor calidad), **escalón de categoría** (buscar "power up", "upgrade", "level up" — que se entienda que algo mejoró), **melee y armas de fuego** (buscar "sword swing", "punch impact", "gunshot", "shotgun", "rifle"), **muerte de zombie** (buscar "splat", "squish", "gore", "impact wet" — el pop de tomate).
> 3. Si algún sonido puntual no aparece en bancos libres, listalo y Pedro lo genera con una IA de sonido (ElevenLabs SFX) o lo graba.
> 4. Normalizá loudness, recortá silencios y convertí a .ogg con el script que ya existe. Mantené el sistema de familias, pitch y mezcla — solo cambian los archivos.
> 5. Al terminar: lista de qué sonido salió de dónde y su licencia.

**22.C — FRAGILIDAD Y ESCALADO POR RONDA (el arreglo de fondo del balance)**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN, con el panel de 22.A ya funcionando. Diagnóstico del jugador tras 5 playtests: "en ronda 6 mato a todos de un golpe, pero si me muevo entre la horda todos me pegan; al Chancho de ronda 8 no le saco ni media vida". git commit "pre-fragilidad".
> 1. **EL JUGADOR DEBE SER FRÁGIL** (decisión de diseño de Pedro): bajá fuerte el HP inicial del jugador para que cada golpe cuente y estar rodeado sea mortal — el peligro tiene que venir de la posición, no de que los enemigos sean esponjas. Ajustá en paralelo la curación y la armadura para que el HP siga siendo una stat que valga la pena subir. Objetivo: 3-5 golpes seguidos te matan en rondas medias.
> 2. **ESCALADO POR RONDA, no plano**: hoy el spawn y el HP enemigo son casi iguales en ronda 3 que en ronda 10. Hacé que ambos escalen ronda a ronda de forma clara y creciente (spawn y HP con su propia pendiente en datos, visible y ajustable desde el panel).
> 3. **CONTRADICCIÓN A RESOLVER**: el jugador one-shotea enemigos comunes pero no puede con el jefe. Eso significa que el multiplicador de jefes (55×) tapó el problema real en vez de arreglarlo. Revisá la relación: si el jugador one-shotea trash, el HP de trash está bajo o el daño está alto — arreglá ESO, y después reajustá el jefe para que sea duro pero no una esponja absurda.
> 4. NO cierres la fase con un test de bot: dejá los valores en el panel y que Pedro los calibre jugando. Reportá qué knobs tocaste y cuáles quedan a su criterio.

**22.D — ITEMS SIN IMAGEN: SOLUCIÓN DEFINITIVA (no otro parche)**
> SESIÓN NUEVA. UNA SOLA MISIÓN. Contexto: esto se "arregló" en la 21.A (rama de mejoras de stats) y el jugador SIGUE viendo cartas sin imagen. Van dos intentos fallidos: no busques otra rama suelta, resolvelo POR DISEÑO para que sea imposible que vuelva a pasar.
> NOTA DE COORDINACIÓN: Pedro va a estar jugando mientras trabajás. Usá un archivo de guardado AISLADO para tus tests (no toques su save real) y avisale al final que tiene que reabrir el juego.
> 1. **UN SOLO CAMINO PARA TODAS LAS CARTAS**: refactorizá para que exista UNA única función que resuelva la textura de cualquier entidad comprable (arma, artefacto, mejora, vestimenta, reliquia, lo que sea) y que por contrato NUNCA devuelva null — si no hay arte, devuelve el placeholder. Que ninguna rama de UI asigne texturas por su cuenta. Si hoy hay 3 o 4 lugares que setean `icon.texture`, tienen que quedar en uno.
> 2. **PRUEBA EXHAUSTIVA, NO MUESTREO**: generá una carta para CADA entidad comprable del juego (las ~250, no una muestra aleatoria de tiendas) y verificá programáticamente que todas tienen textura. Reportá el número exacto: "X entidades, X con textura, 0 sin".
> 3. **PRUEBA VISUAL**: hoja de contactos con todas las cartas renderizadas en grilla, para que Pedro confirme con los ojos que ninguna está vacía y que el arte que muestra cada una es el correcto (no el de otro item).
> 4. **LISTA DE FALTANTES REALES**: al final, listá qué entidades muestran placeholder porque su arte NO EXISTE todavía (esas son tarea de Pedro, no un bug) — separado de las que fallaban por código.
> 5. Test permanente en el arnés que corra la verificación exhaustiva del punto 2. Si alguien agrega un item sin arte en el futuro, el test avisa en vez de aparecer una carta vacía en la tienda.

## 🔴 FASES 21.x — PLAYTESTING DEL 19/07 (prioridad máxima, en este orden)

**21.A — BUG: ITEMS SIN IMAGEN EN LA TIENDA (intermitente)** — corta, va primero
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: hay items y armas que a veces muestran su ícono y a veces no; el jugador vio tiendas enteras sin imágenes. Es INTERMITENTE, o sea que no es un ícono faltante sino un fallo de carga/caché/timing. Diagnosticá la causa raíz (¿carga diferida que a veces no llega? ¿caché que se limpia? ¿ids que no matchean solo en ciertos pools? ¿race condition al abrir la tienda?). NO lo tapes con un fallback: encontrá por qué falla. Agregá al arnés un test que abra 50 tiendas seguidas y verifique que TODAS las cartas tienen textura. Reportá la causa. git commit.

**21.B — BALANCE PROFUNDO: DAÑO, CRÍTICO Y VIDA DE ENEMIGOS** — LA MÁS IMPORTANTE
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN, fase entera dedicada: el juego se gana demasiado fácil. Evidencia del playtesting de Lau: mata al Chancho (ronda 8) en segundos, con 6 armas limpia todo sin esfuerzo, en ronda 9 ya tiene 50% de chance de crítico, y en ronda 11 no siente peligro. git commit "pre-balance-profundo".
> 1. **AUDITORÍA PRIMERO, AJUSTES DESPUÉS**: instrumentá y reportá, por ronda (1 a 20, dif 1 y dif 3): DPS efectivo del jugador, HP total de la horda por ronda, TTK promedio de un enemigo común, TTK del jefe, y % de crítico acumulado del jugador. Graficá dónde el jugador "gana la carrera" — necesito ver el número, no una impresión.
> 2. **CRÍTICO — el sospechoso principal**: 50% de chance en ronda 9 está roto. Auditá TODAS las fuentes de chance de crítico (items, escalones de categoría, level-ups, armas, personajes, vestimenta) y sumá cuánto puede acumular un jugador por ronda. Regla de diseño: la chance de crítico debe ser un objetivo de build difícil, no algo que se junta solo — ~15-20% a ronda 10 con build enfocada, 35-40% como techo de build dedicada al final. Nerfeá fuentes y/o aplicá rendimiento decreciente sobre la chance acumulada.
> 3. **VIDA DE ENEMIGOS**: empiná la curva de HP en rondas medias-altas (10-20). Hoy es muy plana contra el crecimiento de la build.
> 4. **JEFES**: mucha más vida. Objetivo concreto: el Chancho de ronda 8 debe tardar 40-60 segundos con build decente (hoy: segundos). Verificá también los de r14 y r20.
> 5. **⚠️ EL HALLAZGO MÁS IMPORTANTE — ARQUETIPOS DESPAREJOS**: dos runs más de Lau mostraron que el juego NO es uniformemente fácil, es DESPAREJO: con el Granjero (melee de área) arrasa, con el Policía (pistola de objetivo único) MURIÓ AL PRINCIPIO dos veces seguidas. Causa: las armas de área escalan con la densidad de la horda (más zombies = más golpes por swing) y las de objetivo único no; al subir el spawn a 2.8×, las de área se volvieron dioses y las de single-target injugables. Auditá el DPS efectivo de cada arquetipo CONTRA HORDA REAL (no contra un enemigo): melee de arco/área, melee de estocada, single-target a distancia, perforante, escopeta/cono, explosivo, orbital, aura. Reportá la tabla. Después equilibrá SIN aplanar las identidades: las de objetivo único necesitan compensación propia (más daño por golpe, perforación, mayor velocidad de ataque o rango) y las de área un techo (menos daño por objetivo, tope de enemigos golpeados por swing, o cooldown mayor). Objetivo: que empezar con la pistola del Policía sea viable y que el melee de granja no sea automáticamente la mejor build. Verificá jugando: AUTOTEST con build forzada de cada arquetipo y reportá hasta qué ronda llega cada uno.
> 6. **DAÑO DE ARMAS**: si tras lo anterior el jugador sigue arrasando, bajá el daño base y/o el escalado por rango.
> 6. Objetivo de feel declarado: **que en ronda 10-12 el jugador sienta peligro real y en las últimas rondas necesite su build completa para sobrevivir**. Al terminar: reportá curvas antes/después + AUTOTEST en dif 1 (debe seguir ganable, pero ajustado) y en dif 3 (debe poder perderse).

**21.C — AUDIO: DISTANCIA Y CALIDAD DE LOS SONIDOS**
> SESIÓN NUEVA — leé FASES_CODE.md y `SONIDOS.md`. UNA SOLA MISIÓN: el sistema de audio funciona pero suena mal y la atenuación por distancia está mal calibrada. git commit "pre-audio-fix".
> 1. **DISTANCIA (bug de jugabilidad)**: hoy si el enemigo está a ~3 "metros" no se escucha nada — las armas solo suenan si el zombie está pegado. Corregí: los sonidos de ARMAS del jugador deben escucharse SIEMPRE a volumen pleno (son TUS armas, no dependen de dónde esté el enemigo); los impactos y muertes deben oírse en todo el radio visible de la cámara, con atenuación suave solo fuera de pantalla. Revisá qué valor de atenuación quedó y reportalo.
> 2. **CALIDAD — las armas suenan huecas ("como picar en Minecraft")**: rehacé la síntesis de las familias melee y de fuego. Melee: un "swish" de aire + impacto con cuerpo (transiente fuerte, algo de ruido filtrado, decay corto) — NO un tono hueco. Armas de fuego: transiente agudo + cuerpo grave breve + cola muy corta, con carácter distinto por familia (pistola seca, escopeta con más grave, subfusil más chico y rápido).
> 3. **CALIDAD GENERAL**: los sonidos se escuchan crudos/sintéticos. Mejorá la síntesis con capas (ataque + cuerpo + aire), envolventes más naturales, saturación suave y variación entre repeticiones. Los de moneda y XP le gustan a Lau pero suenan ásperos: suavizá el ataque y agregales un toque de brillo agradable.
> 4. **BUG del level-up**: el sonido de subir de nivel solo se escuchó una vez en toda la run. Diagnosticá si se está disparando siempre o si lo bloquea el cooldown/límite de voces.
> 5. Al terminar: una hoja de audio actualizada y, si podés, un video corto de una ronda para escuchar.

**21.D — AUDIO: SONIDOS Y FEEDBACK QUE FALTAN**
> SESIÓN NUEVA — leé FASES_CODE.md y `SONIDOS.md`. UNA SOLA MISIÓN: agregar los momentos que hoy pasan en silencio.
> 1. **Fin de ronda**: cartel de "RONDA COMPLETADA" durante 2 segundos + sonido de logro sutil (brillo corto, agradable, NADA estridente — suena 20 veces por run).
> 2. **Subir de nivel**: sonido de power-up que se sienta como un subidón (ascendente, brillante, corto). Es uno de los mejores momentos del juego y hoy no se celebra.
> 3. **Compra en la tienda**: sonido de CAJA REGISTRADORA — cortito pero inconfundible.
> 4. **Escalón de categoría**: cuando comprar un item activa un escalón (2/4/6/8/10 de VICIOS, GRANJA, etc.), sonido de mejora/refuerzo, distinto al de compra y un poco más importante — es el momento en que la build crece.
> 5. Todos con su volumen en `data/audio.json` y respetando el presupuesto de mezcla. Al terminar: describí cada sonido nuevo y dónde ajustarlo.

## 📋 LISTA MAESTRA DE PENDIENTES (18/07 — en orden, UNA mini-fase por sesión)

**19.A — ✅ COMPLETA (Fase 20, commits 66e9c13 / a64356d / 435919a)**: reliquias 7/7 con arte propio, drops 6/6 (moneda y gema como sprites en arena), vestimenta 0/57 → 54/57. Hoja F corregida por contenido (ids de clothing.json alineados a PERSONAJES.md/VESTIMENTA.md, stats intactas). AUTOTEST VICTORY, stderr 0 líneas. Deuda: 3 genéricas sin hoja fuente (gorra_vieja, campera_comun, pantalon_comun) + 19 art gaps conocidos.

**19.B — NOMBRES DE CARTA ROTOS (reporte de Lau jugando)**: pese al fix de Fase 18-b, en el juego real hay nombres que se salen o quedan mal puestos. NO alcanza con probar 5 nombres: renderizar TODAS las cartas del juego (armas+artefactos+reliquias, cada una en su marco) en modo headless, chequeo automático de que el texto cae dentro de su rect, y una grilla-captura con las que fallen. Arreglar el layout/auto-shrink hasta que el chequeo dé 0 fallas.

**19.C — ITEMS SIN IMAGEN AUNQUE EL ARTE ESTÁ DESCARGADO (reporte de Lau)**: cruzar TODO `referencias/` contra el manifest y los datos: listar qué hojas están descargadas pero sin integrar (¿items argentinos? ¿alguna hoja de armas?), integrarlas, y que GM_INTEGRITY reporte el gap REAL restante (lista exacta de ids sin arte y por qué). Meta: que "descargado" = "en el juego", siempre.

**19.D — BALANCE PASE 3 (con datos, no a ojo)**: evidencia: un jugador NUEVO (amigo de Lau) en su primera run ya limpiaba todo en ronda 15. El juego se siente más difícil que antes pero el late-game se rompe: la curva de HP enemigo es muy plana en rondas altas vs el crecimiento de la build. Sesión dedicada: instrumentar TTK (tiempo-de-matar promedio por ronda) y DPS del jugador por ronda en la run automática, graficar dónde se cruza (¿ronda 12-13?), y empinar la curva de HP/spawn de rondas 14-20 hasta que las rondas finales exijan build completa. Reportar curvas antes/después + validación de Lau jugando.

**19.E — TIPOGRAFÍA DEL JUEGO (fase completa, sesión dedicada)**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: darle al juego su identidad tipográfica. Hoy usa la fuente default de Godot en todos lados y se nota. git commit "pre-tipografia" primero.
>
> 1. **Descargá vos las fuentes** (son OFL/libres, uso comercial permitido — no requieren acción de Lau): de Google Fonts, la superfamilia **Alegreya** (Alegreya regular/bold/italic, **Alegreya SC** versalitas, **Alegreya Sans** regular/bold) y una display rústica para títulos: bajá **Rye** y **Smokum** para comparar. Guardalas en `GranjaMuerta/assets/fonts/` con sus archivos de licencia (OFL.txt) — importante para publicar.
> 2. **Asignación por rol** (theme de Godot, centralizado — nada de fuentes hardcodeadas por escena):
>    - Nombres de items/armas en las cartas de tienda y fichas de colección → **Alegreya SC** (versalitas: elegantes, compactas, y ayudan al problema de desborde porque ocupan menos que mayúsculas).
>    - Descripciones, textos del códice y tooltips → **Alegreya** regular; itálica para el texto de humor/flavor.
>    - HUD, botones, stats, números → **Alegreya Sans** (más legible en tamaños chicos y a la distancia).
>    - Números de daño flotantes → Alegreya Sans Bold con contorno oscuro grueso (deben leerse sobre cualquier fondo).
>    - Títulos: nombre del juego, "RONDA X", VICTORIA/DERROTA, nombres de jefe → la display elegida (mostrame Rye vs Smokum en una captura comparativa y recomendá una).
> 3. **Contorno de tinta**: todo texto sobre el mundo (daño, popups, nombres flotantes) con outline oscuro sutil, coherente con el estilo entintado del arte.
> 4. **Verificación obligatoria de idioma**: probá que TILDES (á é í ó ú), Ñ y ¿¡ se rendericen bien en TODAS las fuentes y tamaños. Si alguna display no trae ñ o tildes, descartala y decímelo — el juego habla argentino.
> 5. **Re-verificá el layout de cartas**: cambiar de fuente altera las métricas de texto → volvé a correr el chequeo de "todos los nombres entran en su rect" de la fase 19.B con las fuentes nuevas, y reajustá tamaños/auto-shrink si hace falta.
> 6. **Legibilidad en chico**: verificá tooltips, fichas de colección (132×128) y el panel Tab — si alguna fuente se empasta en tamaño mini, usá Alegreya Sans ahí.
> 7. Al terminar: capturas de tienda, arena con números de daño, códice y pantalla de victoria con la tipografía nueva + la comparativa de displays + arnés + SAVETEST.

**19.F — ARTE DE LOS 7 JEFES (fase corta, una sola misión)**
> SESIÓN NUEVA — leé FASES_CODE.md. UNA SOLA MISIÓN: los 7 jefes siguen siendo cuerpos redondeados con contorno; su arte YA está en `referencias/`. Integralo. git commit "pre-jefes" primero.
>
> 1. **Archivos y mapeo** (cada jefe es UNA imagen, no una hoja): `chancho boss.jpeg` → El Chancho (r8) · `boss capataz.jpg` → El Capataz (r8) · `boss vaca_gigante.jpg` → La Vaca Gigante (r14) · `boss espantapajaros.jpg` → El Espantapájaros Viviente (r14) · `boss novia.jpg` → La Novia del Silo (r14) · `boss cosechadora.jpg` → La Cosechadora Maldita (r20) · `boss patron.jpg` → El Patrón (r20). Recorte con el pipeline ganador (flood-fill + bolsillos internos + decontaminación).
> 2. **Escala e imposición**: cada jefe se escala a su tamaño de colisión actual, pero tienen que VERSE grandes y amenazantes al lado de un zombie común — si el sprite queda chico para su hitbox, agrandá el sprite (no el hitbox) y reportalo. Sombra de contacto proporcional al tamaño.
> 3. **Animación**: reusá el bamboleo procedural existente, más lento y pesado que el de los zombies (son moles). NO hace falta arte de poses.
> 4. **Legibilidad**: verificá en dif 6 (noche) que el jefe se distinga del fondo y que sus telegraphs de ataque sigan leyéndose sobre el sprite nuevo (el aviso previo no puede quedar tapado por el arte).
> 5. **Códice**: cada jefe con su imagen en su ficha de colección.
> 6. Al terminar: contact sheet de los 7 sobre fondo oscuro + capturas in-game de al menos 3 jefes distintos en combate (uno por slot de ronda: 8, 14 y 20) + arnés (BOSSTEST incluido) + SAVETEST.

**19.G — SISTEMA DE AUDIO (fase 1: motor + 10 sonidos clave)**
> SESIÓN NUEVA — leé FASES_CODE.md y `SONIDOS.md` (diseño completo del audio). UNA SOLA MISIÓN: construir el sistema de audio y poblarlo con la Etapa 1. git commit "pre-audio".
> 1. **Buscá y descargá vos los sonidos CC0** (licencia libre comercial, guardá los archivos de licencia): de Kenney.nl (packs Impact/UI/Digital Audio), Sonniss GDC bundles y freesound CC0. Necesitamos la ETAPA 1 de `SONIDOS.md`: disparo de rifle semiauto, melee ligero, melee pesado, muerte de zombie (4 variantes), impacto en zombie, jugador recibe daño, moneda, gema XP, subir de nivel, comprar en tienda, inicio de ronda, muerte del jugador. Si algo no aparece CC0, avisá y lo genera Lau con IA.
> 2. **Normalización**: script que empareje loudness, recorte silencios y convierta a .ogg, en `assets/audio/<familia>/`.
> 3. **Motor de audio — leé las dos secciones ⭐ de `SONIDOS.md`, son el corazón de esta fase**: autoload con POOL de reproductores (nunca crear nodos por disparo) + implementá TODAS estas reglas, con sus valores en datos: cooldown global del pop de muerte (~60 ms), agregación de multi-kill (5+ muertes simultáneas = UN pop gordo en vez de cinco), escalera de pitch por racha de kills (+2% acumulativo, tope +20%, se resetea al segundo sin matar — es el gancho adictivo), límite de 4 voces simultáneas por tipo con robo del más viejo, prioridad y atenuación por distancia, cooldown por familia de arma, arma "líder" a volumen pleno y las otras a -6 dB, ducking de la música en ráfagas, y el presupuesto de mezcla jerárquico (avisos > daño al jugador > pickups > arma líder > pops > resto).
> 4. **Mapeo en datos**: campo `sfx` por arma/enemigo (como el campo `icon`) apuntando a su FAMILIA, no a un archivo — así 65 armas usan 14 familias. Fallback silencioso si falta.
> 5. Al terminar: video corto o descripción de una ronda con audio + arnés + SAVETEST. NO agregues música (fase aparte).

**20.A — STAT "DIFICULTAD" (el ex-Peligro, riesgo voluntario)**
> SESIÓN NUEVA — leé FASES_CODE.md y `ESTADISTICAS.md`. UNA SOLA MISIÓN: implementar la stat que estaba diseñada como "Peligro" y quedó sin hacer, RENOMBRADA a **DIFICULTAD**. Es riesgo voluntario: cada punto sube el HP y el daño de los enemigos, pero también la XP y el oro que sueltan. git commit "pre-dificultad".
> 1. Stat nueva en el sistema (como cualquier otra, puede venir de items/apuestas/eventos): por cada punto de Dificultad → **+10% HP y +8% daño enemigo, +6% XP y +5% oro** (valores EN DATOS). IMPORTANTE (decisión de Lau): el riesgo debe pesar MÁS que la recompensa — subir Dificultad tiene que ser una decisión valiente, no una farmeada obvia. Si el AUTOTEST muestra que con 5 puntos el jugador gana igual y con más oro, endurecé más el lado del riesgo. Sin tope duro, pero avisá a partir de cuántos puntos la run se vuelve imposible.
> 2. **Conectala a lo que ya existe y la mencionaba**: el artefacto Mutágeno inestable, el Velo de la Novia (hoy su "+1 Peligro" es flavor sin efecto — que sea real) y las Apuestas del Sótano.
> 3. UI: visible en el panel Tab con su tooltip explicando el trade-off, y en las cartas de items que la den (con un ícono distintivo, como el ☠ de Enfermedad pero distinto: esta es riesgo BUSCADO, no castigo).
> 4. Verificá con AUTOTEST que dif 1 con 5 puntos de Dificultad sigue siendo ganable y reportá el impacto real en XP/oro totales.

**20.B — MATERIALES DE LATE-GAME + NIVELES MAX DE LA GRANJA**
> SESIÓN NUEVA — leé FASES_CODE.md y `CASA.md` (secciones nuevas "MATERIALES DE LATE-GAME" y "QUÉ DA CADA DESBLOQUEO"). UNA SOLA MISIÓN: darle economía y recompensas al late-game. git commit "pre-lategame".
> 1. **3 materiales nuevos** que SOLO caen en dif 5-6, con sus reglas de drop tal como están en `CASA.md`: Chapa oxidada (dif 5+, élites/estructuras), Hueso de vaca (dif 5+, jefes), Ceniza sagrada (dif 6, al ganar). Íconos: usá los drops sobrantes ya recortados (`drops.jpeg` tiene bolsita, semilla y medallón sin uso) y decime cuál asignaste a cada uno.
> 2. **Nivel MAX por sector** (uno nuevo por sector, el más caro, que se paga con estos materiales) con las recompensas propuestas en `CASA.md` — TODAS de tipo "desbloqueo de pool" o "regla de juego", ninguna de stats. Si alguna es muy compleja de implementar, decímelo y la cambiamos por otra en vez de degradarla a +stat.
> 3. **Recompensa meta por dificultad** (pendiente de la 17.2): +15% de Materiales/Semillas por nivel de dificultad, para que subir de dif rinda también en la casa.
> 4. Balance: la casa completa CON niveles MAX debe seguir respetando el tope de poder meta (~+35% en stats; los desbloqueos de pool y reglas no cuentan para ese tope). Reportá la curva nueva.
> 5. **AUDITORÍA ANTI-ROTURA DE LOS MAX (obligatoria antes de cerrar)**: ningún nivel MAX ni combinación de MAX puede volver la run trivial. Corré AUTOTEST en dif 1 y dif 6 con TODOS los MAX activos y reportá: ¿el jugador gana sin esfuerzo? Prestá atención especial a los sospechosos: Huerta MAX (+1 slot de item = poder compuesto con todo lo demás), Ropero MAX (sets con 2 piezas = casi duplica los bonus de set disponibles), Altarcito MAX (legendario garantizado por run) y Fragua (Rubí desde r15). Si alguno rompe, proponé nerf o condición extra (ej.: el legendario garantizado aparece recién en la ronda 12, el slot extra solo desde dif 3). Objetivo: la granja completa debe hacer al jugador FUERTE, nunca INVENCIBLE — la build sigue teniendo que ganarse.

**20.C — TIPOS DE RECOMPENSA EN LA GRANJA (auditoría + conversión)**
> SESIÓN NUEVA — leé FASES_CODE.md y `CASA.md` sección "QUÉ DA CADA DESBLOQUEO". UNA SOLA MISIÓN: hoy casi todas las mejoras de la casa dan solo +stat, y eso hace que reconstruir la granja se sienta plano. 1) Listame TODAS las mejoras actuales de los 9 sectores con lo que dan hoy. 2) Clasificá cada una en los 5 tipos (stat / item inicial / desbloqueo de pool / personaje / regla). 3) Proponé la conversión de al menos 8 mejoras que hoy son "+stat" y quedarían mejor como desbloqueo de pool, item inicial o regla — con el criterio de que cada sector tenga al menos UNA recompensa que no sea números. NO implementes: traeme la tabla y las propuestas, Lau decide. Después de su OK, lo aplicás.

**Cola después (ya diseñadas, en este orden sugerido):**
- Turro rediseñado (Lau genera `turro_poses.png` nuevo — prompt entregado) + regenerar conjunto Turro de vestimenta G para que matchee.
- Etapa C fondo blanco: 13 hojas de personajes + piloto de animación del Granjero (ANIMACIONES.md).
- Mini-fase tipografía (Lau elige: Alegreya + display — ver recordatorio).
- Arte de LA CASA (sesión de diseño Lau+Claude pendiente).
- MODO INFINITO (diseño fino pendiente — ver recordatorio).
- Polish final: mesa de truco animada, música, build exportada.

**Arte menor pendiente de Lau**: cerveza.png (Canva), armas_personaje_2.png (cuernos+fusil), turro_poses.png nuevo.

## RECORDATORIOS PARA FASES FUTURAS

- **MINI-FASE TIPOGRAFÍA (cuando Lau elija las fuentes)**: propuesta — superfamilia Alegreya (OFL, diseñada en Argentina): Alegreya SC para nombres de items/armas en los naipes, Alegreya regular/italic para descripciones y códice, Alegreya Sans para botones/HUD, + una display rústica (Rye/Smokum u otra elegida por Lau, o hecha a mano con Calligraphr) para título del juego, "RONDA X" y pantallas de victoria/derrota. Lau descarga los .ttf a `assets/fonts/` → Code los asigna por rol en el theme de Godot con contorno de tinta sutil, cuidando legibilidad en tamaños chicos (colección/tooltips). Verificar tildes y ñ en todas.

- **15 ITEMS "ROTOS" DESBLOQUEABLES (pedido de Lau, 19/07 — diseñar cuando lo llamemos)**: una tanda de ~15 artefactos deliberadamente PODEROSOS y únicos, por encima de la curva normal, que NO son reliquias de jefe. Cada uno se desbloquea con un logro hecho DENTRO de una run (no comprable, no meta): ej. "matá 200 zombies con una sola arma en una run", "llegá a ronda 15 sin comprar armas", "terminá una run con 6 armas del mismo rango", "activá un escalón 10 de categoría", "ganá sin recibir daño en 5 rondas seguidas". Una vez desbloqueados entran al pool general para siempre (como los artefactos de personaje). Diseño pendiente: los 15 items + sus logros + cómo se muestran en la colección (con su condición visible para perseguirla). Regla: pueden ser fuertes pero cada uno debe seguir teniendo un costo o una condición de build — nunca un "botón de ganar" como fue el Ojo del halcón.
- **MODO INFINITO (pedido de Lau, 17/07 — diseñar en detalle cuando lo llamemos)**: al ganar la ronda 20, opción de seguir en modo infinito ("¿Cuántas rondas aguantás?"). Razón de diseño: las reliquias de los jefes de ronda 20 (Bujía, Reloj) hoy no tienen sentido porque el juego termina ahí — con el infinito, ese drop se vuelve el combustible del endgame. Boceto: spawns y HP enemigos crecen exponencialmente por ronda (sin tope), bosses aleatorios cada 5 rondas, la muerte es inevitable y el score es "ronda máxima alcanzada" (guardada por personaje y dificultad, visible en colección/casa). Recompensas meta escalando para que valga la pena. PENDIENTE DE DISEÑO FINO.

- **Meta-economía por dificultad** (nota de Code en 17.2): los Materiales no escalan con la dificultad. Agregar knob: +15% de drops meta por nivel de dificultad — así subir de dif rinde también en la casa, no solo en desbloqueos. Micro-tarea para una fase futura.
- Si el arranque meta se siente lento jugando: subir `mat_per_wave_slope` un toque.

- **COLA DE ARTE que falta** (lo que hay que generar/subir a `referencias/` para cerrar el juego visualmente; el pipeline ya está listo — es agregar la hoja a `data/art_manifest.json` y correr `python tools/prepare_assets.py --fase11`):
  1. **Cerveza**: ya tiene ícono hecho en Canva (`PROMPTS_CANVA.md`) pero NO está en el repo. Subirlo a `assets/iconos/artefacto_cerveza.png` y listo.
  2. **Items argentinos (16)**: esperan las FOTOS de Lau (mate, termo, choripán, parrilla, asado, fernet, alfajor, dulce de leche, facturas, SUBE, sifón, quiniela, ñoquis, gauchito, baraja de truco, rapé).
  3. **Hoja de armas faltante (10)**: pistola reglamentaria, fusil de asalto, escopeta recortada del 45, cuchilla de carnicero, sartén, gomera, botella rota, bongó, cuernos, pistola láser de laboratorio. (Casi todas son armas de personaje.)
  4. **Vestimenta (57)**: ninguna hoja todavía — 13 conjuntos de personaje + 5 de drop + genéricas.
  5. **Jefes (7)** y **personajes (13)**: siguen con placeholder in-game.
- Verificar si el jugador y los animales del mapa tienen bamboleo (los ENEMIGOS no lo tenían; se hizo en la Fase 11). La Fase 6 lo daba por hecho para los tres.
- Animación de entrada a la tienda (mesa de truco completa con mercader y sonidos) → polish final.
- Música → después del audio placeholder.
- Rango visual en armas dropeadas/fusionadas en el HUD de build.
- Los colores exactos de la UI salen de la foto de naipes de Lau (`referencias/`) cuando la suba.

---
---

# ⬇️ PROMPTS NUEVOS — SIEMPRE AL FINAL DEL ARCHIVO ⬇️
> Regla: los prompts más recientes se agregan ACÁ ABAJO. Pedro baja al final y los encuentra sin buscar.

## 🎯 FASE 23 — ESCALADA POR RONDA Y JUGADOR FRÁGIL (decisiones de Pedro, 20/07)

> SESIÓN NUEVA — leé FASES_CODE.md (esta fase está al final del archivo). UNA SOLA MISIÓN: implementar la escalada por ronda y la fragilidad del jugador. Pedro ya decidió los valores — NO los descubras con bots ni modelos, implementalos y verificá que no rompan nada. git commit "pre-escalada".

**1. EL JUGADOR ES FRÁGIL — HP inicial de ~20** (hoy es mucho más). Tabla por personaje:

| Personaje | HP | Por qué |
|---|---|---|
| Granjero | 20 | la referencia |
| Policía | 22 | chaleco |
| Militar | 24 | entrenado |
| Mujer del granjero | 24 | la resistente, es sustain |
| Carnicero | 26 | mole |
| Vaca asesina | 30 | es una vaca, tanque melee |
| Vagabundo | 18 | curtido pero flaco |
| Abuelo | 18 | viejo pero duro |
| Turro | 18 | calle |
| Científico | 16 | frágil |
| Hippie | 16 | frágil |
| Hijo del granjero | 14 | rápido y frágil, su identidad |
| Bruja | 14 | la más frágil, compensa con suerte |

**IMPORTANTE (decisión de Pedro): NO toques los items que dan +HP máx.** Un item que da +15 HP sigue como está — que sea muy valioso ahora es intencional. Tampoco reescales curación ni armadura salvo que algo quede claramente absurdo (y en ese caso avisá antes de tocarlo).
Objetivo de feel: **3-5 golpes seguidos matan en rondas medias**.

**2. HP DE ENEMIGOS SUBE CADA RONDA** — curva geométrica desde la ronda 1 (no desde la 8): ×1.18 por ronda, en datos. Que la ronda 10 se sienta claramente distinta de la 3.

**3. DAÑO DE ENEMIGOS SUBE CADA RONDA** — más suave que el HP: ×1.06 por ronda, en datos. Que un golpe en ronda 15 duela más que en la 3, sin explotar.

**4. SPAWN SUBE CADA RONDA** — la cantidad escala con su propia pendiente en datos (arrancá con +12% acumulativo por ronda). Verificá FPS en rondas altas.

**5. TOPE DE CHANCE CRÍTICA = 100%**: hoy el rendimiento decreciente topea en 60. Subí el techo a 100 manteniendo el rendimiento decreciente, para que llegar ahí exija una build ENTERA dedicada al crítico y no se junte solo. Verificá que con 100% el daño crítico no rompa el juego; si hace falta, bajá el multiplicador de daño crítico y reportalo.

**6. EL PANEL DE DEBUG DEBE PAUSAR EL JUEGO** al abrirse con F1 y reanudar al cerrarlo. Además: Pedro reporta que algunos sliders no parecen tener efecto — verificá UNO POR UNO que cada slider modifica el valor en runtime y arreglá los que no.

**7. VERIFICACIÓN**: AUTOTEST en dif 1 (ganable pero exigente) + tabla de la curva resultante: HP de enemigo, daño de enemigo y cantidad de spawn en las rondas 1, 5, 10, 15 y 20.

## REPORTE FASE 23 (escalada por ronda + jugador frágil) — IMPLEMENTADO

Valores DECIDIDOS por Pedro, implementados (no descubiertos con bots). Todo data-driven y ajustable desde el panel (F1).

- **1. Jugador frágil — HP por personaje** en `characters.json` (`base_stats.max_hp`): granjero 20, policía 22, militar/mujer 24, carnicero 26, vaca 30, vagabundo/abuelo/turro 18, científico/hippie 16, hijo/bruja 14. **NO** se tocaron items +HP ni curación/armadura (decisión de Pedro). El global `player_hp_mult` se reseteó a **1.0** (Pedro lo había puesto en 0.25 experimentando con el panel; ahora la fragilidad viene del HP por personaje, no de un mult global — habría dado ~5 HP al stackear).
- **2-4. Curvas GEOMÉTRICAS desde la ronda 1** (`wave_manager`, knobs en `run_config`): HP enemigo `hp_late_geom^(w-1)` = **×1.18/ronda** (antes había un knee en r8); daño enemigo `enemy_dmg_geom^(w-1)` = **×1.06/ronda** (antes aditivo); spawn `spawn_geom^(w-1)` = **+12%/ronda** aplicado al intervalo. Las curvas viejas (hp_slope_early, pinch_*, dmg_slope, spawn_per_wave) quedan sin uso.
- **5. Techo de crítico 60 → 100** (`crit_softcap_ceiling`), manteniendo el rendimiento decreciente `eff = 100·raw/(raw+90)`: llegar a 100% exige `raw` enorme (build ENTERA dedicada), no se junta solo. `crit_damage_mult` queda en 1.0 (si con 100% se siente roto, bajalo en el panel).
- **6. Panel**: F1 ahora **PAUSA** al abrir y reanuda al cerrar (recordando el estado previo, para no des-pausar la tienda). **Sliders sin efecto: arreglado** — los de HP/daño/velocidad de enemigo solo se leían al spawnear (los enemigos vivos no cambiaban → "parecía sin efecto"); ahora se aplican también a los enemigos VIVOS al instante (`EnemyPool.debug_scale_active`). Verificado uno por uno que cada slider escribe el valor en runtime (`GM_PANELTEST`, 16 asserts OK). Se agregaron sliders `Daño enem. +/ronda` y `Spawn +/ronda` (reemplaza el viejo spawn_per_wave); `Crit chance techo` llega a 100.

**Tabla de la curva resultante** (enemigo común promedio dif1: base HP 35, base daño 10):

| Ronda | HP mult | HP enemigo | Daño enemigo | Spawn (× vs r1) |
|---|---|---|---|---|
| 1 | 1.00× | 42 | 11.5 | 1.0× |
| 5 | 1.94× | 82 | 14.5 | 1.6× |
| 10 | 4.44× | 188 | 19.4 | 2.8× |
| 15 | 10.15× | 430 | 26.0 | 4.9× |
| 20 | 23.21× | 984 | 34.8 | 8.6× |

**Verificación**: compila y bootea limpio con todos los cambios (`GM_PANELTEST` PASS, que arranca el juego completo). Tabla de curva por fórmula (arriba). **NO** se corrió el AUTOTEST-a-victoria: Godot 4.7 no tiene flag para aislar el `user://` save y Pedro está jugando en paralelo — un test que escriba progresión podría pisar su save. El god-bot además no es oráculo de dificultad (god-mode); la losabilidad real la valida Pedro jugando.

**⚠️ A CALIBRAR POR PEDRO (con el panel)**: el spawn geométrico ×1.12 da **×8.6 a r20** sobre un spawn base ya denso (spawn_rate_mult 2.8 + spawn_late_mult 1.4) → posible caída de FPS en rondas altas. No pude medir FPS sin abrir una ventana que interrumpiera tu partida. Tuneá `spawn_geom` con el slider "Spawn +/ronda" mirando el readout "enemigos activos"; si a r15-20 se dispara/tironea, bajalo (ej. 1.06-1.08). Igual con `hp_late_geom` (×1.18 = HP r20 muy tanque) y `crit_damage_mult` si el crítico al 100% rompe.

---

## 🎯 FASE 24.A — BUGS + AJUSTE DE JEFES (playtesting 20/07)

> SESIÓN NUEVA — leé FASES_CODE.md (esta fase está al final). Contexto bueno: Pedro confirma que **el equilibrio en dificultad 1 quedó perfecto** — no toques la escalada de la Fase 23. Solo esto:

1. **BUG — EL ARMA MAZA NO HACE DAÑO Y NO TIENE IMAGEN IN-GAME**: la maza (flail/maza con cadena) no inflige daño al equiparla y su sprite no aparece en la arena. Diagnosticá ambas cosas (¿su comportamiento orbital no está conectado? ¿le falta el arte o el mapeo?) y arreglalas. Verificá que TODAS las armas hacen daño: test que equipe cada una de las 65 y confirme que inflige daño > 0 a un enemigo de prueba. Reportá si hay más armas rotas además de la maza.

2. **ITEMS CON "?" EN LA TIENDA**: ya no es un bug — es el placeholder funcionando para items SIN ARTE. Lo que necesito: **la lista exacta de qué entidades muestran placeholder porque no tienen imagen** (id + nombre + tipo), para que Pedro genere ese arte. Si además hay alguna que TIENE arte pero no lo muestra, eso sí es bug y hay que arreglarlo — separá las dos listas.

3. **JEFES −10% DE VIDA**: Pedro reporta que el Capataz costó demasiado. Bajá el HP máximo de todos los jefes un 10%. Un solo número, no toques nada más del balance.

4. Verificación: arnés + confirmá que la escalada de la Fase 23 quedó intacta.

---

## 🎯 FASE 24.B — AUDIO: AJUSTES Y SONIDOS NUEVOS (playtesting 20/07)

> SESIÓN NUEVA — leé FASES_CODE.md (al final) y `SONIDOS_DESCARGA.md`. Recordá: **Code no elige sonidos, solo integra**. Los archivos nuevos los descarga Pedro a `referencias_audio/`.

**Ajustes de mezcla (esto sí lo hacés vos, son números):**
1. **SUBIR volumen** de recoger XP y de recoger monedas — quedaron bajos.
2. **BAJAR 15%** el volumen de todas las armas (todas las familias de disparo).
3. **Explosiones**: el sonido actual es malo. Si Pedro descargó uno nuevo, usalo; si no, dejalo anotado como pendiente y avisá.

**Sonido según género del personaje:**
4. Ya existen dos variantes de daño recibido (voz masculina y femenina). Conectalas al **género del personaje jugado**: la Mujer del granjero y la Bruja usan la voz femenina; el resto la masculina. La Vaca: usá la masculina o dejala sin voz, lo que suene mejor (avisá qué elegiste). Que sea un campo en `characters.json` para poder cambiarlo sin tocar código.

**Sonidos nuevos que faltan (Pedro los descarga; integralos cuando estén en `referencias_audio/`):**
5. `no_alcanza.wav` — intentar comprar sin oro suficiente (un "error" corto y suave, nada estridente).
6. `lock.wav` — trabar/destrabar un item en la tienda.
7. `vender.wav` — vender un arma.
8. `combinar.wav` — fusionar dos armas del mismo rango (que se sienta una mejora).
9. `reroll.wav` — rerolear la tienda (barajar).
10. `explosion.wav` — reemplazo del sonido de explosivos.

Si alguno no está descargado al momento de trabajar, dejá el hook listo en el código (que el evento exista y busque el archivo) y anotá cuál falta — así cuando Pedro lo baje, solo hay que copiarlo.

**AGREGADO A LA 24.B — ANIMACIONES DE UI SINCRONIZADAS CON EL SONIDO** (pedido de Pedro, 20/07):
11. **No alcanza el oro**: el botón "Comprar" hace un shake horizontal breve (2-3 sacudidas, ~0.25 s, amplitud chica) EN SINCRONÍA con el sonido `no_alcanza`. Opcional: el contador de oro parpadea en rojo un instante.
12. **Lock**: al trabar/destrabar, la carta hace un pulso de escala corto (crece ~4% y vuelve, ~0.15 s) junto al clic. Si al trabar aparece un candado o marca, que entre con un pop.
13. **Reroll**: las 4 cartas se van y vuelven con una animación breve de "reparto" (salen abajo/costado y entran las nuevas escalonadas ~0.05 s entre carta, total ~0.4 s), en sincronía con el barajado. Es el primer paso hacia la mesa de truco animada de `ESTILO.md`.
14. Regla para las tres: **cortas y sutiles** — la tienda se usa 20 veces por run, una animación larga se vuelve molesta. Que ninguna bloquee el input (poder seguir clickeando mientras corre).

---

## 🎯 FASE 25 — ETAPA C: LOS 13 PERSONAJES CON SUS POSES (el arte ya está)

> SESIÓN NUEVA — leé FASES_CODE.md (al final) y `ANIMACIONES.md` completo. UNA SOLA MISIÓN: reemplazar la silueta dibujada por código por los sprites reales de los personajes, con su sistema de animación. git commit "pre-personajes".

1. **Las hojas de poses están en `referencias/`** con el nombre `<personaje>_poses.png` (granjero, hijo, policia, vaca, mujer, cientifico, vagabundo, militar, hippie, abuelo, carnicero, bruja, turro). Cada hoja tiene 4 poses en fila: **1 idle · 2 caminata · 3 caminata (variante) · 4 daño**. Recortalas con el pipeline de fondo ganador (flood-fill + bolsillos + decontaminación) → `assets/sprites/personaje_<id>_{idle,walk_a,walk_b,hurt}.png`. Si alguna hoja no está, ese personaje queda con la silueta actual y lo reportás.

2. **Sistema de animación** (está diseñado en `ANIMACIONES.md`): máquina de estados mínima — `idle ↔ move` según velocidad, `hurt` como interrupción breve (~0.2 s) con retorno automático al estado anterior. El movimiento procedural existente (bamboleo, inclinación, squash, flash) se APILA encima del frame, no lo reemplaza.

3. **TRUCO DEL PASO ESPEJADO**: en varias hojas las dos poses de caminata salieron casi iguales. Usá `walk_a` + su ESPEJO HORIZONTAL como los dos pasos del ciclo (el espejo intercambia la pierna adelantada y no se nota a escala de juego). La pose 3 queda como microvariación opcional o se descarta.

4. **La VACA tiene poses propias** (parada / trote / embestida / daño): mapeá la 3 a su embestida, que se muestre cuando está cargando.

5. **Fallback**: si a un personaje le falta alguna pose, que use la que haya con puro procedural. El juego nunca se rompe por arte faltante.

6. **Escala y coherencia**: los personajes deben verse del tamaño correcto al lado de los zombies (ni gigantes ni enanos), con su sombra de contacto y el outline unificador.

7. Al terminar: contact sheet de los 13 sobre fondo oscuro + capturas in-game del Granjero quieto, caminando y recibiendo daño + arnés + SAVETEST.

## REPORTE FASE 25 (los 13 personajes con sus poses) — IMPLEMENTADO

Reemplazada la silueta dibujada por código por los SPRITES REALES de los 13 personajes con máquina de estados de animación. La silueta queda como fallback (arte faltante nunca rompe el juego).

**1. Recorte (13/13 hojas).** `tools/prepare_assets.py --chars` (nuevo `build_characters()`): pipeline de fondo GANADOR = flood-fill desde bordes (`cream_alpha`) + decontaminación del halo (`_decontaminate` dentro de `_finish`) + bolsillos de crema encerrados (`_remove_bg_pockets`). Cada hoja `<personaje> poses.png` (1408×768) se divide en 4 bandas por los 3 huecos verticales más anchos (`_four_bands`, robusto ante bandas de ancho desigual) y las 4 poses se pegan en un **lienzo común anclado a los pies** (misma escala + mismo contacto con el piso en todas) para que el swap de textura del ciclo de caminata no haga saltar el tamaño. Salida: `assets/sprites/personaje_<id>_{idle,walk_a,walk_b,hurt}.png` (52 PNGs). Los claros legítimos (delantal del carnicero, guardapolvo del científico, cuerpo de la vaca) se conservan; solo se matan bolsillos crema chatos e indistinguibles del fondo.

**2. Sistema de animación** (`scripts/fx/actor_gfx.gd` reescrito, `player.gd`): el nodo `$Gfx` ahora muestra un `Sprite2D` con el shader unificador de los enemigos (`actor_art.gdshader`: contorno oscuro + flash + tint). Máquina de estados mínima en `player._animate`: `idle ↔ move` según `velocity`; `hurt` como interrupción breve (`HURT_TIME` 0.2 s, seteada en `take_damage`) que vuelve sola al estado anterior. El **procedural existente** (bamboleo, inclinación, squash, flash de golpe) se **apila encima** del frame — se aplica al nodo `$Gfx`, el sprite vive adentro.

**3. Ciclo de caminata.** Las hojas salieron con dos pasos REALES distintos (no casi-iguales como se temía), así que `move` alterna `walk_a ↔ walk_b` por medio ciclo de bamboleo. El **paso espejado** (walk_a + su espejo) queda implementado como **fallback** para cuando un personaje no tenga `walk_b` (`ActorGfx.set_pose(pose, mirror)`), respetando la regla de "nunca se rompe por arte faltante".

**4. Vaca** (caso especial, `_is_cow`): sus poses son de perfil y su pose 3 es la **EMBESTIDA**, no un paso. `move` usa solo `walk_a` (trote); `walk_b` se muestra cuando está cargando (`_embestida_cd > 0`). Como la artista la dibujó mirando a la izquierda y el motor toma "sin espejar = mira a +x", sus poses de perfil (walk_a/walk_b/hurt) se **pre-espejan** al recortar (`CHAR_FLIP`) para que trote/embista hacia donde se mueve.

**5. Escala y coherencia.** El arte del jugador mide `2·14·2.2 ≈ 62 px` (radio de colisión 14, oversize 2.2), un pelo más que el caminante común (~55 px) para leerse como protagonista sin ser gigante. Sombra de contacto dimensionada al ancho real del sprite (`Fx.add_shadow`) y outline unificador del shader. Verificado in-game al lado de un caminante: coherente.

**6. Verificación.**
- **Contact sheet** de los 13 sobre fondo oscuro: `capturas_fase25/contact_personajes.png` (todos limpios, sin halo crema).
- **Capturas in-game del Granjero** quieto / caminando / recibiendo daño + escala vs zombie: `capturas_fase25/granjero_{idle,walk,hurt,scale}.png` (hook `GM_CHARSHOT`; `GM_CHAR` fuerza el personaje). Idem vaca: `vaca_*.png`.
- **Arnés**: `GM_SAVETEST` OK (persistencia + recuperación-corrupción), `GM_INTEGRITY` limpio (los 6 `no_icon` son placeholders pre-existentes, ninguno de personaje), `GM_WEAPONTEST` sin errores de script. Boot y arena renderizan sin errores con el arte nuevo.

**Import**: las 52 texturas se importaron con la misma config que los enemigos (compress 0, sin mipmaps). El look pixelado sale del SubViewport HD-2D, no de filtro por textura.

---

## 🎯 FASE 26 — EL LIVING COMO MENÚ PRINCIPAL (Fase A: la sala y los hotspots)

> SESIÓN NUEVA — leé FASES_CODE.md (al final) y `MENU_Y_NAVEGACION.md` completo. UNA SOLA MISIÓN: convertir la ilustración del living en el hub navegable del juego. git commit "pre-living".

**0. LA IMAGEN**: está en `referencias/living_base.png` (o el nombre que tenga la ilustración del living: interior de casa de campo, chimenea encendida al centro, biblioteca a la izquierda, pared de cuadros, sillón, ventana a la derecha con el granero afuera, radio sobre el mueble, mesa con mate y termo). **NO la edites ni regeneres** — Pedro la aprobó tal cual.

**1. BORRAR LA MARCA DE AGUA**: abajo a la derecha hay un logo del generador de IA. Borralo por script clonando la textura adyacente (piso/madera). Verificá con un zoom que no queda parche visible. Si no queda limpio, avisá y lo tapamos con un elemento de UI en esa esquina.

**2. EL LIVING ES EL FONDO DEL MENÚ**: la ilustración ocupa toda la pantalla (escalada a la resolución, respetando proporción, con crop suave si hace falta). Reemplaza la pantalla de casa actual.

**3. LOS 4 HOTSPOTS** (zonas clicables sobre la imagen, definidas por rectángulos en un JSON de datos para poder ajustarlos sin tocar código):

| Zona de la imagen | Lleva a | Etiqueta al pasar el mouse |
|---|---|---|
| **La ventana** (derecha, se ve el granero) | Mapa de la granja / sectores | "LA GRANJA" |
| **La puerta del borde derecho** (la del picaporte) | Salir a jugar (personaje → dificultad) | "SALIR A PELEAR" |
| **La biblioteca** (izquierda) | Colección / códice | "COLECCIÓN" |
| **La radio** (sobre el mueble, derecha) | Opciones | "OPCIONES" |

**4. FEEDBACK VISUAL DE LOS HOTSPOTS** (importante — las zonas no están señalizadas en el dibujo): al pasar el mouse por encima, la zona se ilumina con un resplandor cálido suave (o un contorno de tinta) y aparece su etiqueta en tipografía Rye, grande y legible. Al hacer click, un pequeño pulso + sonido. Que sea imposible no darse cuenta de que son interactivos. Si te parece necesario, agregá un ícono chiquito y discreto en cada zona (una flecha, una lupa) — mostrámelo en captura y Pedro decide.

**5. HUD DEL LIVING**: arriba, los recursos (Materiales, Semillas, Reliquias y, si existen, Chapa/Hueso/Ceniza) en Cabin Condensed sobre un fondo semitransparente. Abajo a la izquierda: "Próximo desbloqueo: [nombre] — XX%" con barrita.

**6. NAVEGACIÓN**: ESC vuelve atrás desde cualquier pantalla; desde el living, ESC pregunta si querés salir del juego. Transiciones de 0.2-0.3 s (fundido). Las pantallas a las que llevan los hotspots pueden seguir siendo las actuales por ahora — esta fase es el living y su navegación, no rediseñar lo que hay del otro lado.

**7. NO INCLUIR EN ESTA FASE** (van en la Fase B): el perro, los retratos en los cuadros, ni ningún elemento dinámico según progreso. La biblioteca queda fija con sus libros — es solo un botón para entrar a la colección.

**8. Al terminar**: capturas del living con cada hotspot resaltado + arnés + SAVETEST.

## REPORTE FASE 26 (el living como menú principal) — IMPLEMENTADO

La pantalla de casa (botones) se reemplazó por la ilustración del living como HUB navegable. Toda la meta-progresión previa (personaje/dificultad, sectores, colección) ahora cuelga de 4 hotspots sobre el dibujo.

**0-1. Imagen + marca de agua.** Fuente: `referencias/living base.jpeg` (1024×572). La estrellita del generador IA (esquina inferior derecha, ~img x915-950 y465-500, sobre el montículo de piso) se borró por script clonando la textura de abajo (dy=+56) con blend de bordes afeaturado — verificado con zoom, sin parche visible. Export a `assets/ui/living_bg.png` (**no** se editó la ilustración; solo se tapó el logo).

**2. Fondo del menú.** `House.tscn`: `Bg` = TextureRect con `living_bg.png` a pantalla completa, `KEEP_ASPECT_COVERED` (recorte suave ~4px horizontales; los aspectos 1.79 vs 1.78 casi coinciden). Reemplaza el `ColorRect`/`Polygon2D` dibujados.

**3. Hotspots (JSON).** `data/living_hotspots.json`: 4 rects en coords de pantalla (1280×720) con `label`, `action` y color de `glow` — ajustables sin tocar código. ventana→`sectores` (LA GRANJA), puerta del picaporte→`pelear` (SALIR A PELEAR), biblioteca→`coleccion` (COLECCIÓN), radio→`opciones` (OPCIONES).

**4. Feedback visual.** Cada hotspot es un `Button` transparente (da foco de teclado/joystick + hover gratis) con un `Panel` de resplandor (StyleBoxFlat: relleno cálido translúcido + borde + sombra del color del glow) y un `Label` en **Rye** con contorno de tinta. Al hover/foco el glow y la etiqueta suben de alpha (lerp en `_process`, sin tweens sueltos). Al click: `Audio.play_event("combinar")` + pulso de escala del glow. Imposible no notar que son interactivos.

**5. HUD.** Recursos arriba-derecha (Cabin Condensed) sobre panel semitransparente. Abajo-izquierda "Próximo desbloqueo: [personaje] — XX%" con `ProgressBar` (primer personaje bloqueado; % por challenge o sector construido).

**6. Navegación.** `_unhandled_key_input` con `ui_cancel` (ESC): si hay overlay abierto lo cierra; en el living, abre confirmación "¿Salir del juego?". Fundido de entrada 0.25s (`Fade` ColorRect) y a negro al lanzar la run; overlays con fade de 0.2s. Los hotspots abren las pantallas EXISTENTES (sectores/colección) — no se rediseñó lo del otro lado.

**Overlays nuevos**: SALIR A PELEAR (retrato del personaje con su sprite de Fase 25 + pasiva + arma + HP + categorías, grilla de personajes con bloqueados en gris, fila de dificultad con candados, botón EMPEZAR → `_on_play`) y OPCIONES (Audio: Master/SFX/Música/Ambiente por `AudioServer` bus; Video: pantalla completa; persistidos en `SaveManager.data["settings"]` y reaplicados al bootear).

**7. Fuera de alcance (Fase B)**: perro, retratos en los cuadros, biblioteca dinámica según progreso — no incluidos.

**Compat tests**: los hooks GM_* siguen funcionando. Nuevo guard `house_local_shot` para que las capturas que se quedan en el living (GM_HOUSESHOT/GM_LIVINGSHOT/GM_CODEX/GM_SECTORSHOT) no naveguen a la arena aunque `capture.ps1` haya seteado `GM_SHOT`. Nuevo `GM_LIVINGSHOT` captura el living limpio + cada hotspot resaltado + ambos overlays. `GM_CHAR` fuerza el personaje.

**8. Verificación.** Capturas: `capturas_fase26/living_{limpio,0,1,2,3}.png` (living + 4 hotspots resaltados) y `living_ovl_{pelear,opciones}.png`. Arnés: `GM_SAVETEST` OK, `GM_DMGTEST` OK (confirma el boot House→arena con la casa nueva), boot limpio.

---

# 📋 COLA DE CODE — ACTUALIZADA 21/07

**Estado**: el juego está completo, balanceado (dif 1 confirmada por Pedro) y con el living funcionando como menú. Lo que queda es contenido visual y pulido.

**En orden sugerido:**

1. **FASE 27 — El mapa de la granja (Fase C del menú)** ← esperar a que Pedro suba `referencias/mapa_granja.png`
   > SESIÓN NUEVA — leé FASES_CODE.md (al final) y `MENU_Y_NAVEGACION.md` (pantalla [5]) + `GRANJA_SECTORES.md`. UNA SOLA MISIÓN: la pantalla del mapa de la granja, a la que lleva la ventana del living. La ilustración está en `referencias/mapa_granja.png` (vista del campo con las estructuras separadas). Borrale la marca de agua del generador si tiene, ponela como fondo, y montá **8 hotspots** (uno por sector: Defensas, Taller, Cocina, Huerta, Ropero, Altarcito, Biblioteca, Sótano) con el mismo sistema de la Fase 26 (rects en JSON, glow + etiqueta al hover, sonido al click). Cada uno abre la pantalla del sector con sus mejoras (la que ya existe). Los sectores no reconstruidos se muestran grisados con su costo; los bloqueados con candado y su requisito. ESC vuelve al living. Capturas de los 8 hotspots + arnés.

2. **FASE 28 — Fase B del living: elementos dinámicos** ← esperar `referencias/perro.png` y `referencias/retratos_personajes.png`
   > SESIÓN NUEVA — leé FASES_CODE.md (al final). UNA SOLA MISIÓN: los elementos del living que aparecen según el progreso, como capas encima de la ilustración (no editar la imagen base). 1) **El perro**: recortá `referencias/perro.png` y mostralo echado cerca del fuego SOLO si la mejora "Perro guardián" de Defensas está comprada. 2) **Los retratos**: recortá los 13 de `referencias/retratos_personajes.png` y colocá cada uno en un marco vacío de la pared, visible SOLO si ese personaje está desbloqueado. Posiciones de perro y de cada marco en un JSON ajustable. La biblioteca queda fija (decisión de Pedro). Captura con 0 personajes y con varios desbloqueados + arnés.

3. **FASE 29 — Pantalla de título** (no necesita arte nuevo: usa el concept del mapa de la arena que ya existe)
   > SESIÓN NUEVA — leé `MENU_Y_NAVEGACION.md` pantalla [1]. Pantalla de título con "GRANJA MUERTA" en Smokum sobre el concept de la granja al atardecer, humo de chimenea animado y opciones JUGAR / OPCIONES / SALIR en Rye. Es lo primero que se ve al abrir el juego.

4. **FASE 30 — Pantalla de fin de run** (`MENU_Y_NAVEGACION.md` pantalla [8]): título en Rye (¡VICTORIA! / MORISTE), resumen de la run, recompensas entrando animadas de a una con su sonido, botones VOLVER A LA CASA y REINTENTAR.

**Pendientes viejos que siguen en pie** (revisar antes de darlos por muertos): 22.C (fragilidad — probablemente cubierta por la Fase 23), 21.D (sonidos que faltaban — cubierta por 24.B), 20.A/20.B/20.C (stat Dificultad, materiales de late-game y tipos de recompensa de la granja: SIGUEN PENDIENTES y son contenido real).

**Diseño pendiente con Claude (no con Code)**: los 15 items rotos desbloqueables por logros, y el modo infinito.

**AGREGADO A LA FASE 27 — mapeo de sectores y estado "no reconstruido"** (Pedro ya subió `referencias/mapa_granja.png`, aprobada):

Mapeo de hotspots sobre la ilustración (vista del campo al atardecer, casa iluminada al centro):
| Elemento del dibujo | Sector |
|---|---|
| Cerco de madera del patio central | **Defensas** |
| Cobertizo abierto con herramientas (arriba a la derecha) | **Taller** |
| Construcción con chimenea humeante y fuego encendido (derecha) | **Cocina** |
| Huerta con verduras en hileras (abajo a la derecha) | **Huerta** |
| Cobertizo chico con ropa colgada (esquina inferior derecha) | **Ropero** |
| Altarcito con velas y cintas rojas (abajo a la izquierda) | **Altarcito** |
| Puertas de sótano en el suelo (a la izquierda de la casa) | **Sótano** |
| Granero grande (izquierda) | **Biblioteca** |
| La casa iluminada del centro | volver al Living (no es sector) |

**ESTADO "NO RECONSTRUIDO" — CON ARTE DE RUINAS (corrige la instrucción anterior)**

⚠️ Esto **reemplaza** lo que decía antes sobre "oscurecer por código". Pedro está generando arte de ruinas real.

La ilustración `mapa_granja.png` representa la granja **COMPLETA y reconstruida**. Cada sector que el jugador todavía NO reconstruyó se **tapa con su ilustración en ruinas**, que va como sprite encima del mapa:

✅ **LAS 8 YA ESTÁN EN `referencias/`** (27/07). Ojo con los nombres reales: tienen **espacios** y extensiones mezcladas (.jpg/.jpeg), y una dice "ruinas" en plural. Usá estos exactos:

| Archivo real en `referencias/` | Sector que tapa |
|---|---|
| `ruina granero.jpg` | Biblioteca |
| `ruina cerco.jpg` | Defensas |
| `ruina taller.jpg` | Taller |
| `ruina cocina.jpg` | Cocina |
| `ruina huerta.jpg` | Huerta |
| `ruinas ropero.jpg` | Ropero |
| `ruina altarcito.jpg` | Altarcito |
| `ruina sotano.jpeg` | Sótano |

⚠️ Son **JPG**, así que el fondo crema NO es de un solo color plano: tiene ruido de compresión. El flood-fill tiene que ir **con tolerancia** (no igualdad exacta) y hay que limpiar el halo de artefactos alrededor del contorno negro.

**Cómo implementarlo:**

1. **Recorte de fondo**: cada imagen viene con fondo crema liso. Pasala por el pipeline que ya existe (`tools/prepare_assets.py`: flood-fill desde los bordes + `_remove_bg_pockets` para los huecos internos —estas ruinas tienen MUCHOS huecos entre las tablas, el interior tiene que quedar transparente— + descontaminación de color en el borde). Guardá el resultado en `assets/ui/ruinas/`. **Ojo con la marca de agua**: estas imágenes traen una estrellita del generador IA abajo a la derecha, sobre el fondo crema. El flood-fill puede dejarla flotando como un sprite suelto — descartá todo componente conectado que no toque al objeto principal (quedate solo con el blob más grande) antes de exportar.
2. **Posición y escala en JSON**: agregá a `data/living_hotspots.json` (o un `farm_map.json` nuevo) un bloque por sector con `ruin_texture`, `ruin_pos`, `ruin_scale` y `ruin_z`. Tiene que ser ajustable sin tocar código, porque el calce fino lo vamos a corregir mirando capturas.
3. **Regla de calce**: la ruina debe **cubrir por completo** la estructura sana del fondo. Si queda chica y se asoma la original, agrandá la escala hasta taparla — es preferible que la ruina sea un poco más grande a que se vea el borde de la construida.
4. **Sin arte todavía**: si un `ruina_*.png` no existe en la carpeta, caé al plan B para ESE sector — recorte de la zona del mapa oscurecido y desaturado (`modulate` gris azulado), con las luces apagadas. Nunca crashees por falta de archivo.
5. **Al reconstruir**: la ruina se desvanece (fade 0.4s) dejando ver la estructura sana del mapa base, con su sonido. Si el sector tiene luz propia (fuego de la Cocina, velas del Altarcito, ventanas de la casa), esa luz solo se ve una vez reconstruido — podés lograrlo con un sprite de glow aditivo suave encima, opcional.
6. **Costo flotante**: encima de cada sector en ruinas, el costo de reconstrucción en Cabin Condensed sobre un panel oscuro translúcido; los bloqueados, con candado y el requisito.

**Verificación obligatoria**: capturas del mapa con TODOS los sectores en ruinas, con TODOS reconstruidos, y con una mezcla (4 y 4). Si alguna ruina no calza bien, no la arregles a ojo en código: reportá en el resumen qué sector desalinea y qué valores probaste.

---

**AGREGADO A LA FASE 28 — los retratos van DENTRO de los marcos existentes**

Los marcos de madera de la pared del living **ya están pintados en `living_bg.png` y están vacíos** (hay ~13, de tamaños y orientaciones distintas). NO se dibujan marcos nuevos ni se edita la imagen base.

1. **Mapear los marcos**: creá `data/living_marcos.json` con un rect por marco = el **rectángulo INTERIOR** (el hueco oscuro, sin la madera), en coords de pantalla 1280×720. Sacalos midiendo sobre `living_bg.png`. Numeralos de arriba-izquierda a abajo-derecha y asigná qué personaje va en cada uno (orden fijo, definilo vos y dejalo en el JSON para poder cambiarlo).
✅ **ARTE LISTO** (27/07): `referencias/retrato personajes.jpg` (la hoja), `referencias/retrato turro.jpg` (el reemplazo suelto) y `referencias/perro.jpg`. Nombres con espacios y en JPG — mismo cuidado con el flood-fill por tolerancia.

2. **Recorte de la hoja**: `referencias/retrato personajes.jpg` trae bustos **cuadrados, sin marco**, sobre fondo crema, en 3 filas (4 / 6 / 4 = **14 recortes**). Recortalos con el pipeline de siempre (flood-fill + descontaminación) y guardalos como `assets/ui/retratos/retrato_<id>.png`. Descartá cualquier componente suelto (marca de agua del generador).
   **Orden de lectura** (izq→der, arriba→abajo): granjero, hijo, policía, vaca · mujer, científico, vagabundo, militar, hippie, **hippie DUPLICADO (descartar el 2º)** · abuelo, carnicero, bruja, **turro OBSOLETO (descartar)**.
   **El turro va aparte**: usá `referencias/retrato_turro.png` (imagen suelta, un solo busto) e ignorá el último de la hoja. Si `retrato_turro.png` todavía no existe, dejá ese marco vacío y avisá — no uses el de la hoja.
3. **Colocación**: cada retrato se escala en modo **COVER** sobre el rect interior de su marco (recorta lo que sobra, nunca deforma) y se **clipea al rect** para que no tape la madera. Como los bustos son cuadrados y la cara está centrada, recortar por los costados no molesta.
4. **Ambientación**: aplicá un `modulate` cálido y oscuro (aprox. `Color(0.82, 0.74, 0.62)`) para que no salten como stickers sobre un living en penumbra. Ajustable en el JSON.
5. **Visibilidad**: un retrato se ve SOLO si su personaje está desbloqueado. Los marcos sin desbloquear quedan vacíos tal como están en la ilustración — eso ES la barra de progreso visual, no les pongas silueta ni "?".
6. **Si sobran marcos** respecto de los personajes, los de más quedan vacíos siempre. Si faltan marcos, reportalo — no achiques ni superpongas.
7. **Hover opcional**: si un marco tiene retrato, al pasar el mouse mostrá el nombre del personaje en Vollkorn SC con el mismo estilo de etiqueta de la Fase 26.

**Verificación**: captura con 0 personajes desbloqueados, con 5 y con los 13. En la de 13 no puede quedar ningún retrato pisando la madera del marco ni asomándose fuera.

---

# 🆕 FASE 27.B — CERRAR EL ARTE FALTANTE (fase corta, va después de la 27)

> SESIÓN NUEVA — leé el final de `FASES_CODE.md`. UNA SOLA MISIÓN, corta: integrar las últimas 3 piezas de arte que faltaban, para que NINGUNA entidad del juego quede sin ícono.
>
> 1. **`referencias/cerveza.jpg`** → ícono del item "cerveza" (VICIOS). Es una imagen suelta, un solo objeto.
> 2. **`referencias/armas personaje 2.jpg`** → hoja con 2 armas: **cuernos** (arma inicial de la Vaca) y **fusil de asalto** (arma inicial del Militar). Recortá las dos y asignalas a esas armas.
>
> Son JPG con fondo crema: el flood-fill tiene que ir con tolerancia, no por igualdad exacta de color, y hay que limpiar el halo de compresión alrededor del contorno negro. Descartá la marca de agua del generador (componente conectado suelto).
>
> **Verificación obligatoria**: corré el test que recorre TODAS las entidades (armas, artefactos, vestimenta, items) y reportá cuáles siguen sin textura. La lista tiene que quedar en **cero**, o si queda alguna, decime exactamente cuál y por qué. Captura de la tienda mostrando la cerveza, y captura de la Vaca y el Militar con su arma equipada.

---
---

# 🔴 COLA REORGANIZADA — 27/07 (ESTAS VERSIONES MANDAN)

**Todo lo escrito más arriba sobre las Fases 27 y 28 queda como material de consulta. Lo que se manda a Code es lo de acá abajo: UNA misión por sesión, cortas, sin mezclar navegación con arte.**

Arte disponible en `referencias/` (⚠️ nombres **con espacios**, formato **JPG**):
`mapa granja.jpg` · `ruina granero.jpg` · `ruina cerco.jpg` · `ruina taller.jpg` · `ruina cocina.jpg` · `ruina huerta.jpg` · `ruinas ropero.jpg` · `ruina altarcito.jpg` · `ruina sotano.jpeg` · `retrato personajes.jpg` · `retrato turro.jpg` · `perro.jpg` · `cerveza.jpg` · `armas personaje 2.jpg`

**Regla de recorte para TODAS**: son JPG, el fondo crema tiene ruido de compresión. Flood-fill desde los bordes **con tolerancia** (no igualdad exacta de color), remoción de huecos internos, descontaminación del halo alrededor del contorno negro, y descarte de todo componente conectado suelto (la estrellita del generador IA).

---

## ▶️ FASE 27 — EL MAPA DE LA GRANJA (solo navegación, sin ruinas)

> SESIÓN NUEVA — leé el final de `FASES_CODE.md` (sección "COLA REORGANIZADA"), `MENU_Y_NAVEGACION.md` pantalla [5] y `GRANJA_SECTORES.md`.
>
> UNA SOLA MISIÓN: la pantalla del **mapa de la granja**, a la que se llega desde la ventana del living. Nada de ruinas en esta fase: eso es la 27.B. Acá solo el fondo y la navegación.
>
> 1. **Fondo**: `referencias/mapa granja.jpg`. Borrá la marca de agua del generador (estrellita, esquina inferior derecha) clonando la textura de al lado, como hiciste con el living. Exportá a `assets/ui/farm_map.png` y ponelo a pantalla completa con `KEEP_ASPECT_COVERED`.
> 2. **8 hotspots**, con el mismo sistema de la Fase 26 (rects en JSON de coords 1280×720, `Button` transparente + `Panel` de glow + `Label` en Rye con contorno, hover/foco por lerp, sonido al click). Archivo `data/farm_hotspots.json`, ajustable sin tocar código.
>
> | Elemento del dibujo | Sector |
> |---|---|
> | Cerco de madera del patio central | Defensas |
> | Cobertizo abierto con herramientas (arriba a la derecha) | Taller |
> | Construcción con chimenea humeante (derecha) | Cocina |
> | Huerta con verduras en hileras (abajo a la derecha) | Huerta |
> | Cobertizo chico con ropa colgada (esquina inferior derecha) | Ropero |
> | Altarcito con velas y cintas rojas (abajo a la izquierda) | Altarcito |
> | Puertas de sótano en el suelo (a la izquierda de la casa) | Sótano |
> | Granero grande (izquierda) | Biblioteca |
> | La casa iluminada del centro | volver al Living (no es sector) |
>
> 3. Cada hotspot abre la **pantalla de sector que YA existe**, con sus mejoras. No rediseñes nada del otro lado.
> 4. Los sectores **bloqueados** (piden Reliquias o dificultad alta) se muestran con candado y su requisito al hacer hover. Los no reconstruidos, con su **costo flotando encima** (Cabin Condensed sobre panel oscuro translúcido).
> 5. **ESC vuelve al living.** Fundido de 0.25 s al entrar y al salir. Navegable con teclado y joystick, no solo mouse.
> 6. **HUD de recursos** arriba a la derecha, igual que en el living.
>
> **Verificación**: captura del mapa limpio y una por cada hotspot resaltado (9 en total), más el arnés `GM_SAVETEST` y boot limpio. Si algún rect no calza con el dibujo, no lo tapes: reportá cuál y qué valores probaste.

---

## ▶️ FASE 27.B — LAS RUINAS SOBRE EL MAPA (solo arte, va después de la 27)

> SESIÓN NUEVA — leé el final de `FASES_CODE.md` (sección "COLA REORGANIZADA"). La Fase 27 ya dejó el mapa funcionando con sus 8 hotspots.
>
> UNA SOLA MISIÓN: que los sectores **no reconstruidos** se vean en ruinas.
>
> La ilustración del mapa muestra la granja **COMPLETA**. Cada sector que el jugador todavía no reconstruyó se **tapa con su ilustración en ruinas**, que va como sprite encima del fondo. La imagen base NO se edita.
>
> | Archivo en `referencias/` | Sector que tapa |
> |---|---|
> | `ruina cerco.jpg` | Defensas |
> | `ruina taller.jpg` | Taller |
> | `ruina cocina.jpg` | Cocina |
> | `ruina huerta.jpg` | Huerta |
> | `ruinas ropero.jpg` | Ropero |
> | `ruina altarcito.jpg` | Altarcito |
> | `ruina sotano.jpeg` | Sótano |
> | `ruina granero.jpg` | Biblioteca |
>
> 1. **Recorte**: aplicá la regla de recorte de la cabecera de esta sección. Estas ruinas tienen **muchos huecos entre las tablas**: el interior tiene que quedar transparente, no relleno crema. Guardá en `assets/ui/ruinas/`.
> 2. **Posición y escala en JSON**: `ruin_texture`, `ruin_pos`, `ruin_scale`, `ruin_z` por sector, en el mismo `data/farm_hotspots.json`. Ajustable sin tocar código, porque el calce fino lo corregimos mirando capturas.
> 3. **Regla de calce**: la ruina debe **cubrir por completo** la estructura sana del fondo. Si queda chica y se asoma la original, agrandá la escala. Es preferible que sobre a que se vea el borde de la construida.
> 4. **Al reconstruir**: la ruina se desvanece (fade 0.4 s) dejando ver la estructura sana, con su sonido. Si el sector tiene luz propia (fuego de la Cocina, velas del Altarcito), esa luz solo aparece una vez reconstruido — sprite de glow aditivo suave encima, opcional.
> 5. **Sin archivo**: si falta un `ruina *.jpg`, caé para ESE sector al plan B — recorte de la zona oscurecido y desaturado (`modulate` gris azulado). Nunca crashees por falta de archivo.
>
> **Verificación**: capturas con TODOS los sectores en ruinas, con TODOS reconstruidos, y con una mezcla (4 y 4). Si alguna ruina no calza, reportá cuál y qué valores probaste — no la fuerces a ojo.

---

## ▶️ FASE 27.C — CERRAR EL ARTE DE ITEMS (fase corta, independiente)

> SESIÓN NUEVA — leé el final de `FASES_CODE.md` (sección "COLA REORGANIZADA").
>
> UNA SOLA MISIÓN, corta: integrar las últimas 3 piezas de arte, para que NINGUNA entidad del juego quede sin ícono.
>
> 1. **`referencias/cerveza.jpg`** → ícono del item **cerveza** (VICIOS). Imagen suelta, un solo objeto.
> 2. **`referencias/armas personaje 2.jpg`** → hoja con 2 armas: **cuernos** (arma inicial de la Vaca) y **fusil de asalto** (arma inicial del Militar). Recortá las dos y asignalas.
>
> Aplicá la regla de recorte de la cabecera de esta sección.
>
> **Verificación obligatoria**: corré el test que recorre TODAS las entidades (armas, artefactos, vestimenta, items) y reportá cuáles siguen sin textura. La lista tiene que quedar en **cero**; si queda alguna, decime exactamente cuál y por qué. Captura de la tienda mostrando la cerveza, y captura de la Vaca y del Militar con su arma equipada.

---

## ▶️ FASE 28 — EL LIVING VIVO: RETRATOS Y PERRO

> SESIÓN NUEVA — leé el final de `FASES_CODE.md` (sección "COLA REORGANIZADA").
>
> UNA SOLA MISIÓN: los elementos del living que aparecen según el progreso, como **capas encima** de la ilustración. La imagen base `living_bg.png` NO se edita nunca.
>
> ### A) Los retratos
> Los marcos de madera de la pared **ya están pintados y vacíos** (hay ~13, de tamaños y orientaciones distintas). No se dibujan marcos nuevos.
>
> 1. **Mapear los marcos**: creá `data/living_marcos.json` con un rect por marco = el **rectángulo INTERIOR** (el hueco oscuro, sin la madera), en coords 1280×720, midiendo sobre `living_bg.png`. Numeralos de arriba-izquierda a abajo-derecha y asigná qué personaje va en cada uno (orden fijo, editable en el JSON).
> 2. **Recorte de la hoja**: `referencias/retrato personajes.jpg` trae bustos cuadrados **sin marco** sobre fondo crema, en 3 filas (4 / 6 / 4 = **14 recortes**).
>    **Orden de lectura** (izq→der, arriba→abajo): granjero, hijo, policía, vaca · mujer, científico, vagabundo, militar, hippie, **hippie DUPLICADO (descartar el 2º)** · abuelo, carnicero, bruja, **turro OBSOLETO (descartar)**.
>    **El turro va aparte**: usá `referencias/retrato turro.jpg` (imagen suelta) e ignorá el último de la hoja.
>    Guardá como `assets/ui/retratos/retrato_<id>.png`.
> 3. **Colocación**: cada retrato se escala en modo **COVER** sobre el rect interior de su marco (recorta lo que sobra, **nunca deforma**) y se **clipea al rect** para no tapar la madera. Los bustos son cuadrados y la cara está centrada, así que recortar por los costados no molesta.
> 4. **Ambientación**: `modulate` cálido y oscuro (aprox. `Color(0.82, 0.74, 0.62)`) para que no salten como calcomanías sobre un living en penumbra. Ajustable en el JSON.
> 5. **Visibilidad**: un retrato se ve SOLO si su personaje está desbloqueado. Los marcos sin desbloquear quedan **vacíos** tal como están en la ilustración — eso ES la barra de progreso visual: no les pongas silueta ni "?".
> 6. Si **sobran marcos**, los de más quedan vacíos siempre. Si **faltan**, reportalo: no achiques ni superpongas.
> 7. **Hover opcional**: si un marco tiene retrato, mostrá el nombre del personaje en Vollkorn SC con el estilo de etiqueta de la Fase 26.
>
> ### B) El perro
> Recortá `referencias/perro.jpg` y mostralo echado cerca del fuego, **solo si la mejora "Perro guardián" de Defensas está comprada**. Posición y escala en el mismo JSON. Un bamboleo muy leve de respiración (escala vertical ±1%, 3 s de ciclo) alcanza para que no parezca una calcomanía.
>
> La biblioteca queda **fija** (decisión de Pedro): no la hagas incremental.
>
> **Verificación**: capturas del living con 0 personajes desbloqueados, con 5 y con los 13, más una con el perro activo. En la de 13 no puede quedar ningún retrato pisando la madera del marco ni asomándose fuera.
