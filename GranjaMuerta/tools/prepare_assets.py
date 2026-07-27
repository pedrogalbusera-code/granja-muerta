#!/usr/bin/env python3
"""
prepare_assets.py — Pipeline de preparación de assets del mapa (Fase 9).

Toma las HOJAS fuente de `referencias/` (arte generado con IA, sobre fondo crema)
y produce PNGs transparentes, recortados al contenido, en:
    GranjaMuerta/assets/sprites/mapa/<tipo>_<nombre>.png

Qué hace por cada pieza:
  1. Recorta la región de la hoja donde está la pieza (grilla o caja a medida).
  2. Quita el fondo crema con FLOOD-FILL por color desde los bordes (así NO se
     comen las zonas claras internas de un sprite —lana de oveja, madera clara—
     porque están encerradas por el contorno oscuro y el relleno no las alcanza).
  3. Recorta al bounding-box del contenido (alpha > 0).
  4. Guarda PNG RGBA.

El piso (textura full-bleed) NO lleva quitado de fondo: se copia tal cual.

REUTILIZACIÓN (personajes / íconos que vienen): agregá una entrada nueva a SHEETS
con su grilla o cajas y su prefijo de nombre. Mismo pipeline, misma convención
`tipo_nombre.png`. Ajustá `bg_tolerance` por hoja si el crema varía.

Requiere: Pillow, numpy, scipy.  Uso:  python tools/prepare_assets.py
"""

import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

# --- Rutas (relativas a la raíz del proyecto Godot) ---
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # .../GranjaMuerta
REF = os.path.join(ROOT, "..", "referencias")                        # .../JUEGO/referencias
OUT = os.path.join(ROOT, "assets", "sprites", "mapa")

# --- Config de cada hoja ---
# grid: (filas, cols, [nombres fila por fila])  -> recorta en celdas iguales
# boxes: [(nombre, x0,y0,x1,y1 en fracciones)]  -> cajas a medida
# Fase 15: técnica de quitado de fondo POR HOJA.
#   "rembg"      -> removedor con IA (u2net). Gana en casi todo: bordes limpios y
#                   maneja los huecos ENCERRADOS (el enrejado del molino) que ninguna
#                   técnica de conectividad alcanza.
#   "global_lab" -> quita TODO el crema por distancia en espacio LAB (sin flood-fill).
#                   Solo para la CERCA: tiene crema ENCERRADO entre travesaños que
#                   rembg deja opaco y el flood-fill desde bordes no alcanza; como la
#                   cerca es 100% madera (sin claros legítimos), quitar todo el crema
#                   es seguro y correcto.
SHEETS = {
    "valla.png": {
        "prefix": "valla",
        "technique": "global_lab",
        "lab_tol": 12.0,
        "erode_px": 1,
        "boxes": [
            ("poste",      0.00, 0.06, 0.25, 0.52),
            ("tramo",      0.25, 0.10, 0.98, 0.52),
            ("roto",       0.00, 0.55, 0.57, 0.88),
            ("esquinero",  0.57, 0.50, 0.99, 0.88),
        ],
    },
    "animales.png": {
        "prefix": "animal",
        "technique": "rembg",
        "boxes": [
            ("vaca",    0.02, 0.10, 0.57, 0.52),
            ("oveja",   0.60, 0.15, 0.99, 0.52),
            ("gallina", 0.13, 0.55, 0.47, 0.85),
            ("chiva",   0.55, 0.53, 0.98, 0.85),
        ],
    },
    "cosas del fondo.png": {
        "prefix": "fondo",
        "technique": "rembg",
        "boxes": [
            ("arbol",          0.02, 0.05, 0.38, 0.46),
            ("arbusto",        0.38, 0.18, 0.60, 0.46),
            ("maiz",           0.61, 0.14, 0.99, 0.48),
            ("molino",         0.05, 0.47, 0.37, 0.88),
            ("silo",           0.37, 0.52, 0.61, 0.88),
            ("espantapajaros", 0.62, 0.50, 0.97, 0.88),
        ],
    },
    "CASA.jpeg": {
        "prefix": "casa",
        "technique": "rembg",
        "boxes": [("casa", 0.0, 0.0, 1.0, 1.0)],
    },
}

# El piso se copia tal cual (textura full-bleed, sin fondo que quitar).
FLOOR = ("piso.png", "piso.png")

OUT_ICONS = os.path.join(ROOT, "assets", "iconos")

# ---------------------------------------------------------------------------
# FASE 20 — HOJAS DE ÍCONOS (reliquias de jefe, drops, vestimenta).
#
# Por qué NO por manifest (_piece_components) como armas/artefactos:
#   - Las hojas D-I traen ETIQUETAS de texto grandes ("1) Holey Knitted Beanie")
#     que el detector agarra como componentes -> rompe el conteo y el orden.
#   - Muchas piezas son PÁLIDAS (velo, delantal blanco, alpargatas, chaleco de
#     lana, botas blancas, remera): su color cae a <30 del crema, así que el
#     detector (dist>=30) NO las encuentra o las fragmenta.
#   - Celdas MULTI-PIEZA (guantes x2, botas x2, sandalias, herraduras) y drops con
#     GLOW suave (velo, gema, gota) sin contorno duro.
# Solución: rembg POR CAJA de celda (como el mapa en Fase 15). rembg es saliency,
# no conectividad: separa la pieza del crema aunque sea casi blanca (probado con
# los animales blancos en F15), une las piezas de una celda multi-parte, e ignora
# el fondo plano de la celda. Las cajas se recortan por DEBAJO de la banda de
# etiqueta -> el texto no entra. Verificado a ojo con el contact sheet por bloque.
#
# Salida: assets/iconos/<prefix>_<id>.png  (prefix: artefacto | drop | vestimenta)
# Grilla estándar 2x3: filas R1/R2, columnas C1/C2/C3 con canaletas de ~1%.
_R1 = (0.09, 0.49); _R2 = (0.58, 0.99)          # filas con banda de etiqueta arriba (D-I)
_R1n = (0.04, 0.51); _R2n = (0.55, 0.99)        # filas sin etiqueta grande (A, b, C)
_C1 = (0.015, 0.335); _C2 = (0.345, 0.655); _C3 = (0.665, 0.985)


