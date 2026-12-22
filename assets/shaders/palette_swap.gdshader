shader_type canvas_item;
// Troca de paleta do criador de personagem (v6). Usado nas camadas
// plb_base (pele), plb_hair (cabelo), plb_tunic e plb_pants (roupa) pelo
// CharacterVisual; os parâmetros vêm de data/character_options.json via
// LpcAppearance.palette_material().
//
// Como funciona: o pixel só é recolorido se cair na FAIXA HSV da sheet
// (matiz perto de hue_center, saturação e brilho dentro dos intervalos) —
// assim contorno escuro, roupa de baixo, cinto etc. ficam como estão. O
// pixel escolhido é trocado pela rampa de destino de acordo com a
// LUMINÂNCIA: src_lum[i] = luminância da i-ésima cor-chave da arte original
// (escuro -> claro) e dst[i] = cor nova que ocupa esse papel. Entre duas
// chaves, mistura linear; abaixo da primeira/acima da última, usa a ponta.
// A sombra continua sombra e o brilho continua brilho.
//
// A mesma conta é emulada na CPU em tools/check_appearance_v6.gd (confere
// que contorno, roupa de baixo e cinto não mudam de cor). Mudou a conta
// aqui? Mude lá também.

const int MAX_STOPS = 8;

uniform float hue_center = 0.0;   // 0..1 (0 = vermelho)
uniform float hue_width = 0.5;    // metade da faixa; >= 0.5 ignora o matiz
uniform vec2 sat_range = vec2(0.0, 1.0);
uniform vec2 val_range = vec2(0.0, 1.0);
uniform int stop_count = 0;       // < 2 = desligado (cor original)
uniform float src_lum[MAX_STOPS];
uniform vec3 dst[MAX_STOPS];

varying vec4 v_modulate;

void vertex() {
	// COLOR no vertex() já traz modulate/self_modulate (flash de dano etc.).
	v_modulate = COLOR;
}

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 rgb = tex.rgb;
	if (stop_count >= 2 && tex.a > 0.0) {
		vec3 hsv = rgb2hsv(rgb);
		float dh = abs(hsv.x - hue_center);
		dh = min(dh, 1.0 - dh);
		bool in_hue = hue_width >= 0.5 || dh <= hue_width;
		if (in_hue && hsv.y >= sat_range.x && hsv.y <= sat_range.y
				&& hsv.z >= val_range.x && hsv.z <= val_range.y) {
			float lum = dot(rgb, vec3(0.299, 0.587, 0.114));
			vec3 o = dst[0];
			for (int i = 0; i < MAX_STOPS - 1; i++) {
				if (i + 1 >= stop_count) {
					break;
				}
				if (lum >= src_lum[i]) {
					float span = max(src_lum[i + 1] - src_lum[i], 1.0e-5);
					o = mix(dst[i], dst[i + 1], clamp((lum - src_lum[i]) / span, 0.0, 1.0));
				}
			}
			rgb = o;
		}
	}
	COLOR = vec4(rgb, tex.a) * v_modulate;
}
