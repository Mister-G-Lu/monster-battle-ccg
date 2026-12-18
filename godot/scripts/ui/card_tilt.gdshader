shader_type canvas_item;
render_mode unshaded;

uniform vec2 tilt = vec2(0.0);
uniform vec2 dimensions = vec2(280.0, 306.0);
varying vec2 uv_weighted;
varying float weight;

void vertex() {
	vec2 p = (VERTEX - dimensions * 0.5) / dimensions.y;
	float sx = sin(tilt.x), cx = cos(tilt.x);
	float sy = sin(tilt.y), cy = cos(tilt.y);
	float y = p.y * cx;
	float z = p.y * sx;
	float x = p.x * cy + z * sy;
	z = -p.x * sy + z * cy;
	weight = 1.0 / (1.0 + z / 1.8);
	VERTEX = vec2(x, y) * weight * dimensions.y + dimensions * 0.5;
	uv_weighted = UV * weight;
}

void fragment() {
	vec2 card_uv = uv_weighted / weight;
	vec4 ink = texture(TEXTURE, card_uv);
	float sheen = pow(max(0.0, 1.0 - abs(card_uv.x + card_uv.y * 0.55 - 0.75 - tilt.y * 1.3) * 4.0), 3.0);
	ink.rgb += vec3(0.22, 0.18, 0.11) * sheen * length(tilt);
	COLOR = ink;
}
