shader_type sky;
render_mode use_half_res_pass, use_quarter_res_pass;
// The whole sky: air that scatters sunlight, clouds with real depth, rain
// hanging under them, the sun, the moon, and the real stars.
// The air is drawn at quarter size and the clouds at half size, then joined.
// World directions: x east, y up, z south. Distances in here are kilometres.

global uniform float gfx_time;
global uniform vec3 gfx_sun_dir;
global uniform vec3 gfx_moon_dir;
global uniform float gfx_flash;

uniform sampler3D cloud_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D stars_tex : repeat_disable, filter_nearest;

uniform float exposure = 13.0;
uniform float night_glow = 1.0;
uniform bool stars_on = true;
uniform mat3 to_stars;              // world direction -> star map direction
uniform int cloud_steps = 28;       // 0 = none, 1 = one flat layer
uniform float cloud_cover = 0.45;
uniform vec2 cloud_shift;           // how far the wind has carried the clouds
uniform vec2 wind;                  // km per second
uniform float shot_time;            // gfx_time when the numbers below were set
uniform vec3 light_dir = vec3(0.0, 1.0, 0.0);   // sun by day, moon by night
uniform vec3 light_col = vec3(1.0);
uniform vec3 ambient_col = vec3(0.5);
uniform vec4 cells[6];              // rain clouds: x, z, size, strength
uniform int cell_count = 0;
uniform bool rain_on = true;
uniform vec2 viewer;                // not POSITION: using that would redo the haze every step you take
uniform vec3 gloom = vec3(0.0);     // colour and (via gloom_amount) strength of the murk inside rain
uniform float gloom_amount = 0.0;

const float R = 6360.0;
const vec3 RAYLEIGH = vec3(5.80, 13.56, 33.10) * 1e-3;
const vec3 OZONE = vec3(0.65, 1.88, 0.085) * 1e-3;
const float MIE = 4.4e-3;
const float BASE = 1.05;
const float TOP = 2.5;

// How much air a ray passes through on its way out of the atmosphere.
float chapman(float h, float cosz, float scale) {
	float x = (R + h) / scale;
	float c = sqrt(1.5708 * x);
	float dens = exp(-h / scale);
	if (cosz >= 0.0) {
		return scale * dens * c / (c * cosz + 1.0);
	}
	float s = sqrt(max(0.0, 1.0 - cosz * cosz));
	float x0 = s * x;
	return scale * dens * (2.0 * sqrt(1.5708 * x0) * exp(min(x - x0, 30.0)) - c / (1.0 - c * cosz));
}

vec3 light_through(float h, float cosz) {
	return exp(-(RAYLEIGH * chapman(h, cosz, 8.0) + (MIE * 1.1) * chapman(h, cosz, 1.2) + OZONE * chapman(h, cosz, 11.0) * 0.9));
}

vec3 air(vec3 dir, vec3 sun, int steps) {
	dir.y = max(dir.y, 0.004);
	float b = R * dir.y;
	float len = sqrt(b * b + 2.0 * R * 60.0) - b;
	float mu = dot(dir, sun);
	float pr = 0.0597 * (1.0 + mu * mu);
	float g = 0.77;
	float pm = 0.0796 * (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * mu, 1.5);
	vec3 depth = vec3(0.0);
	vec3 sum = vec3(0.0);
	float t0 = 0.0;
	for (int i = 0; i < steps; i++) {
		float f = (float(i) + 1.0) / float(steps);
		float t1 = len * f * f;
		float ds = t1 - t0;
		float t = mix(t0, t1, 0.5);
		vec3 p = dir * t + vec3(0.0, R, 0.0);
		float r = length(p);
		float h = r - R;
		float dr = exp(-h / 8.0);
		float dm = exp(-h / 1.2);
		vec3 step_depth = (RAYLEIGH * dr + MIE * 1.1 * dm + OZONE * max(0.0, 1.0 - abs(h - 25.0) / 15.0)) * ds;
		vec3 seen = exp(-(depth + step_depth * 0.5));
		float cosz = dot(p, sun) / r;
		vec3 lit = light_through(h, cosz);
		// light that has bounced around the sky more than once
		vec3 bounced = vec3(0.045, 0.05, 0.055) * smoothstep(-0.14, 0.25, cosz);
		sum += seen * ds * (RAYLEIGH * dr * (lit * pr + bounced) + MIE * dm * (lit * pm + bounced));
		depth += step_depth;
		t0 = t1;
	}
	return sum * exposure;
}

