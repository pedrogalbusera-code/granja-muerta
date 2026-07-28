# QUILOMBO — la stat de riesgo/recompensa (ex "Peligro" / "Dificultad")

## ⚠️ POR QUÉ NO SE LLAMA "DIFICULTAD"

El juego ya tiene **Dificultades 1-6** (El brote → La cosecha final). Una stat llamada "Dificultad" choca con eso: el jugador nunca sabría si le hablás del modo o de la stat, y en el HUD sería un desastre.

**QUILOMBO** resuelve todo: es argentino, es gracioso, y describe exactamente lo que hace. Más quilombo = más zombies = más botín. El chiste se cuenta solo: *"la armaste vos"*.

> Si no te convence, es un find-replace: el diseño funciona igual con cualquier nombre. Alternativas: **BARULLO**, **BARDO**, **ALBOROTO**.

---

## 1. QUÉ HACE — LOS DOS TRAMOS

El Quilombo tiene **dos tramos con personalidad distinta**. Esto es importante: si el daño enemigo subiera desde el punto 1, se rompería el equilibrio de la dificultad 1 que ya está confirmado como perfecto, y el jugador nuevo que promete +2 en el Altarcito se comería un golpe que no entiende.

### Tramo 1 — QUILOMBO 1 a 5: "el ruidito"
**Solo vienen más.** El daño enemigo no se toca. Es la zona de aprendizaje: subís el Quilombo, ves más zombies, ganás más oro, y no hay letra chica.

### Tramo 2 — QUILOMBO 6 a 20: "ahora sí la armaste"
A partir del 6, **cada golpe pega más fuerte**. Ahí es donde el Quilombo deja de ser un descuento y pasa a ser una apuesta.

| Por cada +1 de Quilombo | Efecto |
|---|---|
| Cantidad de spawn | **+8%** |
| Vida máxima de los enemigos | **+6%** |
| **Daño de los enemigos** | **+2% — pero SOLO por cada punto arriba de 5** |
| XP ganada | **+9%** |
| Oro que sueltan | **+9%** |
| Chance de que un enemigo sea élite | **+3%** (tope +45%) |

**Tope: +20. Piso: -5.** El daño enemigo llega como máximo a **+30%** (en Quilombo 20).

| Quilombo | Zombies | Vida | Daño enemigo | XP y oro |
|---|---|---|---|---|
| 5 | +40% | +30% | **+0%** | +45% |
| 10 | +80% | +60% | **+10%** | +90% |
| 15 | +120% | +90% | **+20%** | +135% |
| 20 | +160% | +120% | **+30%** | +180% |

**Por qué +2% y no más**: el daño enemigo **ya se multiplica ×1.06 por ronda**. En la ronda 20 eso solo ya es ×3.2. Un 30% encima de eso es un golpe que te saca un tercio de la vida de un personaje de 20 HP — se siente durísimo sin ser un one-shot barato. Si le ponés más, el Quilombo alto deja de ser una apuesta y pasa a ser un suicidio, y nadie lo va a usar.

**Por qué sigue estando balanceado**: la recompensa sube lineal, pero el riesgo sube compuesto por dos lados a la vez — más enemigos se superponen y te encierran, y ahora además cada contacto duele más. A Quilombo 5 el trade es una ganga; a 15 es una apuesta de verdad.

### ⭐ QUE EL GOLPE SE SIENTA DISTINTO (esto es lo que pidió Pedro, y no es el número)

Un +20% de daño **no se siente** si el golpe se ve igual. Lo que se siente es el impacto. Por cada tramo de Quilombo, el golpe recibido escala en **presencia**, no solo en números:

| Quilombo | Al recibir un golpe |
|---|---|
| 0-5 | Como ahora: flash rojo corto, sonido normal |
| 6-10 | **Hit-stop de 40 ms** (el juego se congela un instante), sacudida de cámara leve, el sonido baja un semitono |
| 11-15 | Hit-stop 70 ms, sacudida media, **el jugador retrocede** un poco por el golpe, viñeta roja en los bordes |
| 16-20 | Hit-stop 100 ms, sacudida fuerte, retroceso marcado, la viñeta pulsa y el audio se apaga medio segundo (como un cachetazo) |

Eso es lo que hace que un golpe a Quilombo 18 se sienta como otra cosa. El 30% de daño es la consecuencia; el hit-stop y la sacudida son la **sensación**.

---

## 2. DE DÓNDE SALE — 4 FUENTES

### A) El Altarcito — la promesa (fuente principal, antes de la run)
Al reconstruir el **Altarcito** se habilita el dial: antes de salir a pelear, le prometés al Gauchito una cantidad de Quilombo para toda la run. Cuanto más prometés, más te da.

El nivel del sector define **cuánto podés prometer**:

| Nivel del Altarcito | Promesa máxima |
|---|---|
| 1 | +2 |
| 2 | +4 |
| 3 | +6 |
| 4 | +8 |
| MAX | +12 |

La promesa se elige en el Paso B de "Salir a jugar", al lado de la dificultad, con una frase que cambia según cuánto pediste: *"Un ruidito nomás"* (+2) → *"Que venga todo el barrio"* (+12).

### B) Items que lo dan como costo (durante la run)
El Quilombo es al mundo lo que la Enfermedad es a tu cuerpo: **el precio de los items rotos**. Ejemplos para sumar a `ARTEFACTOS.md`:

| Item | Qué da | Costo |
|---|---|---|
| **Radio a todo volumen** | +20% Velocidad de ataque | +3 Quilombo |
| **Gallo insomne** | +15% XP | +2 Quilombo |
| **Reflector del galpón** | +25% Rango de ataque | +3 Quilombo |
| **Bocina de colectivo** | +30% Empuje | +4 Quilombo |
| **Parlante de cumbia** | +18% Daño % | +5 Quilombo |
| **Fuegos artificiales** | +10 Suerte | +4 Quilombo |

### C) La campana de la tienda — el botón codicioso (decisión en el momento)
En cada tienda aparece **"TOCAR LA CAMPANA"**: te da oro al instante (equivalente a media ronda de ingresos) a cambio de **+2 Quilombo permanentes**. Sin límite de veces por partida, pero el precio ya lo pagás vos: cada campanazo hace la ronda siguiente más brava.

Es el botón que te hace perder runs por avaro, y por eso es el más divertido del juego.

### D) Reliquias de jefe
Algunas reliquias suman Quilombo de arranque. Te ganaste al jefe: ahora el resto de la run es más difícil y más rica.

---

## 3. CÓMO SE BAJA — la válvula de escape

El Quilombo puede ser **negativo**, hasta -5. Con números negativos hay menos enemigos y menos recompensa: es el paracaídas del jugador que la está pasando mal.

| Item | Qué da | A cambio |
|---|---|---|
| **Mate compartido** | -2 Quilombo | -10% Ganancia de XP |
| **Manta sobre la jaula** | -3 Quilombo | -15% Oro |
| **Perro guardián** (mejora de Defensas) | -1 Quilombo | — (es un premio, no un trade) |

---

## 4. LA SINERGIA — a quién le sirve el quilombo

Esta es la parte que lo hace un sistema y no un slider.

**Le encanta a**: PESADO y GRANJA (armas de área, empuje, explosivos). Cuanta más gente en pantalla, más rinde cada golpe. Un jugador con hacha y escopeta **quiere** el quilombo.

**Lo sufre**: PRECISO y LEY (un objetivo por disparo). Más enemigos no te dan más daño, solo más cosas que te rodean. El Policía a Quilombo 15 se muere.

Eso convierte al Quilombo en **la stat que define tu build**, no en un número que subís siempre. Y le da un rol claro al `archetype_max_targets` que ya existe en el código.

**Sinergia oculta con VICIOS**: Enfermedad + Quilombo = el arquetipo "**Que se venga la noche**". Por cada 3 puntos de Enfermedad, +1 de Robo de salud... y por cada 5 de Quilombo, el Robo de salud cuenta doble. Te destruís por dentro y llenás la pantalla de zombies para curarte con ellos. Es la build más suicida y más divertida del juego.

---

## 5. QUE SE SIENTA — feedback sensorial

El Quilombo **tiene que verse y escucharse**, no ser un número en una esquina:

| Rango | Qué cambia |
|---|---|
| 1-5 | El cielo se pone un poco más oscuro. Ladridos lejanos. |
| 6-10 | Neblina baja. El murmullo de la horda es constante de fondo. |
| 11-15 | Cielo rojizo, viento con polvo. Se escuchan gritos entre los gemidos. |
| 16-20 | Casi de noche. La pantalla vibra levemente en cada oleada. El ambiente satura. |

**HUD**: al lado de "RONDA X", un número en rojo con un ícono de campana. Cuando sube, pulsa y suena la campana.

---

## 6. QUILOMBO vs ENFERMEDAD — las dos stats especiales

| | ENFERMEDAD | QUILOMBO |
|---|---|---|
| A quién castiga | A vos (drena HP) | Al mundo (más zombies) |
| Cómo se contrarresta | Curación/seg y Robo de salud | No se contrarresta: te hacés más fuerte |
| Qué build habilita | VICIOS (sostenerse al borde) | PESADO / GRANJA (área) |
| Cuándo te mata | De a poco, sin que mires | De golpe, cuando te rodean (y de 6 para arriba, más fuerte) |
| Chiste | "te hace mal pero está buenísimo" | "la armaste vos" |

Que no se solapen es lo que hace que las dos valgan la pena. Un item que da **las dos** es automáticamente un item roto de los buenos.

---

## 7. REGLAS DURAS PARA CODE

1. El daño enemigo sube **+2% por cada punto ARRIBA DE 5**, no por punto total. `dmg_mult = 1 + 0.02 * max(0, quilombo - 5)`. Con Quilombo ≤5 el daño es exactamente el de hoy — el equilibrio de la dificultad 1 no se puede tocar.
2. El bonus de oro aplica a lo que **sueltan los enemigos**, no a Cosecha (el oro pasivo). Si no, se farmea sin pelear.
3. Tope **+20**, piso **-5**. Los multiplicadores se calculan sobre el valor final, ya recortado.
4. Se **acumula con** el escalado por ronda que ya existe (HP ×1.18, daño ×1.06, spawn +12%), no lo reemplaza. El orden es: escalado de ronda primero, Quilombo después, como multiplicador.
5. El hit-stop **nunca** puede acumularse ni encadenarse: si te pegan dos veces seguidas, se aplica uno solo. Un hit-stop encadenado es un juego trabado.
6. La sacudida de cámara tiene que respetar el ajuste de accesibilidad de Opciones — si algún día agregamos "reducir sacudida", esto lo obedece.
7. Todo configurable en `run_config.json`: `quilombo_spawn_per_point`, `quilombo_hp_per_point`, `quilombo_dmg_per_point`, `quilombo_dmg_threshold` (=5), `quilombo_xp_per_point`, `quilombo_gold_per_point`, `quilombo_elite_per_point`, `quilombo_cap`, `quilombo_floor`.
8. El panel F1 tiene que dejar **cambiar el Quilombo en vivo**, para que Pedro lo sienta en vez de calcularlo.