def _grid6(order, r1=_R1, r2=_R2):
    """6 cajas (id, x0,y0,x1,y1) para una hoja 2x3, en orden de lectura."""
    cells = [(_C1, r1), (_C2, r1), (_C3, r1), (_C1, r2), (_C2, r2), (_C3, r2)]
    return [(order[i], cx[0], ry[0], cx[1], ry[1]) for i, (cx, ry) in enumerate(cells)]


ICON_SHEETS = {
    # --- Reliquias de jefe (7, layout con celdas vacías) -> artefacto_reliquia_<x> ---
    "reliquias jefe.jpg": {
        "prefix": "artefacto",
        "boxes": [
            ("reliquia_jamon",    0.02, 0.04, 0.21, 0.52),
            ("reliquia_silbato",  0.21, 0.04, 0.40, 0.52),
            ("reliquia_cencerro", 0.40, 0.04, 0.59, 0.52),
            ("reliquia_sombrero", 0.59, 0.04, 0.80, 0.52),
            ("reliquia_velo",     0.04, 0.52, 0.38, 0.98),
            ("reliquia_bujia",    0.40, 0.52, 0.60, 0.98),
            ("reliquia_reloj",    0.58, 0.52, 0.82, 0.98),
        ],
    },
    # --- Items argentinos (17, 3 hojas) -> artefacto_<id>. Cierra el gap historico
    # (Fase 11 los daba "pendientes de las fotos de Lau"; ya estan descargados). rembg
    # por caja une los multi-parte (fernet=botella+vaso, alfajor=galletas). ---
    "items argentinos 1.jpg": {
        "prefix": "artefacto",
        "boxes": _grid6(["mate", "termo", "choripan", "parrilla", "fernet", "alfajor"],
                        r1=(0.03, 0.49), r2=(0.50, 0.98)),
    },
    "items argentinos 2.jpg": {
        "prefix": "artefacto",
        "boxes": _grid6(["dulce_leche", "facturas", "sube", "sifon", "quiniela", "noquis"],
                        r1=(0.03, 0.49), r2=(0.50, 0.98)),
    },
    # Hoja 3: layout LIBRE (no 2x3). Cajas a medida. OJO: la 5a pieza (botella de
    # vino "Vinas de Balbo", abajo-der) NO se integra: no hay id de artefacto que le
    # calce (vino_caja=tetra ya arteado; licor_casero=frasco de tela CONFIRMADO por
    # Lau en F12; cerveza es otra cosa). Queda como EXTRA descartado -> va al reporte.
    "items argentinos 3.jpg": {
        "prefix": "artefacto",
        "boxes": [
            ("amuleto_gauchito", 0.03, 0.02, 0.35, 0.52),
            ("baraja_truco",     0.33, 0.08, 0.67, 0.46),
            ("rape_abuelo",      0.66, 0.06, 0.97, 0.34),
            ("asado_domingo",    0.02, 0.48, 0.70, 0.95),
        ],
    },
    # --- Drops (6, grilla 2x3 limpia) -> drop_<x> ---
    "drops.jpeg": {
        "prefix": "drop",
        "boxes": _grid6(["moneda", "gema", "corazon", "bolsita", "semilla", "medallon"],
                        r1=(0.05, 0.50), r2=(0.52, 0.97)),
    },
    # --- Vestimenta (9 hojas x 6, orden PROMPTS_CANVA) -> vestimenta_<clothing_id> ---
    # A/b/C sin etiqueta grande; D-I con etiquetas -> filas que las excluyen.
    "vestimenta A.jpg": {"prefix": "vestimenta", "boxes": _grid6(
        ["granjero_sombrero", "granjero_overol", "granjero_botas",
         "policia_gorra", "policia_chaleco", "policia_pantalon"], _R1n, _R2n)},
    "vestimenta b.jpg": {"prefix": "vestimenta", "boxes": _grid6(
        ["cientifico_lentes", "cientifico_bata", "cientifico_guantes",
         "hijo_gorra", "hijo_remera", "hijo_zapatillas"], _R1n, _R2n)},
    "VESTIMENTA C.jpg": {"prefix": "vestimenta", "boxes": _grid6(
        ["mujer_panuelo", "mujer_delantal", "mujer_alpargatas",
         "vaca_cencerro", "vaca_manta", "vaca_herraduras"], _R1n, _R2n)},
    "vestimenta D.jpg": {"prefix": "vestimenta", "boxes": _grid6(
        ["vagabundo_gorro", "vagabundo_abrigo", "vagabundo_zapatos",
         "militar_casco", "militar_chaleco", "militar_botas"])},
    "vestimenta E.jpg": {"prefix": "vestimenta", "boxes": _grid6(
        ["hippie_vincha", "hippie_poncho", "hippie_sandalias",
         "abuelo_boina", "abuelo_chaleco", "abuelo_pantuflas"])},
    # F: mapeo por CONTENIDO, alineado a VESTIMENTA.md/PERSONAJES.md (los ids viejos
    # 'cofia'/'sombrero'/'capa'/'botas de bruja' eran invenciones de datos que
    # contradecían el diseño; se corrigieron en clothing.json). Carnicero = delantal
    # manchado / guante de malla / botas blancas; Bruja = pañuelo con cintas / chal de
    # amuletos / faldas oscuras. El arte de la hoja calza 1:1 con estos nombres.
    "vestimenta F.jpg": {"prefix": "vestimenta", "boxes": _grid6(
        ["carnicero_delantal", "carnicero_guante", "carnicero_botas",
         "bruja_panuelo", "bruja_chal", "bruja_faldas"])},
    "vestimenta G.jpg": {"prefix": "vestimenta", "boxes": _grid6(
        ["turro_gorra", "turro_campera", "turro_pantalon",
         "basurero_gorra", "basurero_mono", "basurero_guantes"])},
    "vestimenta H.jpg": {"prefix": "vestimenta", "boxes": _grid6(
        ["gaucho_boina", "gaucho_poncho", "gaucho_bombacha",
         "futbolista_camiseta", "futbolista_shorts", "futbolista_botines"])},
    "vestimenta I.jpg": {"prefix": "vestimenta", "boxes": _grid6(
        ["colectivero_gorra", "colectivero_camisa", "colectivero_pantalon",
         "gorro_comun", "remera_comun", "zapatillas_comunes"])},
}
# Hoja F: C1=apron->delantal, C2=guante de malla->guante, C3=botas->botas;
# C1r2=pañuelo->panuelo, C2r2=chal->chal, C3r2=faldas->faldas. Todo el arte honesto.

