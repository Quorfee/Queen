shader_type canvas_item;

uniform sampler2D vista : source_color, filter_linear, repeat_disable;
uniform float vista_aspect = 0.5;
uniform float rect_aspect = 0.5;

void fragment() {
	// Cover the rect, anchored slightly above centre so the horizon stays in view.
	vec2 span = rect_aspect > vista_aspect ? vec2(1.0, vista_aspect / rect_aspect) : vec2(rect_aspect / vista_aspect, 1.0);
	span *= 0.965;
	vec2 drift = vec2(sin(TIME * 0.045), cos(TIME * 0.036)) * 0.012;
	vec2 uv = (UV - 0.5) * span + vec2(0.5, 0.49) + drift;
	vec3 base = texture(vista, uv).rgb;
	// Only blue-green pixels below the horizon ripple.
	float water = smoothstep(0.02, 0.14, base.b - base.r) * smoothstep(0.46, 0.60, uv.y);
	vec2 ripple = vec2(sin(uv.y * 210.0 + TIME * 1.3) + sin(uv.y * 87.0 - TIME * 0.9), 0.0) * 0.0011 * water;
	COLOR = vec4(texture(vista, uv + ripple).rgb, 1.0);
}
