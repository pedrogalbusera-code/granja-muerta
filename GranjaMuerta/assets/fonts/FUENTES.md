# Fuentes de Granja Muerta — familias, roles y licencias

Todas libres para uso comercial. Los archivos de licencia están en esta misma carpeta;
**incluir la licencia correspondiente al publicar/distribuir el build.**

| Archivo(s)                                   | Familia         | Rol en el juego                                   | Licencia            |
|----------------------------------------------|-----------------|---------------------------------------------------|---------------------|
| `Alegreya-Variable.ttf`, `Alegreya-Italic-Variable.ttf` | Alegreya (serif) | Descripciones, códice, tooltips, panel Tab. Itálica = humor/flavor. | OFL 1.1 (`OFL-Alegreya.txt`) |
| `AlegreyaSC-Regular.ttf`, `AlegreyaSC-Bold.ttf` | Alegreya SC (versalitas) | Nombres de items/armas: cartas de tienda, fichas de colección, pickup. | OFL 1.1 (`OFL-AlegreyaSC.txt`) |
| `AlegreyaSans-Regular.ttf`, `AlegreyaSans-Bold.ttf` | Alegreya Sans | HUD, botones, stats, números. Bold = números de daño. **Default del theme.** | OFL 1.1 (`OFL-AlegreyaSans.txt`) |
| `Rye-Regular.ttf`                            | Rye (display)   | **Títulos** (elegida): nombre del juego, RONDA X, victoria/derrota, jefes, menús. | OFL 1.1 (`OFL-Rye.txt`) |
| `Smokum-Regular.ttf`                         | Smokum (display) | Alternativa de título (comparada, no usada por default). | Apache 2.0 (`LICENSE-Smokum-Apache.txt`) |

## Notas

- La asignación por rol vive en `res://scripts/autoload/Fonts.gd` (autoload `Fonts`), que
  construye el `Theme` global. Para cambiar la display de títulos, editar `Fonts.DISPLAY_FILE`.
- Verificación de glifos del castellano rioplatense (tildes, ñ, ¿¡): `python tools/font_glyphcheck.py`.
- Especímenes/comparativa: `python tools/type_specimen.py` → `capturas_tipografia/`.
- Alegreya se bajó como fuente VARIABLE (un `.ttf` cubre regular y bold vía eje `wght`);
  el bold del serif se deriva con un `FontVariation` en `Fonts.gd`. Alegreya SC y Sans son estáticas.