# ---- HOJAS DE ARMAS ----
# El recorte de armas por GRILLA/CAJAS de la Fase 10 se RETIRÓ en la Fase 11:
# las cajas fraccionarias arrastraban pedazos del arma vecina (restos sueltos en
# barrett, mariposa, minas, p90, sierra_electrica) y no servían para las hojas
# nuevas, donde los items van en diagonal y sus cajas se pisan.
# Ahora TODO (armas, artefactos, enemigos) sale de data/art_manifest.json por
# el pipeline de máscara por componente -> extract_from_manifest().


def cream_alpha_holes(rgb, tolerance, erode_px=2, hole_tol=None):
    """Como cream_alpha (flood desde los bordes) pero además transparenta los
    HUECOS ENCERRADOS de fondo: el agujero del neumático, los cuadros de la
    rejilla del carrito, los aros de las esposas, el enrejado del molino.

    El flood solo no los alcanza (están rodeados por el contorno del item) y
    quedaban como manchas crema opacas. El modo `global` sí los mata, pero
    también se come los claros LEGÍTIMOS (glaseado de las donas, papel del mapa,
    dados, cara del reloj).

    Criterio para matar un hueco: su color es casi exactamente el crema del fondo
    (tolerancia ESTRECHA) y es PLANO (sin textura). El fondo generado es liso;
    un claro legítimo tiene sombreado/grano y no pasa el filtro.
    """
    h, w, _ = rgb.shape
    bg = _bg_color(rgb)
    dist = np.sqrt(((rgb.astype(np.int32) - bg) ** 2).sum(axis=2))
    creamlike = dist < tolerance
    seed = np.zeros((h, w), bool)
    seed[0, :] = creamlike[0, :]; seed[-1, :] = creamlike[-1, :]
    seed[:, 0] = creamlike[:, 0]; seed[:, -1] = creamlike[:, -1]
    bg_mask = ndimage.binary_propagation(seed, mask=creamlike)

    if hole_tol is None:
        hole_tol = max(10, tolerance * 0.55)
    tight = dist < hole_tol
    holes = tight & (~bg_mask)
    if holes.any():
        gray = rgb.astype(np.float32).mean(axis=2)
        # Desvío local: mide textura. El fondo liso ~0; un claro pintado, más.
        loc_mean = ndimage.uniform_filter(gray, size=5)
        loc_var = ndimage.uniform_filter(gray * gray, size=5) - loc_mean ** 2
        flat = loc_var < 12.0
        lab, n = ndimage.label(holes)
        kill = np.zeros((h, w), bool)
        for i in range(1, n + 1):
            reg = lab == i
            if reg.sum() < 40:
                continue
            # >70% de la región tiene que ser plana para considerarla fondo
            if (flat & reg).sum() / reg.sum() > 0.70:
                kill |= reg
        bg_mask = bg_mask | kill
    return _finish(rgb, ~bg_mask, bg, erode_px)


def _bg_color(rgb):
    """Color de fondo = mediana de una franja fina de los 4 bordes."""
    border = np.concatenate([rgb[0:6].reshape(-1, 3), rgb[-6:].reshape(-1, 3),
                             rgb[:, 0:6].reshape(-1, 3), rgb[:, -6:].reshape(-1, 3)])
    return np.median(border, axis=0)


# Cuántos anillos de borde decontaminar (alpha matting, Fase 12). El halo crema
# es el BLEND item↔fondo del JPG en los 2-3px del borde; erosionar se come el
# sprite, así que en vez de eso REEMPLAZAMOS el color de esos píxeles por el del
# interior (edge-extend iterativo). Así el borde nunca muestra el tinte crema.
DECONTAM_RINGS = 3


def _decontaminate(rgb_f, solid, rings=DECONTAM_RINGS):
    """Extiende el color INTERIOR hacia los `rings` anillos del borde de `solid`.
    Trabaja de adentro hacia afuera: cada anillo toma la media 3x3 de los píxeles
    ya 'limpios' inmediatamente interiores. Mata el fringe claro sin comer forma."""
    filled = solid.copy()
    for _ in range(rings):
        inner = ndimage.binary_erosion(filled, iterations=1)
        ring = filled & (~inner)
        if not ring.any():
            break
        w_in = inner.astype(np.float32)
        den = ndimage.uniform_filter(w_in, size=3)
        for c in range(3):
            num = ndimage.uniform_filter(rgb_f[:, :, c] * w_in, size=3)
            avg = np.where(den > 1e-4, num / np.maximum(den, 1e-4), rgb_f[:, :, c])
            rgb_f[:, :, c] = np.where(ring, avg, rgb_f[:, :, c])
        filled = inner
    return rgb_f


