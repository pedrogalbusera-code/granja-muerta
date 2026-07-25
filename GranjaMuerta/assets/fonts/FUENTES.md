# Fuentes de Granja Muerta — familias, roles y licencias

Elección definitiva de Lau (ESTILO.md "TIPOGRAFÍA OFICIAL"). Todas libres para uso
comercial; los archivos de licencia están en esta misma carpeta. **Incluir la licencia
correspondiente al publicar/distribuir el build.**

| Archivo(s)                                       | Familia            | Rol en el juego                                                    | Licencia            |
|--------------------------------------------------|--------------------|-------------------------------------------------------------------|---------------------|
| `Vollkorn-Variable.ttf`, `Vollkorn-Italic-Variable.ttf` | Vollkorn (serif) | Descripciones, códice, tooltips, panel Tab. Itálica = humor/flavor. | OFL 1.1 (`OFL-Vollkorn.txt`) |
| `VollkornSC-Bold.ttf`, `VollkornSC-Regular.ttf`  | Vollkorn SC (versalitas) | Nombres de items/armas: cartas de tienda, fichas de colección, pickup. | OFL 1.1 (`OFL-VollkornSC.txt`) |
| `CabinCondensed-Regular.ttf`, `CabinCondensed-Bold.ttf` | Cabin Condensed (sans) | HUD, botones, stats, números, panel Tab. Bold = números de daño. **Default del theme.** | OFL 1.1 (`OFL-CabinCondensed.txt`) |
| `Rye-Regular.ttf`                                | Rye (display)      | Títulos in-game: "RONDA X", VICTORIA/MORISTE, nombres de jefe, menús. | OFL 1.1 (`OFL-Rye.txt`) |
| `Smokum-Regular.ttf`                             | Smokum (display)   | **SOLO** el título del juego en la pantalla de inicio ("LA GRANJA MUERTA"). | Apache 2.0 (`LICENSE-Smokum-Apache.txt`) |

## Notas

- La asignación por rol vive en `res://scripts/autoload/Fonts.gd` (autoload `Fonts`), que
  construye el `Theme` global. Roles configurables: `DISPLAY_FILE` (Rye) y `GAME_TITLE_FILE` (Smokum).
- Vollkorn SC se usa en **bold** para los nombres (versalitas con cuerpo); regular queda de reserva.
- Verificación de glifos del castellano rioplatense (tildes, ñ, ¿¡): `python tools/font_glyphcheck.py`.
- Especímenes: `python tools/type_specimen.py` → `capturas_tipografia/`.
- Vollkorn se bajó como fuente VARIABLE (un `.ttf` cubre regular y bold vía eje `wght`); el bold
  del serif se deriva con un `FontVariation` en `Fonts.gd`. Vollkorn SC y Cabin Condensed son estáticas.
- Smokum es Apache-2.0 (está bajo `apache/` en el repo de Google Fonts, no `ofl/`); igual de libre/comercial.
