# LISTA DE DESCARGA DE SONIDOS — Pedro elige, Code integra

## CÓMO FUNCIONA (igual que con las imágenes)

1. Pedro descarga cada sonido y lo guarda en `referencias_audio/` con el NOMBRE EXACTO de la tabla (cualquier formato: wav, mp3, ogg).
2. Code los normaliza (volumen parejo, recorte, .ogg) y los pisa en el juego. **Code NO elige sonidos nunca más** — no puede escuchar.
3. Lo que no esté descargado, se queda como está.

## DÓNDE BUSCAR

- **freesound.org** — el más completo. Buscar el término, y en el filtro de la izquierda marcar **License: Creative Commons 0**. Requiere cuenta gratis para descargar.
- **elevenlabs.io/sound-effects** — generación por IA con texto. Ideal para lo que no existe en bancos (el pop de tomate). Verificar licencia comercial del plan.
- **kenney.nl/assets** — packs CC0 ya listos, calidad pareja, pero más "arcade" que realista.

---

## 🔴 URGENTES (los que suenan mal hoy)

| Archivo a guardar | Qué buscar | Criterio |
|---|---|---|
| `xp.wav` | **RESTAURAR EL ORIGINAL** — no descargar nada. Ver instrucción para Code abajo. | El de la versión vieja, que a Pedro le gustaba |
| `moneda.wav` | freesound: `coin pickup`, `coin collect`, `gold coin` | Como el actual pero MÁS GRAVE. Corto (<400 ms), cálido, nada agudo |
| `disparo_pistola.wav` | freesound: `pistol shot dry`, `9mm gunshot` / ElevenLabs: *"single dry pistol gunshot, short, punchy, no reverb"* | Seco y con cuerpo. NO debe sonar a "pisar tierra" |
| `disparo_rifle.wav` | freesound: `rifle shot`, `assault rifle single shot` | Más grave y contundente que la pistola |
| `disparo_escopeta.wav` | freesound: `shotgun blast`, `shotgun fire` | Grave, con pecho. Puede incluir el bombeo |
| `disparo_subfusil.wav` | freesound: `smg shot`, `submachine gun single` | Más chico y rápido que el rifle |
| `nivel.wav` | freesound: `power up`, `level up chime`, `magic upgrade` / ElevenLabs: *"warm rising power-up chime, short, satisfying, not shrill"* | ASCENDENTE y cálido. **Nada agudo ni estridente** |
| `compra.wav` | freesound: `cash register`, `ka-ching`, `old cash register bell` | El "ka-ching" clásico. Corto (<800 ms) |
| `muerte_zombie.wav` (y variantes 2, 3, 4) | freesound: `splat`, `squish`, `gore impact wet` / ElevenLabs: *"cartoon tomato splatting, wet pop, short, satisfying, not gory"* | 80-150 ms, húmedo, cómico. **Descargar 4 distintos** para variedad |

## 🟡 SI QUERÉS MEJORARLOS (funcionan pero se pueden pulir)

| Archivo | Qué buscar |
|---|---|
| `escalon_categoria.wav` | freesound: `upgrade`, `reinforce`, `buff sound` — que se entienda "mejoraste algo", distinto al de compra |
| `ronda_completa.wav` | freesound: `success chime soft`, `achievement subtle` — MUY sutil, suena 20 veces por run |
| `daño_jugador.wav` | freesound: `player hurt`, `grunt pain male` |
| `muerte_jugador.wav` | freesound: `death sound`, `game over impact` |

## ✅ NO TOCAR

- **Melee** (todas las familias): a Pedro le gustan como están.

---

## INSTRUCCIÓN PARA CODE (cuando estén descargados)

> En `referencias_audio/` hay sonidos elegidos por Pedro. Integralos: normalizá loudness, recortá silencios, convertí a .ogg y pisá el archivo correspondiente del juego según el nombre. NO elijas ni sintetices nada — solo integrá lo que está en esa carpeta.
> **Aparte**: el sonido de XP hay que RESTAURARLO a la versión anterior — buscá en el historial de git (antes del commit de "sonidos reales") el archivo de XP que existía y volvé a ponerlo. Si hubo más de una versión, mostrámelas para que Pedro elija.
> **Revisión de agudos**: varios sonidos molestan por ser demasiado agudos. Aplicá un filtro pasa-bajos suave (recorte por encima de ~8 kHz) a TODOS los SFX y bajá el volumen relativo de los más chillones. Reportá cuáles tocaste.