def _finish(rgb, solid, bg, erode_px):
    """Alpha matting: limpia la máscara, erosiona apenas y DECONTAMINA el color del
    borde (3 anillos que toman el color del interior, no del crema). Alpha duro
    (estilo pixelado), pero el borde ya no muestra el tinte crema del fondo.
    Devuelve alpha uint8; ajusta rgb in-place."""
    solid = ndimage.binary_closing(solid, iterations=1)
    solid = ndimage.binary_opening(solid, iterations=1)
    if erode_px > 0:
        solid = ndimage.binary_erosion(solid, iterations=erode_px)
    rgb_f = rgb.astype(np.float32)
    _decontaminate(rgb_f, solid, DECONTAM_RINGS)
    rgb[:] = np.clip(rgb_f, 0, 255).astype(np.uint8)
    return (solid * 255).astype(np.uint8)


def cream_alpha(rgb, tolerance, erode_px=2):
    """Alpha por flood-fill: transparenta SOLO el crema conectado a los bordes.
    Tolerancia alta (seguro: los claros internos están encerrados por el contorno)."""
    h, w, _ = rgb.shape
    bg = _bg_color(rgb)
    dist = np.sqrt(((rgb.astype(np.int32) - bg) ** 2).sum(axis=2))
    creamlike = dist < tolerance
    seed = np.zeros((h, w), bool)
    seed[0, :] = creamlike[0, :]; seed[-1, :] = creamlike[-1, :]
    seed[:, 0] = creamlike[:, 0]; seed[:, -1] = creamlike[:, -1]
    bg_mask = ndimage.binary_propagation(seed, mask=creamlike)
    return _finish(rgb, ~bg_mask, bg, erode_px)


def tight_crop(rgba):
    a = rgba[:, :, 3]
    ys, xs = np.where(a > 8)
    if len(xs) == 0:
        return rgba
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    pad = 2
    y0 = max(0, y0 - pad); x0 = max(0, x0 - pad)
    y1 = min(rgba.shape[0], y1 + pad); x1 = min(rgba.shape[1], x1 + pad)
    return rgba[y0:y1, x0:x1]


def cream_alpha_global(rgb, tolerance, erode_px=1):
    """Alpha global: transparenta TODO lo crema (para piezas sin zonas claras
    legítimas, como la cerca; también limpia huecos encerrados entre tablas)."""
    bg = _bg_color(rgb)
    dist = np.sqrt(((rgb.astype(np.int32) - bg) ** 2).sum(axis=2))
    return _finish(rgb, dist >= tolerance, bg, erode_px)


def process_piece(sub_rgb, tolerance, mode="flood", erode_px=2):
    sub = sub_rgb.copy()   # _finish ajusta el RGB (despill) in-place
    if mode == "global":
        alpha = cream_alpha_global(sub, tolerance, erode_px)
    elif mode == "holes":
        alpha = cream_alpha_holes(sub, tolerance, erode_px)
    else:
        alpha = cream_alpha(sub, tolerance, erode_px)
    rgba = np.dstack([sub, alpha])
    return tight_crop(rgba)


def regions_for(cfg, W, H):
    """Devuelve [(nombre, x0,y0,x1,y1 en px)] para una hoja."""
    out = []
    if "grid" in cfg:
        rows, cols, names = cfg["grid"]
        i = 0
        for r in range(rows):
            for c in range(cols):
                if i < len(names):
                    x0 = int(W * c / cols); x1 = int(W * (c + 1) / cols)
                    y0 = int(H * r / rows); y1 = int(H * (r + 1) / rows)
                    out.append((names[i], x0, y0, x1, y1))
                i += 1
    else:
        for name, fx0, fy0, fx1, fy1 in cfg["boxes"]:
            out.append((name, int(W * fx0), int(H * fy0), int(W * fx1), int(H * fy1)))
    return out


# ---------------------------------------------------------------------------
# FASE 11 — recorte por MANIFEST (data/art_manifest.json) de artefactos,
# enemigos y las hojas de armas que faltaban (granja/vicios/ciencia).
#
# Por qué no alcanza con cajas fraccionarias como en la Fase 10: varias hojas
# vienen con los items en DIAGONAL y sus cajas se PISAN (la hoz cae dentro de la
# caja de la horquilla). Por eso cada pieza se extrae con SU PROPIA MÁSCARA de
# componente conexa: el vecino que entra en la caja no es parte de la componente
# y queda transparente.
# ---------------------------------------------------------------------------

OUT_SPRITES = os.path.join(ROOT, "assets", "sprites")
MANIFEST_PATH = os.path.join(ROOT, "data", "art_manifest.json")


def _piece_components(rgb, dilate, tolerance=30, min_area_frac=0.004):
    """Componentes conexas en orden de lectura -> [(box, mask_local)]."""
    H, W, _ = rgb.shape
    bg = _bg_color(rgb)
    dist = np.sqrt(((rgb.astype(np.int32) - bg) ** 2).sum(axis=2))
    m = ndimage.binary_opening(dist >= tolerance, iterations=2)
    grown = ndimage.binary_dilation(m, iterations=dilate) if dilate >= 1 else m
    lab, n = ndimage.label(grown)
    found = []
    for i, sl in enumerate(ndimage.find_objects(lab), start=1):
        real = m[sl] & (lab[sl] == i)
        if real.sum() < min_area_frac * H * W:
            continue
        ys, xs = np.where(real)
        box = (sl[1].start + int(xs.min()), sl[0].start + int(ys.min()),
               sl[1].start + int(xs.max()) + 1, sl[0].start + int(ys.max()) + 1)
        full = np.zeros((H, W), bool)
        full[sl] = real
        found.append((box, full))
    found.sort(key=lambda t: (t[0][1] + t[0][3]) / 2)
    rows, cur = [], []
    for it in found:
        cy = (it[0][1] + it[0][3]) / 2
        if cur and abs(cy - np.mean([(c[0][1] + c[0][3]) / 2 for c in cur])) > 0.12 * H:
            rows.append(cur); cur = []
        cur.append(it)
    if cur:
        rows.append(cur)
    out = []
    for r in rows:
        r.sort(key=lambda t: (t[0][0] + t[0][2]) / 2)
        out.extend(r)
    return out


