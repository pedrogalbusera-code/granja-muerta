## Fonts: la identidad tipográfica del juego, CENTRALIZADA (mini-fase tipografía).
##
## UN solo lugar decide qué fuente usa cada ROL. Ninguna escena ni script carga una
## fuente por su cuenta (nada de rutas .ttf hardcodeadas por ahí): o el theme global
## (default_font = Cabin Condensed) los cubre solo, o piden un rol con los helpers
## `as_smallcaps/as_body/as_body_italic/as_display/as_game_title/as_damage`.
##
## Elección de Lau (ESTILO.md "TIPOGRAFÍA OFICIAL", refinada por chat 25/07):
##   - smallcaps (Vollkorn SC bold) → nombres de items/armas: cartas de tienda, fichas de
##     colección, pickup. Versalitas: elegantes, compactas, ayudan al desborde de nombres.
##   - body (Vollkorn) / body_italic → descripciones, códice y tooltips. Itálica = humor/flavor.
##   - hud (Cabin Condensed) → HUD, botones, stats, números, panel Tab. Es el DEFAULT del theme.
##   - damage (Cabin Condensed Bold + contorno de tinta) → números de daño flotantes.
##   - display (Rye) → "RONDA X", VICTORIA/MORISTE, nombres de jefe (legible en palabras largas).
##   - game_title (Smokum) → SOLO el título del juego en la pantalla de inicio (western; no se
##     usa en ningún otro lado para que no pierda fuerza).
extends Node

const DISPLAY_FILE := "res://assets/fonts/Rye-Regular.ttf"        # RONDA/victoria/jefes/menús
const GAME_TITLE_FILE := "res://assets/fonts/Smokum-Regular.ttf"  # SOLO el título del juego

# Contorno de tinta, coherente con el entintado del arte (Fase 13). Para todo texto que
# vive sobre el mundo: números de daño, popups, nombres flotantes.
const INK_OUTLINE := Color(0.09, 0.07, 0.06, 1.0)

var body: FontFile               # Vollkorn regular (serif de lectura)
var body_italic: FontFile        # Vollkorn itálica (humor/flavor)
var body_bold: FontVariation     # Vollkorn bold (para [b] en RichText)
var smallcaps: FontFile          # Vollkorn SC Bold (versalitas — nombres)
var smallcaps_regular: FontFile  # Vollkorn SC Regular (por si se necesita más liviano)
var hud: FontFile                # Cabin Condensed (HUD/botones/stats — DEFAULT)
var hud_bold: FontFile           # Cabin Condensed Bold (números de daño)
var display: FontFile            # Rye (títulos in-game)
var game_title: FontFile         # Smokum (solo el título del juego)

var theme: Theme

func _ready() -> void:
	body = load("res://assets/fonts/Vollkorn-Variable.ttf")
	body_italic = load("res://assets/fonts/Vollkorn-Italic-Variable.ttf")
	smallcaps = load("res://assets/fonts/VollkornSC-Bold.ttf")
	smallcaps_regular = load("res://assets/fonts/VollkornSC-Regular.ttf")
	hud = load("res://assets/fonts/CabinCondensed-Regular.ttf")
	hud_bold = load("res://assets/fonts/CabinCondensed-Bold.ttf")
	display = load(DISPLAY_FILE)
	game_title = load(GAME_TITLE_FILE)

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
	# DEFAULT = Cabin Condensed: cubre HUD, botones, stats, números y todo texto sin rol.
	theme.default_font = hud
	theme.default_font_size = 16

	# Tooltips nativos (tooltip_text de las fichas de colección) → serif Vollkorn.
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

## Títulos in-game: RONDA X, VICTORIA/MORISTE, nombres de jefe, títulos de menú.
func as_display(l: Control) -> void:
	l.add_theme_font_override(&"font", display)

## SOLO el título del juego en la pantalla de inicio (Smokum, western). Ningún otro uso.
func as_game_title(l: Control) -> void:
	l.add_theme_font_override(&"font", game_title)

## Números de daño / texto crudo sobre el mundo: Cabin Bold + contorno de tinta grueso,
## para leerse sobre cualquier fondo (piso dorado de día, negro de noche).
func as_damage(l: Label, outline: int = 5) -> void:
	l.add_theme_font_override(&"font", hud_bold)
	l.add_theme_color_override(&"font_outline_color", INK_OUTLINE)
	l.add_theme_constant_override(&"outline_size", outline)

## Solo el contorno de tinta (para popups/nombres flotantes que ya tienen su fuente/rol).
func ink_outline(l: Label, size: int = 4) -> void:
	l.add_theme_color_override(&"font_outline_color", INK_OUTLINE)
	l.add_theme_constant_override(&"outline_size", size)
