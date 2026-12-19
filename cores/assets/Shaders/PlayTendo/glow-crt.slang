#version 450
// PlayTendo — CRT Glow, passe 2 : le CRT de PlayTendo sur l'image d'origine, avec le halo de la passe 1 autour des
// couleurs vives. Licence GPL-3.0.
layout(push_constant) uniform Push {
    vec4 SourceSize;
    vec4 OriginalSize;
    vec4 OutputSize;
    uint FrameCount;
} params;
layout(std140, set = 0, binding = 0) uniform UBO { mat4 MVP; } global;

#include "common-vertex.inc"

#pragma stage fragment
layout(location = 0) in vec2 vTexCoord;
layout(location = 0) out vec4 FragColor;
layout(set = 0, binding = 2) uniform sampler2D Source;
layout(set = 0, binding = 3) uniform sampler2D Original;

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
    vec2 texel = uv * params.OriginalSize.xy;
    float centerX = floor(texel.x) + 0.5;
    float x = centerX + clamp((texel.x - centerX) * 2.0, -0.5, 0.5);
    vec3 color = pow(texture(Original, vec2(x, texel.y) * params.OriginalSize.zw).rgb, vec3(2.2));
    float dy = fract(texel.y) - 0.5;
    float luma = dot(color, vec3(0.3, 0.6, 0.1));
    color *= mix(0.3, 1.0, exp(-dy * dy * 12.0 / mix(1.0, 0.55, luma)));
    float m = mod(floor(gl_FragCoord.x), 3.0);
    color *= vec3(m == 0.0 ? 1.0 : 0.75, m == 1.0 ? 1.0 : 0.75, m == 2.0 ? 1.0 : 0.75);
    color *= 1.45;
    // Halo : la version floutée, ajoutée par-dessus.
    color += pow(texture(Source, uv).rgb, vec3(2.2)) * 0.35;
    vec2 v = uv * (1.0 - uv.yx);
    color *= pow(clamp(v.x * v.y * 15.0, 0.0, 1.0), 0.2);
    FragColor = vec4(pow(clamp(color, 0.0, 1.0), vec3(1.0 / 2.2)), 1.0);
}
