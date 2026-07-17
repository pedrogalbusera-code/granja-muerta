// actor_art.gdshader — Fase 11.
// El sprite real del enemigo necesita los MISMOS efectos que tenía el
// placeholder Polygon2D, que se hacían con `body.color`:
//   - tint:  tierra al emerger, color de élite, etc.  (multiplica)
//   - flash: golpe recibido -> blanco.  (con un Polygon2D alcanzaba color=WHITE,
//            pero sobre una textura eso NO aclara nada: hace falta mezclar)
//   - outline: contorno oscuro para que el zombie no se pierda contra el pasto
//              ni contra la oscuridad de dif 5-6 (legibilidad ante todo).
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 outline_color : source_color = vec4(0.05, 0.04, 0.06, 1.0);
uniform float outline_width : hint_range(0.0, 4.0) = 1.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (outline_width > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE * outline_width;
		// Si el píxel es transparente pero tiene vecinos opacos -> es borde.
		float a = 0.0;
		a = max(a, texture(TEXTURE, UV + vec2(px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a);
		a = max(a, texture(TEXTURE, UV + vec2(0.0, px.y)).a);
		a = max(a, texture(TEXTURE, UV - vec2(0.0, px.y)).a);
		a = max(a, texture(TEXTURE, UV + px * 0.7071).a);
		a = max(a, texture(TEXTURE, UV - px * 0.7071).a);
		a = max(a, texture(TEXTURE, UV + vec2(px.x, -px.y) * 0.7071).a);
		a = max(a, texture(TEXTURE, UV + vec2(-px.x, px.y) * 0.7071).a);
		if (c.a < 0.95 && a > 0.05) {
			vec4 o = outline_color;
			o.a *= a;
			c = mix(o, c, c.a);
		}
	}
	c.rgb *= tint.rgb;
	c.a *= tint.a;
	c.rgb = mix(c.rgb, vec3(1.0), flash);
	COLOR = c;
}
