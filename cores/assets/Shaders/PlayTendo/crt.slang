#version 450
// PlayTendo — CRT : lignes de balayage plus larges sur les couleurs vives, grille de luminophores, légère courbure et
// vignette. Une passe, à la taille de l'écran. Licence GPL-3.0, comme PlayTendo.
layout(push_constant) uniform Push {
    vec4 SourceSize;
    vec4 OutputSize;
    uint FrameCount;
} params;
layout(std140, set = 0, binding = 0) uniform UBO { mat4 MVP; } global;

#include "common-vertex.inc"

#pragma stage fragment
layout(location = 0) in vec2 vTexCoord;
layout(location = 0) out vec4 FragColor;
layout(set = 0, binding = 2) uniform sampler2D Source;

vec2 curve(vec2 uv) {
    uv = uv * 2.0 - 1.0;
    vec2 offset = abs(uv.yx) / vec2(6.0, 4.5);
    uv = uv + uv * offset * offset;
    return uv * 0.5 + 0.5;
}

void main() {
    vec2 uv = curve(vTexCoord);
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        FragColor = vec4(0.0, 0.0, 0.0, 1.0);
        return;
    }
    // Nette en largeur (pixels de la console), douce en hauteur.
    vec2 texel = uv * params.SourceSize.xy;
    float centerX = floor(texel.x) + 0.5;
    float x = centerX + clamp((texel.x - centerX) * 2.0, -0.5, 0.5);
    vec3 color = pow(texture(Source, vec2(x, texel.y) * params.SourceSize.zw).rgb, vec3(2.2));
    // Ligne de balayage : un trait de lumière par ligne de la console.
    float dy = fract(texel.y) - 0.5;
    float luma = dot(color, vec3(0.3, 0.6, 0.1));
    float beam = exp(-dy * dy * 12.0 / mix(1.0, 0.55, luma));
    color *= mix(0.3, 1.0, beam);
    // Grille de luminophores rouge, vert, bleu (pixels de l'écran).
    float m = mod(floor(gl_FragCoord.x), 3.0);
    color *= vec3(m == 0.0 ? 1.0 : 0.75, m == 1.0 ? 1.0 : 0.75, m == 2.0 ? 1.0 : 0.75);
    color *= 1.55;
    vec2 v = uv * (1.0 - uv.yx);
    color *= pow(clamp(v.x * v.y * 15.0, 0.0, 1.0), 0.2);
    FragColor = vec4(pow(clamp(color, 0.0, 1.0), vec3(1.0 / 2.2)), 1.0);
}