vec3 night_air(float y) {
	return mix(vec3(0.030, 0.043, 0.066), vec3(0.008, 0.013, 0.027), sqrt(clamp(y, 0.0, 1.0))) * night_glow;
}

vec2 cell_pos(int i) {
	return cells[i].xy + wind * (gfx_time - shot_time);
}

float cell_cover(vec2 p) {
	float c = 0.0;
	for (int i = 0; i < cell_count; i++) {
		vec2 d = p - cell_pos(i);
		float r = cells[i].z * 2.1;
		c = max(c, cells[i].w * exp(-dot(d, d) / (r * r)));
	}
	return c;
}

float cover_at(vec2 p) {
	vec2 q = p - cloud_shift - wind * (gfx_time - shot_time);
	float n = textureLod(noise_tex, q * 0.043, 0.0).r * 0.75 + textureLod(noise_tex, q * 0.17, 0.0).b * 0.25;
	float c = smoothstep(1.0 - cloud_cover - 0.2, 1.0 - cloud_cover + 0.22, n);
	return max(c, smoothstep(0.05, 0.7, cell_cover(p)));
}

// size: how long the step is, so detail too small to catch is smoothed over instead of turning into streaks
float cloud(vec3 p, float cov, bool fine, float size) {
	float h = clamp((p.y - BASE) / (TOP - BASE), 0.0, 1.0);
	vec3 q = vec3(p.x - cloud_shift.x - wind.x * (gfx_time - shot_time), p.y, p.z - cloud_shift.y - wind.y * (gfx_time - shot_time));
	float shape = textureLod(cloud_noise, q * 0.31, max(0.0, log2(size * 19.8) - 0.8)).r;
	float profile = smoothstep(0.0, 0.1, h) * smoothstep(1.0, mix(0.2, 0.65, cov), h);
	// big cauliflower lobes bite into the shape, then a ragged edge
	float b = textureLod(cloud_noise, q * 0.66 + 0.37, max(0.0, log2(size * 42.0) - 1.2)).g;
	float b2 = !fine ? 0.5 : textureLod(cloud_noise, q * 1.35 + 0.11, max(0.0, log2(size * 86.0) - 1.2)).g;
	float d = clamp((shape * profile - (1.0 - cov) * 0.66 - 0.05 - (b * 0.30 + b2 * 0.14) * (0.45 + h)) * 3.4, 0.0, 1.0);
	if (fine && d > 0.0) {
		float e = textureLod(cloud_noise, q * 2.9 + vec3(0.0, gfx_time * 0.004, 0.0), max(0.0, log2(size * 185.0) - 1.2)).g;
		d = clamp(d - e * 0.26 * (1.0 - d * 0.7), 0.0, 1.0);
	}
	return d;
}

float hg(float mu, float g) {
	return 0.0796 * (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * mu, 1.5);
}

float dither(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}

