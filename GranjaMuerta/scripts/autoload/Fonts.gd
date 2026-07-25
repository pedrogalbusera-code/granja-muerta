## Fonts: la identidad tipográfica del juego, CENTRALIZADA (mini-fase tipografía).
##
## UN solo lugar decide qué fuente usa cada ROL. Ninguna escena ni script carga una
## fuente por su cuenta (nada de rutas .ttf hardcodeadas por ahí): o el theme global
## (default_font = Alegreya Sans) los cubre solo, o piden un rol con los helpers
## `as_smallcaps/as_body/as_body_italic/as_display/as_damage`.
##
## Roles (del prompt de la fase):
##   - smallcaps (Alegreya SC) → nombres de items/armas en cartas de tienda y fichas de
##     colección. Versalitas: elegantes, compactas, y ocupan menos que las mayúsculas
##     (ayudan al desborde de nombres largos).
##   - body (Alegreya) / body_italic → descripciones, textos del códice y tooltips.
##     La itálica es para el humor/flavor.
##   - hud (Alegreya Sans) → HUD, botones, stats, números. Es el DEFAULT del theme, así
##     que todo lo que no pida otro rol ya sale en Sans (lo más legible en chico).
##   - damage (Alegreya Sans Bold + contorno de tinta) → números de daño flotantes y todo
##     texto sobre el mundo (deben leerse sobre cualquier fondo).
##   - display → títulos: nombre del juego, "RONDA X", VICTORIA/DERROTA, nombres de jefe.
extends Node

# Display elegida tras la comparativa Rye vs Smokum (capturas_tipografia/display_compare.png):
# Rye — western/rústica pero LEGIBLE en palabras largas ("VICTORIA", nombres de jefe);
# Smokum es más pesada/circense y se empasta en textos de varias letras. Cambiar una sola
# línea acá cambia TODOS los títulos del juego.
const DISPLAY_FILE := "res://assets/fonts/Rye-Regular.ttf"

# Contorno de tinta, coherente con el entintado del arte (Fase 13). Para todo texto que
# vive sobre el mundo: números de daño, popups, nombres flotantes.
const INK_OUTLINE := Color(0.09, 0.07, 0.06, 1.0)

var body: FontFile               # Alegreya regular (serif de lectura)
var body_italic: FontFile        # Alegreya itálica (humor/flavor)
var body_bold: FontVariation     # Alegreya bold (para [b] en RichText)
var smallcaps: FontFile          # Alegreya SC (versalitas — nombres)
var smallcaps_bold: FontFile
var hud: FontFile                # Alegreya Sans (HUD/botones/stats — DEFAULT)
var hud_bold: FontFile           # Alegreya Sans Bold (números de daño)
var display: FontFile            # display rústica (títulos)

var theme: Theme

func _ready() -> void:
	body = load("res://assets/fonts/Alegreya-Variable.ttf")
	body_italic = load("res://assets/fonts/Alegreya-Italic-Variable.ttf")
	smallcaps = load("res://assets/fonts/AlegreyaSC-Regular.ttf")
	smallcaps_bold = load("res://assets/fonts/AlegreyaSC-Bold.ttf")
	hud = load("res://assets/fonts/AlegreyaSans-Regular.ttf")
	hud_bold = load("res://assets/fonts/AlegreyaSans-Bold.ttf")
	display = load(DISPLAY_FILE)

	# Bold del serif derivado de la variable (para negritas de RichText del panel Tab).
	body_bold = FontVariation.new()
	body_bold.base_font = body
	body_bold.variation_opentype = { &"wght": 700 }

	_build_theme()

## Construye el theme por defecto y lo aplica a TODO el árbol vía la Window raíz.
## La Window raíz persiste entre cambios de escena, así que el theme rige en la casa,
## la arena, la tienda y todos los overlays sin registrarlo escena por escena.
func _build_theme() -> void:
	theme = Theme.new()
	# DEFAULT = Alegreya Sans: cubre HUD, botones, stats, números y todo texto sin rol.
	theme.default_font = hud
	theme.default_font_size = 16

	# Tooltips nativos (tooltip_text de las fichas de colección) → serif Alegreya.
	theme.set_font("font", "TooltipLabel", body)

	# RichTextLabel (panel de build Tab, detalle de tienda): texto de lectura → serif,
	# con negrita/itálica propias para que [b]/[i] no caigan a la default.
	theme.set_font("normal_font", "RichTextLabel", body)
	theme.set_font("bold_font", "RichTextLabel", body_bold)
	theme.set_font("italics_font", "RichTextLabel", body_italic)
	theme.set_font("bold_italics_font", "RichTextLabel", body_italic)
	theme.set_font("mono_font", "RichTextLabel", hud)

	get_tree().root.theme = theme

# ---------- Appliers por rol (add_theme_font_override centralizado) ----------

func as_smallcaps(l: Control) -> void:
	l.add_theme_font_override(&"font", smallcaps)

func as_body(l: Control) -> void:
	l.add_theme_font_override(&"font", body)

func as_body_italic(l: Control) -> void:
	l.add_theme_font_override(&"font", body_italic)

func as_hud(l: Control) -> void:
	l.add_theme_font_override(&"font", hud)

func as_hud_bold(l: Control) -> void:
	l.add_theme_font_override(&"font", hud_bold)

func as_display(l: Control) -> void:
	l.add_theme_font_override(&"font", display)

## Números de daño / texto crudo sobre el mundo: Sans Bold + contorno de tinta grueso,
## para leerse sobre cualquier fondo (piso dorado de día, negro de noche).
func as_damage(l: Label, outline: int = 5) -> void:
	l.add_theme_font_override(&"font", hud_bold)
	l.add_theme_color_override(&"font_outline_color", INK_OUTLINE)
	l.add_theme_constant_override(&"outline_size", outline)

## Solo el contorno de tinta (para popups/nombres flotantes que ya tienen su fuente/rol).
func ink_outline(l: Label, size: int = 4) -> void:
	l.add_theme_color_override(&"font_outline_color", INK_OUTLINE)
	l.add_theme_constant_override(&"outline_size", size)
