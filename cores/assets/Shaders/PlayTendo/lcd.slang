#version 450
// PlayTendo — LCD : grille fine entre les pixels et couleurs un peu adoucies, comme l'écran d'une console portable.
// Une passe, à la taille de l'écran. Licence GPL-3.0, comme PlayTendo.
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

void main() {
    vec2 texel = vTexCoord * params.SourceSize.xy;
    vec3 color = texture(Source, (floor(texel) + 0.5) * params.SourceSize.zw).rgb;
    // Taille d'un pixel de la console en pixels de l'écran, puis distance au bord du pixel.
    vec2 scale = params.OutputSize.xy * params.SourceSize.zw;
    vec2 cell = fract(texel);
    vec2 edge = min(cell, 1.0 - cell) * scale;
    float grid = smoothstep(0.0, 1.2, min(edge.x, edge.y));
    color = mix(color, vec3(dot(color, vec3(0.299, 0.587, 0.114))), 0.1);
    color *= mix(0.6, 1.0, grid) * 1.06;
    FragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