// rgb = light added, a = how much of the sky behind is hidden
vec4 clouds(vec3 dir, vec3 cam, float jitter, vec3 haze) {
	if (dir.y < 0.012 || cloud_steps == 0) {
		return vec4(0.0);
	}
	float mu = dot(dir, light_dir);
	float phase = max(hg(mu, 0.72), hg(mu, -0.18) * 1.3) * 5.0 + 0.32;
	if (cloud_steps == 1) {
		float t = 1.5 / dir.y;
		vec3 p = cam + dir * t;
		float c = cover_at(p.xz) * smoothstep(0.25, 0.75, textureLod(noise_tex, (p.xz - cloud_shift) * 0.21, 0.0).r + cell_cover(p.xz) * 0.6);
		float far = exp(-t / 16.0);
		vec3 col = light_col * (0.45 + phase * 0.3) * (1.0 - c * 0.45) + ambient_col * 0.75;
		return vec4(mix(haze, col, far) * c * 0.92, c * 0.92);
	}
	float t = BASE / dir.y;
	float end = min(TOP / dir.y, t + 11.0);
	// long strides through clear air, short ones once inside a cloud
	float stride = (end - t) / float(cloud_steps) * 1.5;
	float ds = stride;
	bool inside = false;
	float first = t;
	t += ds * jitter * 0.8;
	float seen = 1.0;
	vec3 sum = vec3(0.0);
	float where = 0.0;
	float weight = 0.0;
	for (int i = 0; i < cloud_steps * 2; i++) {
		if (t > end) {
			break;
		}
		vec3 p = cam + dir * t;
		bool hit = false;
		float cov = cover_at(p.xz);
		if (cov > 0.02) {
			float d = cloud(p, cov, t < 12.0, ds);
			if (d > 0.01 && !inside) {
				// just crossed the edge: step back and go in slowly
				inside = true;
				t -= ds * 0.75;
				ds = stride * 0.30;
				continue;
			}
			hit = d > 0.004;
			if (d > 0.01) {
				float shade = 0.0;
				float ls = 0.12;
				vec3 q = p;
				for (int k = 0; k < 4; k++) {
					q += light_dir * ls;
					shade += cloud(q, cov, false, max(ls * 0.5, ds)) * ls;
					ls *= 1.7;
				}
				float tau = shade * 7.5;
				float h = (p.y - BASE) / (TOP - BASE);
				float sunlit = exp(-tau) + 0.32 * exp(-tau * 0.28);
				float edge = 1.0 - 0.65 * exp(-d * 5.0);
				vec3 l = light_col * sunlit * phase * edge * 1.15 + ambient_col * mix(0.42, 1.05, h) * mix(1.0, 0.55, cell_cover(p.xz));
				l += vec3(0.75, 0.8, 1.0) * gfx_flash * cell_cover(p.xz) * 3.0;
				float a = 1.0 - exp(-d * ds * 9.0);
				sum += seen * a * l;
				where += seen * a * t;
				weight += seen * a;
				seen *= 1.0 - a;
				if (seen < 0.02) {
					break;
				}
			}
		}
		if (inside && !hit) {
			inside = false;
			ds = stride;
		}
		t += ds;
	}
	float a = 1.0 - seen;
	// far-off clouds fade into the haze
	float dist = weight > 0.0 ? where / weight : first;
	float far = exp(-dist / 13.0) * smoothstep(0.012, 0.05, dir.y);
	return vec4(mix(haze * a, sum, far), a);
}

vec3 rainbow(float deg) {
	float x = (deg - 40.4) / 2.0;
	if (x < 0.0 || x > 1.0) {
		return vec3(0.0);
	}
	vec3 c = clamp(vec3(abs(x * 3.3 - 3.0) * -1.0 + 1.3, 1.2 - abs(x * 3.3 - 1.75), 1.2 - abs(x * 3.3 - 0.75)), 0.0, 1.0);
	return c * smoothstep(0.0, 0.2, x) * smoothstep(1.0, 0.8, x);
}

// Curtains of rain between the clouds and the ground.
vec4 rain_curtains(vec3 dir, vec3 cam) {
	if (!rain_on || dir.y < -0.02) {
		return vec4(0.0);
	}
	float flat_len = max(length(dir.xz), 0.001);
	vec2 f = dir.xz / flat_len;
	float slope = dir.y / flat_len;
	float hidden = 0.0;
	for (int i = 0; i < cell_count; i++) {
		float r = cells[i].z;
		vec2 to = cell_pos(i) - cam.xz;
		float along = max(dot(to, f), 0.0);
		// the wind drags the bottom of the curtain back behind the cloud
		float y = along * slope;
		to -= wind * 26.0 * (1.0 - y / BASE);
		along = dot(to, f);
		if (along < r * 0.6) {
			continue;
		}
		float off = dot(to, vec2(-f.y, f.x));
		float body = exp(-off * off / (r * r) * 1.15);
		float under = smoothstep(BASE * 1.12, BASE * 0.72, y);
		float lean = off / r + y * 0.35;
		float streak = textureLod(noise_tex, vec2(lean * 0.37 + 0.3, gfx_time * 0.010), 0.0).r;
		streak = streak * 0.6 + textureLod(noise_tex, vec2(lean * 0.9, gfx_time * 0.016), 1.0).b * 0.6;
		streak = mix(0.55, streak, smoothstep(BASE * 0.18, BASE * 0.5, y) * 0.8);      // it turns to mist lower down
		float near = smoothstep(r * 0.6, r * 1.6, along);
		float a = body * under * cells[i].w * smoothstep(0.05, 0.95, streak + body * 0.34) * 0.95 * near;
		hidden = 1.0 - (1.0 - hidden) * (1.0 - a * exp(-along / 14.0));
	}
	vec3 col = ambient_col * 0.40 + light_col * 0.04 + vec3(0.6, 0.65, 0.8) * gfx_flash * 0.5;
	float deg = degrees(acos(clamp(-dot(dir, light_dir), -1.0, 1.0)));
	col += rainbow(deg) * light_col * 0.30 * smoothstep(0.0, 0.05, gfx_sun_dir.y);
	return vec4(col * hidden, hidden);
}