def _save_masked(rgb, box, keep, out_path, tolerance=30, erode_px=2, use_holes=False):
    """Recorta `box`, deja SOLO los píxeles de `keep` (máscara de la pieza) y
    limpia el crema restante. Así un vecino que cae en la caja no aparece.
    `use_holes` (opt-in por item) transparenta también los huecos ENCERRADOS con
    color de fondo (rueda, rejilla del carrito). Por defecto NO: el flood-fill
    seguro protege los claros legítimos (glare de la lupa, papel, etc.)."""
    x0, y0, x1, y1 = box
    pad = 6
    x0 = max(0, x0 - pad); y0 = max(0, y0 - pad)
    x1 = min(rgb.shape[1], x1 + pad); y1 = min(rgb.shape[0], y1 + pad)
    sub = rgb[y0:y1, x0:x1].copy()
    sub_keep = keep[y0:y1, x0:x1]
    # El vecino que entra en la caja -> pintado de crema para que el quitado lo borre
    bg = _bg_color(rgb).astype(np.uint8)
    outside = ~ndimage.binary_dilation(sub_keep, iterations=3)
    for c in range(3):
        sub[:, :, c] = np.where(outside, bg[c], sub[:, :, c])
    piece = process_piece(sub, tolerance, "holes" if use_holes else "flood", erode_px)
    Image.fromarray(piece, "RGBA").save(out_path)
    return piece.shape[1], piece.shape[0]


def extract_from_manifest():
    import json
    with open(MANIFEST_PATH, encoding="utf-8") as f:
        man = json.load(f)
    targets = {
        "enemigos": (OUT_SPRITES, "enemigo"),
        "armas": (OUT_ICONS, "arma"),
        "artefactos": (OUT_ICONS, "artefacto"),
    }
    totals = {}
    for group, (outdir, prefix) in targets.items():
        os.makedirs(outdir, exist_ok=True)
        made = []
        for sheet, cfg in man.get(group, {}).items():
            if sheet.startswith("_"):      # claves de documentación del manifest
                continue
            path = os.path.join(REF, sheet)
            if not os.path.exists(path):
                print(f"[SKIP {group}] no existe {sheet}")
                continue
            rgb = np.asarray(Image.open(path).convert("RGB"))
            dilate = cfg.get("dilate", 5)
            comps = _piece_components(rgb, dilate)
            names = cfg.get("pieces", [])
            if len(comps) != len(names):
                print(f"[AVISO] {sheet}: detectadas {len(comps)} piezas pero el "
                      f"manifest declara {len(names)} -> REVISAR (tools/segment.py)")
            holes_ids: list = cfg.get("holes", [])   # items con hueco real (rueda, carrito...)
            for i, name in enumerate(names):
                if name == "-" or i >= len(comps):
                    continue
                box, keep = comps[i]
                w, h = _save_masked(rgb, box, keep, os.path.join(outdir, f"{prefix}_{name}.png"),
                                    use_holes=(name in holes_ids))
                print(f"[{prefix}] {prefix}_{name}.png  {w}x{h}%s" % ("  [holes]" if name in holes_ids else ""))
                made.append(name)
            # Regiones a medida (piezas que el detector no separa o parte en dos)
            H, W, _ = rgb.shape
            for reg in cfg.get("regions", []):
                fx0, fy0, fx1, fy1 = reg["box"]
                bx = (int(W * fx0), int(H * fy0), int(W * fx1), int(H * fy1))
                sub = rgb[bx[1]:bx[3], bx[0]:bx[2]]
                local = _piece_components(sub, dilate, min_area_frac=0.002)
                if not local:
                    print(f"[AVISO] región {reg['id']} sin contenido")
                    continue
                keep = np.zeros((H, W), bool)
                if reg.get("mode") == "all":
                    acc = np.zeros(sub.shape[:2], bool)
                    for _, k in local:
                        acc |= k
                else:  # largest
                    acc = max(local, key=lambda t: t[1].sum())[1]
                keep[bx[1]:bx[3], bx[0]:bx[2]] = acc
                ys, xs = np.where(keep)
                box = (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)
                w, h = _save_masked(rgb, box, keep, os.path.join(outdir, f"{prefix}_{reg['id']}.png"),
                                    use_holes=(reg["id"] in cfg.get("holes", [])))
                print(f"[{prefix}] {prefix}_{reg['id']}.png  {w}x{h}  (región)")
                made.append(reg["id"])
        totals[group] = made
        print(f"\n== {group}: {len(made)} piezas ==\n")
    return totals


# ---------------------------------------------------------------------------
# FASE 15 — quitado de fondo del MAPA con dos técnicas (rembg / global LAB).
# ---------------------------------------------------------------------------

_REMBG_SESSION = None


def _rembg_cut(crop_rgb):
    """Quita el fondo con rembg (u2net). Devuelve RGBA recortado al contenido."""
    global _REMBG_SESSION
    from rembg import remove, new_session
    if _REMBG_SESSION is None:
        _REMBG_SESSION = new_session("u2net")
    out = remove(Image.fromarray(crop_rgb), session=_REMBG_SESSION)   # RGBA
    return tight_crop(np.asarray(out.convert("RGBA")))


def _lab_global_cut(crop_rgb, tol, erode_px):
    """Quita TODO el crema por distancia en LAB (sin flood-fill). Para la cerca:
    mata también el crema ENCERRADO entre travesaños. Feather + decontaminación
    de borde vía _finish. Devuelve RGBA recortado."""
    from skimage.color import rgb2lab
    sub = crop_rgb.copy()
    lab = rgb2lab(sub.astype(np.float32) / 255.0)
    border = np.concatenate([lab[0:6].reshape(-1, 3), lab[-6:].reshape(-1, 3),
                             lab[:, 0:6].reshape(-1, 3), lab[:, -6:].reshape(-1, 3)])
    bg_lab = np.median(border, axis=0)
    dist = np.sqrt(((lab - bg_lab) ** 2).sum(axis=2))   # ~deltaE al crema del borde
    keep = dist >= tol
    bg_rgb = _bg_color(sub)
    alpha = _finish(sub, keep, bg_rgb, erode_px)        # limpia + decontamina el borde
    return tight_crop(np.dstack([sub, alpha]))


