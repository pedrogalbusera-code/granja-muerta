# ANIMACIONES DE PERSONAJES — PLAN (16/07/2026)

## Objetivo
Cada personaje jugable tiene 3 estados visuales en la arena: QUIETO, MOVIÉNDOSE y RECIBIENDO DAÑO. Fluido, sin romper performance ni el pipeline existente.

## CÓMO SE LOGRA LA FLUIDEZ (la fórmula: pocos frames + procedural encima)

La fluidez NO sale de dibujar muchos frames — sale de combinar 2-4 poses dibujadas con el movimiento procedural que ya existe. Es la técnica de Brotato/Vampire Survivors: a escala de juego + shader de pixelado, 2 poses alternadas + bamboleo se ven perfectamente vivas.

| Estado | Arte necesario | Procedural encima (ya existe o es trivial) |
|---|---|---|
| **QUIETO (idle)** | 1 pose relajada | "Respiración": escala Y oscilando ±2% lento. Parpadeo opcional |
| **MOVIÉNDOSE** | 2 poses (paso A / paso B, piernas alternadas) | Alternancia A/B al ritmo de la velocidad + inclinación hacia la dirección + squash & stretch |
| **DAÑO (hurt)** | 1 pose de mueca (ojos cerrados/gesto de golpe) | Flash blanco + sacudida + knockback (ya existen). La pose dura 0.15-0.2 seg y vuelve al estado anterior |

Total por personaje: **4 imágenes** (idle, paso A, paso B, hurt). Con 13 personajes = 52 recortes — una hoja de 4 poses por personaje, 13 hojas.

## REGLA DE ORO: EL MISMO PERSONAJE EN LAS 4 POSES
El riesgo de generar con IA es que las poses salgan como "4 personas parecidas". Mitigación: se genera UNA HOJA por personaje con las 4 poses juntas en el mismo prompt ("the SAME character in 4 poses") — la consistencia dentro de una sola imagen es mucho mayor que entre imágenes separadas. Si una pose sale inconsistente, se regenera la hoja entera, no la pose suelta.

## PLANTILLA DE PROMPT (una hoja por personaje)

> Same art style as before: character animation sheet for a 2D game, THE SAME character repeated in 4 poses in a row, identical clothing, colors and proportions in all poses, on plain light cream background, clearly separated: 1) standing relaxed idle pose, 2) mid-walk pose with left leg forward, 3) mid-walk pose with right leg forward, 4) flinching hurt pose with eyes shut and body recoiling. Character: [DESCRIPCIÓN DEL PERSONAJE]. Grotesque-cartoon proportions, hand-painted with thick black ink outlines, hard cel shading, subtle comic hatching, muted earthy palette with warm golden highlights, subtle pixelated touch, no text, no labels.

## IMPLEMENTACIÓN (para Code, cuando toque)

- `AnimatedSprite2D` (o swap de textura en el Sprite2D existente) con las 3-4 frames por personaje + máquina de estados mínima: `idle ↔ move` según velocidad, `hurt` como interrupción breve con retorno automático.
- El procedural existente (bamboleo, lean, squash, flash) se APILA encima del frame — no se reemplaza.
- Manifest igual que el resto del arte: hoja → 4 posiciones → `assets/sprites/personaje_<id>_{idle,walk_a,walk_b,hurt}.png`.
- **TRUCO DEL PASO ESPEJADO (aplica al Granjero)**: si las dos poses de caminata de una hoja salen casi iguales (limitación de la IA), usar `walk_a` + su ESPEJO HORIZONTAL como los dos pasos del ciclo — el espejo intercambia la pierna adelantada y los detalles asimétricos no se notan a escala de juego. La pose casi-duplicada de la hoja queda como microvariación opcional. La hoja del Granjero (`granjero_poses.png`) tiene este caso: poses = 1 idle, 2 caminata, 3 caminata casi igual (usar como variación o descartar), 4 daño. Trigo en la boca en todas ✓.
- Fallback automático: si un personaje solo tiene 1 pose (o ninguna), usa esa pose (o el placeholder digno) con puro procedural — el sistema nunca se rompe por arte faltante.
- Performance: cero riesgo — es 1 sprite por entidad igual que ahora, solo cambia qué textura muestra. El pooling no se toca.
- MISMO SISTEMA para enemigos a futuro (los zombies hoy tienen 1 pose + procedural; se les puede sumar hoja de 4 poses después con el mismo pipeline).

## ORDEN DE PRODUCCIÓN (cuando Lau dé el OK, después de la Fase 13)
1. Granjero (el jugador por defecto — el más visto).
2. Los 3 desbloqueables tempranos (Hijo, Policía, Vaca — la Vaca necesita poses propias: parada/trote/embestida/daño).
3. El resto del roster.
4. Enemigos (opcional, el procedural ya los cubre decentemente).