vec3 star_dir(vec2 p) {
	vec2 q = p * 2.0 - 1.0;
	vec3 v = vec3(q, 1.0 - abs(q.x) - abs(q.y));
	if (v.z < 0.0) {
		v.xy = (1.0 - abs(v.yx)) * vec2(v.x >= 0.0 ? 1.0 : -1.0, v.y >= 0.0 ? 1.0 : -1.0);
	}
	return normalize(v);
}

vec3 star_light(vec3 dir, float pixel) {
	vec3 e = to_stars * dir;
	vec3 o = e / (abs(e.x) + abs(e.y) + abs(e.z));
	vec2 p = o.xy;
	if (o.z < 0.0) {
		p = (1.0 - abs(o.yx)) * vec2(o.x >= 0.0 ? 1.0 : -1.0, o.y >= 0.0 ? 1.0 : -1.0);
	}
	const float G = 512.0;
	vec2 g = (p * 0.5 + 0.5) * G;
	vec2 corner = floor(g - 0.5);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		vec2 c = clamp(corner + vec2(float(i & 1), float(i >> 1)), vec2(0.0), vec2(G - 1.0));
		vec4 s = texelFetch(stars_tex, ivec2(c), 0);
		if (s.b < 0.01) {
			continue;
		}
		float mag = 6.6 - s.b * 8.2;
		vec3 d = star_dir((c + s.rg) / G);
		float a = length(d - e);
		float size = pixel * (0.75 + 0.5 * smoothstep(3.0, -1.0, mag));
		float power = 0.075 * pow(2.0, (4.6 - mag) * 0.78);
		float k = exp(-a * a / (size * size));
		k += 0.05 * smoothstep(2.0, -1.0, mag) * exp(-a / (size * 2.6));
		// starlight wobbles more near the horizon
		float wob = 1.0 + 0.45 * (1.0 - dir.y) * sin(gfx_time * (3.0 + s.r * 5.0) + s.g * 40.0);
		vec3 tint = mix(vec3(0.62, 0.75, 1.0), vec3(1.0, 0.72, 0.45), smoothstep(0.05, 0.85, s.a));
		tint = mix(vec3(1.0), tint, 0.75);
		sum += tint * power * k * wob;
	}
	// the Milky Way, along the real line of our galaxy
	const vec3 POLE = vec3(-0.8677, -0.1981, 0.4560);
	const vec3 CORE = vec3(-0.0549, -0.8734, -0.4838);
	float lat = asin(clamp(dot(e, POLE), -1.0, 1.0));
	float core = dot(e, CORE) * 0.5 + 0.5;
	float lon = atan(dot(e, cross(POLE, CORE)), dot(e, CORE));
	vec2 uv = vec2(lon * 0.6, lat * 1.4);
	float n = textureLod(noise_tex, uv, 0.0).r;
	float n2 = textureLod(noise_tex, uv * 3.1, 0.0).r;
	float width = mix(0.13, 0.25, pow(core, 4.0));
	float band = exp(-lat * lat / (width * width)) * mix(0.35, 1.0, pow(core, 3.0));
	float dust = smoothstep(0.35, 0.7, n * 0.7 + n2 * 0.4 + exp(-lat * lat * 260.0) * 0.28);
	sum += mix(vec3(0.50, 0.60, 0.85), vec3(0.95, 0.80, 0.62), pow(core, 5.0)) * band * (0.35 + n2) * (1.0 - dust * 0.75) * 0.055;
	return sum;
}