def _sheet_cream(sheet_rgb):
    """Color del fondo crema medido en una franja de los 4 bordes de la hoja."""
    b = np.concatenate([sheet_rgb[0:8].reshape(-1, 3), sheet_rgb[-8:].reshape(-1, 3),
                        sheet_rgb[:, 0:8].reshape(-1, 3), sheet_rgb[:, -8:].reshape(-1, 3)])
    return np.median(b, axis=0).astype(np.float32)


def _remove_bg_pockets(rgba, cream, color_tol=38.0, lum_min=175.0, max_size=900, std_tol=30.0):
    """Fase 15-A2 punto 1: elimina los BOLSILLOS de fondo ENCERRADOS que la técnica
    principal deja opacos (crema entre las aspas del molino). Como el fondo exterior
    ya está transparente, un bolsillo interior es todo crema opaco que quede.

    Criterio del prompt: quitar solo regiones cuyo color sea ESTADÍSTICAMENTE
    INDISTINGUIBLE del crema del fondo. Análisis POR COMPONENTE (los bolsillos son
    chicos y rodeados de estructura oscura, así que ventanas locales no sirven):
      - BRILLANTE (`lum_min`) y del COLOR EXACTO del crema (`color_tol`): la sombra
        gris dentro del enrejado es más oscura/distinta -> NO se toca (se distingue
        del fondo); un glare es más brillante/azulado -> también se distingue.
      - CHICA (`max_size`): la lana de la vaca / una puerta grande de la casa son
        regiones grandes -> se conservan (protección por tamaño).
      - la vaca además queda protegida por color (su lana tostada es más cálida que
        el crema); un glare, por brillo/tono.
    """
    rgb = rgba[:, :, :3].astype(np.float32)
    al = rgba[:, :, 3]
    lum = rgb.mean(axis=2)
    cand = (al > 128) & (lum > lum_min)
    lab, n = ndimage.label(cand)
    kill = np.zeros(cand.shape, bool)
    for i in range(1, n + 1):
        m = lab == i
        sz = int(m.sum())
        if sz < 10 or sz > max_size:
            continue
        px = rgb[m]
        if np.sqrt(((px.mean(axis=0) - cream) ** 2).sum()) >= color_tol:
            continue     # no es el crema del fondo (vaca tostada, detalle claro distinto)
        if float(px.std(axis=0).mean()) >= std_tol:
            continue     # tiene textura -> no es fondo plano
        kill |= m
    if not kill.any():
        return rgba, 0
    out = rgba.copy()
    out[:, :, 3] = np.where(kill, 0, al)
    return out, int(kill.sum())


def build_map():
    """Regenera SOLO las piezas del mapa (Fase 15). No toca personajes/enemigos/íconos."""
    os.makedirs(OUT, exist_ok=True)
    made = []
    for sheet, cfg in SHEETS.items():
        path = os.path.join(REF, sheet)
        if not os.path.exists(path):
            print(f"[SKIP] no existe {sheet}")
            continue
        rgb = np.asarray(Image.open(path).convert("RGB"))
        cream = _sheet_cream(rgb)
        H, W, _ = rgb.shape
        tech = cfg.get("technique", "rembg")
        for name, x0, y0, x1, y1 in regions_for(cfg, W, H):
            sub = rgb[y0:y1, x0:x1]
            if tech == "global_lab":
                piece = _lab_global_cut(sub, cfg.get("lab_tol", 12.0), cfg.get("erode_px", 1))
            else:
                piece = _rembg_cut(sub)
            # Punto 1: sacar bolsillos de crema encerrados (molino, etc.).
            piece, npk = _remove_bg_pockets(piece, cream)
            fname = f"{cfg['prefix']}_{name}.png"
            Image.fromarray(piece, "RGBA").save(os.path.join(OUT, fname))
            extra = f"  (bolsillos -{npk}px)" if npk else ""
            print(f"[OK/{tech:10s}] {fname:32s} {piece.shape[1]}x{piece.shape[0]}{extra}")
            made.append(fname)

    # Piso: copia directa (full-bleed, sin fondo).
    src, dst = FLOOR
    sp = os.path.join(REF, src)
    if os.path.exists(sp):
        Image.open(sp).convert("RGB").save(os.path.join(OUT, dst))
        print(f"[OK] {dst:32s} (piso full-bleed, sin quitar fondo)")
        made.append(dst)
    print(f"\n{len(made)} archivos de mapa en {OUT}")
    return made


