// The pixel build's mask (PixelReveal.qml), drawn per pixel on the GPU: the content shows through a
// grid of squares that grow in one after another, spreading diagonally down and out from a column on
// the top edge. One square per `tile` (any size: no item per square, so tiny squares cost nothing).
// Build after editing: /usr/lib/qt6/bin/qsb --qt6 -o pixelmask.frag.qsb pixelmask.frag
#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 area;          // the item's size
    float tile;         // one square's size, in the same units
    float progress;     // 0 nothing, 1 fully built
    float originCol;    // the column the build starts from
    float span;         // the furthest square's step
    float soft;         // how many steps each square takes to grow in
};
layout(binding = 1) uniform sampler2D source;

void main() {
    vec2 p = qt_TexCoord0 * area;
    vec2 cell = floor(p / tile);
    float step = abs(cell.x - originCol) + cell.y;
    // 0 -> 1 as the build front passes this square
    float t = clamp((progress * (span + soft) - step) / soft, 0.0, 1.0);
    // a square grows from 35% of the tile to just over all of it, so built squares close every gap
    float half_w = tile * (0.35 + 0.67 * t) * 0.5;
    vec2 d = abs(p - (cell + 0.5) * tile);
    float inside = (t > 0.02 && max(d.x, d.y) <= half_w) ? 1.0 : 0.0;
    fragColor = texture(source, qt_TexCoord0) * inside * qt_Opacity;
}