vec3 murk(vec3 c) {
	return mix(c, gloom, gloom_amount);
}

void sky() {
	vec3 dir = EYEDIR;
	vec3 up_dir = normalize(vec3(dir.x, max(dir.y, 0.004), dir.z));
	vec3 cam = vec3(viewer.x, 0.0, viewer.y);
	if (AT_CUBEMAP_PASS) {
		// used for haze and shiny surfaces: no need for cloud detail
		vec3 c = air(up_dir, gfx_sun_dir, 8) + night_air(up_dir.y);
		vec3 grey = ambient_col * 0.7 + light_col * 0.12;
		c = mix(c, grey, clamp(cloud_cover * 0.35 + cell_cover(cam.xz) * 0.5, 0.0, 0.85) * smoothstep(0.0, 0.3, dir.y) * float(cloud_steps > 0));
		// nothing below the horizon should glow: it shows at the edges of reflections
		c *= mix(1.0, 0.30, smoothstep(0.0, -0.04, dir.y));
		COLOR = murk(c);
	} else if (AT_QUARTER_RES_PASS) {
		COLOR = air(up_dir, gfx_sun_dir, 14) + night_air(up_dir.y);
		ALPHA = 1.0;
	} else if (AT_HALF_RES_PASS) {
		vec3 haze = QUARTER_RES_COLOR.rgb;
		vec4 c = clouds(dir, cam, dither(FRAGCOORD.xy), haze);
		vec4 r = rain_curtains(up_dir, cam);
		vec4 o = vec4(r.rgb + c.rgb * (1.0 - r.a), 1.0 - (1.0 - r.a) * (1.0 - c.a));
		COLOR = o.rgb;
		ALPHA = o.a;
	} else {
		vec3 c = QUARTER_RES_COLOR.rgb;
		vec4 o = HALF_RES_COLOR;
		float pixel = length(fwidth(dir)) * 0.62;
		if (dir.y > 0.0) {
			float clear_air = exp(-0.16 / (dir.y + 0.06));
			float dark = smoothstep(0.02, -0.17, gfx_sun_dir.y);
			vec3 behind = vec3(0.0);
			// moon
			float md = length(dir - gfx_moon_dir);
			const float MOON = 0.0155;
			float moon = smoothstep(MOON + pixel, MOON - pixel, md) * step(0.0, gfx_moon_dir.y + 0.02);
			if (stars_on && dark > 0.0) {
				behind += star_light(dir, pixel) * clear_air * dark * (1.0 - moon);
			}
			if (moon > 0.0) {
				vec3 mx = normalize(cross(gfx_moon_dir, vec3(0.0, 1.0, 0.0)));
				vec3 my = cross(mx, gfx_moon_dir);
				vec2 mp = vec2(dot(dir, mx), dot(dir, my)) / MOON;
				float seas = smoothstep(0.42, 0.62, textureLod(noise_tex, mp * 0.17 + 0.37, 0.0).r);
				float craters = textureLod(noise_tex, mp * 0.5 + 0.1, 0.0).g;
				float ball = sqrt(max(0.0, 1.0 - dot(mp, mp) * 0.6));
				behind += vec3(1.0, 0.96, 0.88) * (0.95 - seas * 0.38 + craters * 0.12) * ball * moon * mix(1.0, 1.7, dark) * mix(vec3(1.0, 0.55, 0.3), vec3(1.0), clear_air);
			}
			behind += vec3(0.42, 0.5, 0.65) * exp(-md * 16.0) * 0.10 * dark * smoothstep(-0.02, 0.1, gfx_moon_dir.y);
			// sun
			float sd = length(dir - gfx_sun_dir);
			behind += light_through(0.0, max(gfx_sun_dir.y, 0.0)) * smoothstep(0.0105 + pixel, 0.0085, sd) * 26.0 * smoothstep(-0.02, 0.0, gfx_sun_dir.y);
			c += behind;
		}
		c = c * (1.0 - o.a) + o.rgb;
		COLOR = murk(c);
	}
}
