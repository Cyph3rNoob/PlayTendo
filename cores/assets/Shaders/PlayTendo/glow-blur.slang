#version 450
// PlayTendo — CRT Glow, passe 1 : image du jeu floutée (halo), à sa taille d'origine. Licence GPL-3.0.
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
    vec2 px = params.SourceSize.zw;
    vec3 sum = vec3(0.0);
    float total = 0.0;
    for (int y = -2; y <= 2; y++) {
        for (int x = -2; x <= 2; x++) {
            float w = exp(-float(x * x + y * y) / 4.0);
            sum += pow(texture(Source, vTexCoord + vec2(x, y) * px * 1.5).rgb, vec3(2.2)) * w;
            total += w;
        }
    }
    FragColor = vec4(pow(sum / total, vec3(1.0 / 2.2)), 1.0);
}