def _contact_block(block, made, cell=150, cols=6, outdir=None):
    """Lámina de verificación de un BLOQUE (lista de (id, path)) sobre un damero.
    Guarda en <outdir>/contact_<block>.png (por defecto capturas_fase20) — cualquier
    crema/halo/recorte malo salta a la vista."""
    from PIL import ImageDraw
    if outdir is None:
        outdir = os.path.join(ROOT, "..", "capturas_fase20")
    os.makedirs(outdir, exist_ok=True)
    n = len(made)
    rows = (n + cols - 1) // cols
    W, H = cols * cell, rows * (cell + 16)
    sheet = Image.new("RGB", (W, H), (40, 40, 46))
    d = ImageDraw.Draw(sheet)
    for y in range(0, H, 10):
        for x in range(0, W, 10):
            if (x // 10 + y // 10) % 2 == 0:
                d.rectangle([x, y, x + 9, y + 9], fill=(58, 58, 66))
    for i, (name, path) in enumerate(made):
        im = Image.open(path).convert("RGBA")
        im.thumbnail((cell - 10, cell - 10), Image.LANCZOS)
        cx = (i % cols) * cell + (cell - im.width) // 2
        cy = (i // cols) * (cell + 16) + (cell - im.height) // 2
        sheet.paste(im, (cx, cy), im)
        d.text(((i % cols) * cell + 4, (i // cols) * (cell + 16) + cell), name[:22], fill=(255, 235, 160))
    dst = os.path.join(outdir, f"contact_{block}.png")
    sheet.save(dst)
    print(f"[contact] {block}: {n} piezas -> {dst}  ({W}x{H})")


def build_icon_sheets():
    """Fase 20: recorta las hojas de ICON_SHEETS con rembg por caja de celda y
    guarda a assets/iconos/<prefix>_<id>.png. Un contact sheet por bloque."""
    os.makedirs(OUT_ICONS, exist_ok=True)
    blocks = {"reliquias jefe.jpg": "reliquias", "drops.jpeg": "drops",
              "items argentinos 1.jpg": "argentinos", "items argentinos 2.jpg": "argentinos",
              "items argentinos 3.jpg": "argentinos"}
    made_by_block = {}
    for sheet_name, cfg in ICON_SHEETS.items():
        path = os.path.join(REF, sheet_name)
        if not os.path.exists(path):
            print(f"[SKIP] no existe {sheet_name}")
            continue
        rgb = np.asarray(Image.open(path).convert("RGB"))
        cream = _sheet_cream(rgb)
        H, W, _ = rgb.shape
        prefix = cfg["prefix"]
        block = blocks.get(sheet_name, "vestimenta")
        made = made_by_block.setdefault(block, [])
        for pid, fx0, fy0, fx1, fy1 in cfg["boxes"]:
            x0, y0 = int(W * fx0), int(H * fy0)
            x1, y1 = int(W * fx1), int(H * fy1)
            sub = rgb[y0:y1, x0:x1]
            piece = _rembg_cut(sub)                       # RGBA recortado al contenido
            piece, _ = _remove_bg_pockets(piece, cream)   # bolsillos de crema encerrados
            out_path = os.path.join(OUT_ICONS, f"{prefix}_{pid}.png")
            Image.fromarray(piece, "RGBA").save(out_path)
            print(f"[{prefix}] {prefix}_{pid}.png  {piece.shape[1]}x{piece.shape[0]}")
            made.append((pid, out_path))
    for block, made in made_by_block.items():
        _contact_block(block, made)
    print(f"\n== iconos: {sum(len(m) for m in made_by_block.values())} piezas en {len(made_by_block)} bloques ==")
    return made_by_block


# --- Jefes (Fase 20-d): cada hoja es UNA imagen full-frame de un jefe (no grilla).
# rembg de toda la imagen -> assets/sprites/boss_<id>.png. El juego les pone su
# propia sombra, así que si rembg deja algo de la sombra/tierra bajo las patas se
# tolera (queda pegado al piso). ---
BOSS_SHEETS = {
    "chancho boss.jpeg":       "chancho",
    "boss capataz.jpg":        "capataz",
    "boss vaca_gigante.jpg":   "vaca_gigante",
    "boss espantapajaros.jpg": "espantapajaros_vivo",
    "boss novia.jpg":          "novia_silo",
    "boss cosechadora.jpg":    "cosechadora",
    "boss patron.jpg":         "patron",
}


def build_boss_sprites():
    """Recorta los 7 jefes (rembg full-frame) -> assets/sprites/boss_<id>.png + contact."""
    os.makedirs(OUT_SPRITES, exist_ok=True)
    made = []
    for sheet, bid in BOSS_SHEETS.items():
        path = os.path.join(REF, sheet)
        if not os.path.exists(path):
            print(f"[SKIP boss] no existe {sheet}")
            continue
        rgb = np.asarray(Image.open(path).convert("RGB"))
        piece = _rembg_cut(rgb)
        out_path = os.path.join(OUT_SPRITES, f"boss_{bid}.png")
        Image.fromarray(piece, "RGBA").save(out_path)
        print(f"[boss] boss_{bid}.png  {piece.shape[1]}x{piece.shape[0]}")
        made.append((bid, out_path))
    _contact_block("bosses", made, cell=200, cols=4)
    print(f"\n== jefes: {len(made)} piezas ==")
    return made


# ---------------------------------------------------------------------------
# FASE 25 — PERSONAJES: cada hoja `<personaje> poses.png` trae 4 poses en fila
# (1 idle · 2 caminata · 3 caminata/variante · 4 daño). En la VACA la 3 es la
# EMBESTIDA. Pipeline de fondo GANADOR = flood-fill desde bordes + bolsillos de
# crema encerrados + decontaminación del halo (los tres pasos que ya usan mapa e
# íconos). Las 4 poses se pegan en un LIENZO COMÚN anclado a los pies (misma
# escala + mismo contacto con el piso en todas) para que el swap de textura del
# ciclo de caminata NO haga saltar el tamaño ni despegar los pies del suelo.
# ---------------------------------------------------------------------------
CHAR_SHEETS = {
    "granjero": "granjero poses.png",
    "hijo": "hijo poses.png",
    "policia": "policia poses.png",
    "vaca": "vaca poses.png",
    "mujer": "mujer poses.png",
    "cientifico": "cientifico poses.png",
    "vagabundo": "vagabundo poses.png",
    "militar": "militar poses.png",
    "hippie": "hippie poses.png",
    "abuelo": "abuelo poses.png",
    "carnicero": "carnicero poses.png",
    "bruja": "bruja poses.png",
    "turro": "turro poses.png",
}
CHAR_POSES = ["idle", "walk_a", "walk_b", "hurt"]
# La VACA es de PERFIL en sus poses de movimiento y la artista la dibujó mirando a
# la IZQUIERDA; el motor toma "sin espejar = mira a la derecha" (dirección +x). Se
# pre-espejan esas poses para que trote/embista hacia donde se mueve. Los bípedos
# son de frente (el flanqueo izq/der es cosmético), así que no se tocan.
CHAR_FLIP = {"vaca": ["walk_a", "walk_b", "hurt"]}


def _four_bands(fg, W):
    """4 rangos [x0,x1) que separan las 4 figuras de la hoja por los 3 huecos
    verticales (columnas de fondo) más anchos. Robusto ante bandas de ancho
    desigual: no parte en cuartos iguales, corta donde realmente hay aire."""
    prof = fg.sum(0).astype(float)
    thr = max(3.0, prof.max() * 0.04)
    empty = prof < thr
    runs, s = [], None
    for x in range(W):
        if empty[x] and s is None:
            s = x
        elif not empty[x] and s is not None:
            runs.append((s, x)); s = None
    if s is not None:
        runs.append((s, W))
    internal = [r for r in runs if r[0] > 0 and r[1] < W]     # huecos que no tocan el borde
    internal.sort(key=lambda r: r[1] - r[0], reverse=True)
    seps = sorted((r[0] + r[1]) // 2 for r in internal[:3])
    bounds = [0] + seps + [W]
    return [(bounds[i], bounds[i + 1]) for i in range(4)]


def _cut_sheet_cream(rgb):
    """Quita el crema de TODA la hoja: flood-fill desde los bordes + decontaminación
    del halo (via _finish) + bolsillos de crema encerrados. Devuelve RGBA."""
    sub = rgb.copy()                                   # _finish ajusta el RGB in-place
    alpha = cream_alpha(sub, tolerance=40, erode_px=1)  # flood-fill + decontaminación
    rgba = np.dstack([sub, alpha])
    rgba, npk = _remove_bg_pockets(rgba, _sheet_cream(rgb), max_size=4000)   # bolsillos entre brazos/piernas
    return rgba, npk


def build_characters():
    """Recorta las 13 hojas de poses -> assets/sprites/personaje_<id>_<pose>.png
    y una lámina de control en capturas_fase25/."""
    os.makedirs(OUT_SPRITES, exist_ok=True)
    made, missing = [], []
    for cid, sheet in CHAR_SHEETS.items():
        path = os.path.join(REF, sheet)
        if not os.path.exists(path):
            print(f"[SKIP char] no existe '{sheet}' -> {cid} queda con la silueta")
            missing.append(cid)
            continue
        rgb = np.asarray(Image.open(path).convert("RGB"))
        H, W, _ = rgb.shape
        rgba, npk = _cut_sheet_cream(rgb)
        fg = ndimage.binary_opening(rgba[:, :, 3] > 8, iterations=1)
        bands = _four_bands(fg, W)
        figs = []                                       # bbox de cada figura en su banda
        for bx0, bx1 in bands:
            ys, xs = np.where(fg[:, bx0:bx1])
            if len(xs) == 0:
                figs.append(None); continue
            figs.append((bx0 + int(xs.min()), int(ys.min()),
                         bx0 + int(xs.max()) + 1, int(ys.max()) + 1))
        valid = [f for f in figs if f is not None]
        if not valid:
            print(f"[AVISO char] {cid}: no se detectaron figuras -> silueta")
            missing.append(cid)
            continue
        pad = 6
        cw = max(f[2] - f[0] for f in valid) + pad * 2  # lienzo común (misma escala)
        ch = max(f[3] - f[1] for f in valid) + pad * 2
        n_ok = 0
        for i, pose in enumerate(CHAR_POSES):
            f = figs[i] if i < len(figs) else None
            if f is None:
                print(f"[char] {cid}: falta pose {pose} (fallback procedural en juego)")
                continue
            x0, y0, x1, y1 = f
            fw, fh = x1 - x0, y1 - y0
            canvas = np.zeros((ch, cw, 4), np.uint8)
            dx = (cw - fw) // 2                          # centrado horizontal (pivote estable al espejar)
            dy = ch - pad - fh                           # anclado a los pies (abajo)
            canvas[dy:dy + fh, dx:dx + fw] = rgba[y0:y1, x0:x1]
            if pose in CHAR_FLIP.get(cid, []):
                canvas = canvas[:, ::-1, :]      # espejo horizontal (perfil de la vaca)
            Image.fromarray(canvas, "RGBA").save(
                os.path.join(OUT_SPRITES, f"personaje_{cid}_{pose}.png"))
            n_ok += 1
        made.append((cid, os.path.join(OUT_SPRITES, f"personaje_{cid}_idle.png")))
        pk = f"  bolsillos -{npk}px" if npk else ""
        print(f"[char] {cid}: {n_ok}/4 poses  lienzo {cw}x{ch}{pk}")
    outdir = os.path.join(ROOT, "..", "capturas_fase25")
    _contact_block("personajes", made, cell=190, cols=5, outdir=outdir)
    print(f"\n== personajes: {len(made)}/13 hojas recortadas ==")
    if missing:
        print(f"   sin hoja (silueta): {', '.join(missing)}")
    return made


def main():
    build_map()
    # Armas + artefactos + enemigos (todo por manifest, Fase 11)
    extract_from_manifest()


if __name__ == "__main__":
    if "--map" in sys.argv:
        build_map()               # Fase 15: SOLO el mapa (no toca íconos/enemigos)
    elif "--fase11" in sys.argv:
        extract_from_manifest()   # solo lo nuevo, sin regenerar el mapa
    elif "--icons" in sys.argv:
        build_icon_sheets()       # Fase 20: reliquias + drops + vestimenta + argentinos
    elif "--bosses" in sys.argv:
        build_boss_sprites()      # Fase 20-d: los 7 jefes
    elif "--chars" in sys.argv:
        build_characters()        # Fase 25: los 13 personajes (4 poses c/u)
    else:
        main()
