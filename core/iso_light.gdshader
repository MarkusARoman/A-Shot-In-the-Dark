shader_type canvas_item;

// Iso lighting. Every pixel is lit by the ground point it stands on, not by
// where it happens to be on screen:
//   light_mode 0: floor   - the pixel is its own ground point
//   light_mode 1: walls   - cube faces drop down onto the cube's base
//                           (64x64 atlas cells, column 0 below the top row is
//                           the rock / stump / thicket)
//   light_mode 2: sprites - the whole sprite is lit from its feet
// vis_tex has one texel per angle around the player holding the distance to
// the first wall (vision.gd writes it every frame).

uniform sampler2D vis_tex : filter_linear, repeat_enable;
uniform float vis_count = 360.0;

uniform vec2 origin = vec2(0.0);   // player's feet (world px)
uniform float aim = 0.0;           // ground angle of the light cone
uniform float half_fov = 0.87;
uniform float ambient_range = 120.0;
uniform float view_range = 480.0;
uniform float falloff = 1.7;
uniform float flick = 1.0;
uniform float enabled = 1.0;       // 0 = lighting off (map / soul sight)
uniform float y_scale = 0.5;       // tile height / tile width

uniform int light_mode = 0;
uniform float reveal = 0.0;        // how far past the first wall stays lit (walls)
uniform float lift = 0.0;          // walls stacked on walls are drawn this much higher
uniform float soft = 40.0;         // how gradually light fades out behind a wall
uniform float spread = 0.09;       // sideways blur of shadow edges (radians)

varying vec2 wpos;
varying float sprite_scale;

// PI and TAU are built into the shader language


void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	sprite_scale = length(MODEL_MATRIX[1].xy);
}

// 1 in the middle, 0 at the edge, flat at both ends so there is no hard ring
float pool(float x, float p) {
	return pow(clamp(1.0 - x * x, 0.0, 1.0), p);
}

// 0 = behind a wall, 1 = in plain view
// averaged over nearby angles (gaussian-ish) so shadow edges fade out smoothly
float seen_at(float ang, float rho) {
	// a bit wider up close so shadows don't pinch to a point at the player
	float spread_a = spread + 4.0 / max(rho, 24.0);
	float sum = 0.0;
	float total = 0.0;

	for (int i = -6; i <= 6; i++) {
		float k = float(i) / 6.0;
		float weight = exp(-3.0 * k * k);
		float u = fract((ang + k * spread_a) / TAU) + 0.5 / vis_count;
		float wall = texture(vis_tex, vec2(u, 0.5)).r;

		sum += weight * (1.0 - smoothstep(wall + reveal, wall + reveal + soft, rho));
		total += weight;
	}

	return sum / total;
}

// tiny noise against banding in the dark gradients
float dither(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
}

void fragment() {
	// --- the ground point under this pixel
	vec2 g = wpos;

	if (light_mode == 1) {
		vec2 px = UV / TEXTURE_PIXEL_SIZE;   // pixel in the atlas
		vec2 cell = floor(px / 64.0);
		vec2 l = px - cell * 64.0;           // pixel in its 64x64 cell
		vec2 ground_local;

		if (cell.x < 0.5 && cell.y > 0.5) {
			// rock, stump, thicket: lit as a whole from the middle of the base
			ground_local = vec2(32.0, 48.0);
		} else {
			// cube: top face drops straight down onto the base, side faces onto
			// the lower edges of the base diamond
			float base_y = 64.0 - abs(l.x - 32.0) * 0.5;
			ground_local = vec2(l.x, min(l.y + 32.0, base_y));
		}

		g = wpos + ground_local - l + vec2(0.0, lift);
	} else if (light_mode == 2) {
		g = wpos + vec2(0.0, (1.0 - UV.y) / TEXTURE_PIXEL_SIZE.y * sprite_scale);
	}

	// --- distance / angle on the ground plane (circles stay circles)
	vec2 d = g - origin;
	d.y /= y_scale;
	float rho = length(d);
	float ang = atan(d.y, d.x);

	// --- cone in front, small circle all around
	float da = abs(mod(ang - aim + PI, TAU) - PI);
	float w = smoothstep(0.0, 1.0, (half_fov - da) / (half_fov * 0.6));
	float reach = mix(ambient_range, view_range, w);

	float cone = w * pool(rho / reach, falloff);
	float amb = pool(rho / ambient_range, 2.0);

	// soft union, max() leaves a crease where the two meet
	float lit = 1.0 - (1.0 - cone) * (1.0 - amb);
	lit = clamp(lit * flick * seen_at(ang, rho), 0.0, 1.0);

	// warmer towards the edge of the light
	vec3 tint = mix(vec3(1.0, 0.8, 0.6), vec3(1.0), smoothstep(0.0, 0.8, lit));
	vec3 col = COLOR.rgb * lit * tint;

	// dither only where there is light, unlit stays pure black
	col += dither(FRAGCOORD.xy) * step(0.002, lit) / 255.0;

	// enabled = 0 turns the lighting off (map / soul sight)
	COLOR.rgb = mix(COLOR.rgb, max(col, vec3(0.0)), step(0.5, enabled));
}
