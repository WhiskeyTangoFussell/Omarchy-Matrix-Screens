#version 440

// Matrix Screens renderer: the Windows and macOS screen savers' rain
// (Rain.hlsl, RainRenderer.cs), worked out per pixel. Each pixel finds its
// cell, reads the cell's glyph, then walks the streams of its column (and,
// for the head glow, the neighbouring columns) to find what lights it:
// halos first, then glyphs over them, blended in the same order the other
// versions draw their instances. See MatrixScreen.qml for the textures.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;        // quad size in item pixels
    vec2 gridOrigin;      // top-left of cell (0, 0)
    vec2 cellSize;        // cell size, also the atlas tile size
    vec2 gridSize;        // columns, rows
    vec2 atlasSize;       // atlas canvas size in item pixels
    float atlasColumns;   // tiles per atlas row
    float streamSlots;    // streams per column in streamTex
    float bins;           // color bins in paletteTex
    float coloring;       // 0 single, 1 rainbow, 2 per stream, 3 spectrum
    float time;           // simulation seconds (rainbow drift)
    vec4 flags;           // gliding, bright heads, fade trails, glow
};

layout(binding = 1) uniform sampler2D cellTex;
layout(binding = 2) uniform sampler2D streamTex;
layout(binding = 3) uniform sampler2D paletteTex;
layout(binding = 4) uniform sampler2D atlasTex;

const int LEVELS = 10;
const int MAX_SLOTS = 32;
const float COVERAGE_GAMMA = 0.75;

// The center texel of square (x, y) of a canvas that is `squares` wide.
vec4 square(sampler2D tex, float squaresWide, int x, int y) {
    float texelsPerSquare = float(textureSize(tex, 0).x) / squaresWide;
    return texelFetch(tex, ivec2(floor((vec2(x, y) + 0.5) * texelsPerSquare)), 0);
}

float byteOf(float v) { return floor(v * 255.0 + 0.5); }

struct Stream { bool valid; float head; float len; int variant; };

Stream streamAt(int column, int k) {
    vec4 a = square(streamTex, gridSize.x, column, 2 * k);
    vec4 b = square(streamTex, gridSize.x, column, 2 * k + 1);
    float flagsByte = byteOf(b.b);
    Stream s;
    s.valid = flagsByte >= 2.0;
    s.head = (byteOf(a.r) * 256.0 + byteOf(a.g)) / 64.0 - 2.0;
    s.len = byteOf(a.b) + byteOf(b.r) * 256.0;
    s.variant = int(byteOf(b.g) + mod(flagsByte, 2.0) * 256.0);
    return s;
}

int colorBin(int column, Stream s, float distance) {
    int n = int(bins);
    if (coloring < 0.5) return 0;
    if (coloring < 1.5) {
        float h = float(column) / gridSize.x + time * 0.04;
        return int((h - floor(h)) * float(n)) % n;
    }
    if (coloring < 2.5) return s.variant % n;
    // Each stream sweeps the whole spectrum head → tail, from a random point
    // and direction, bouncing off the ends.
    float start = float(s.variant % 256) / 255.0;
    float direction = (s.variant / 256) % 2 == 0 ? 1.0 : -1.0;
    float t = start + direction * distance / max(s.len - 1.0, 1.0);
    float wrapped = t - 2.0 * floor(t / 2.0);
    float position = wrapped <= 1.0 ? wrapped : 2.0 - wrapped;
    return int(floor(position * float(n - 1) + 0.5));
}

int trailLevel(float distance, float len) {
    if (flags.z < 0.5) return LEVELS - 1;
    float brightness = 1.0 - distance / len;
    return clamp(int(ceil(brightness * float(LEVELS))) - 1, 0, LEVELS - 1);
}

vec3 paletteColor(int bin, int level) {
    return square(paletteTex, float(LEVELS + 2), level, bin).rgb;
}

// Premultiplied `src` over `dst`.
vec4 over(vec4 src, vec4 dst) { return src + dst * (1.0 - src.a); }

void main() {
    vec2 g = qt_TexCoord0 * itemSize - gridOrigin;
    vec2 cellF = floor(g / cellSize);
    int c = int(cellF.x);
    int r = int(cellF.y);
    int columns = int(gridSize.x);
    int rows = int(gridSize.y);
    int slots = int(streamSlots);
    bool gliding = flags.x > 0.5;
    bool brightHeads = flags.y > 0.5;
    vec4 acc = vec4(0.0);

    // Glow: a soft radial halo 1.6 cells across around every head, 55% at the
    // center, 18% at 45% of the radius, nothing at the edge.
    if (flags.w > 0.5) {
        vec2 halfGlow = cellSize * 0.8;
        for (int dc = -1; dc <= 1; dc++) {
            int cc = c + dc;
            if (cc < 0 || cc >= columns) continue;
            float dx = (g.x - (float(cc) + 0.5) * cellSize.x) / halfGlow.x;
            if (abs(dx) >= 1.0) continue;
            for (int k = 0; k < MAX_SLOTS; k++) {
                if (k >= slots) break;
                Stream s = streamAt(cc, k);
                if (!s.valid) break;
                if (gliding ? (s.head <= -1.0 || s.head >= float(rows)) : (s.head < 0.0 || s.head >= float(rows))) continue;
                float dy = (g.y - (s.head + 0.5) * cellSize.y) / halfGlow.y;
                float rr = length(vec2(dx, dy));
                if (rr >= 1.0) continue;
                float alpha = rr < 0.45 ? mix(0.55, 0.18, rr / 0.45) : mix(0.18, 0.0, clamp((rr - 0.45) / 0.55, 0.0, 1.0));
                vec3 color = square(paletteTex, float(LEVELS + 2), LEVELS + 1, colorBin(cc, s, 0.0)).rgb;
                acc = over(vec4(color * alpha, alpha), acc);
            }
        }
    }

    if (c >= 0 && r >= 0 && c < columns && r < rows) {
        vec4 cell = square(cellTex, gridSize.x, c, r);
        float glyph = byteOf(cell.r) + byteOf(cell.g) * 256.0;
        float atlasRow = floor(glyph / atlasColumns);
        vec2 tile = vec2(glyph - atlasRow * atlasColumns, atlasRow);
        vec2 local = g - cellF * cellSize;
        float coverage = pow(texture(atlasTex, (tile * cellSize + local) / atlasSize).a, COVERAGE_GAMMA);

        if (coverage > 0.0) {
            for (int k = 0; k < MAX_SLOTS; k++) {
                if (k >= slots) break;
                Stream s = streamAt(c, k);
                if (!s.valid) break;
                int len = int(s.len);
                if (gliding) {
                    // Characters stay in their cells; only the light moves.
                    // Trail brightness follows the fractional head, and the
                    // head crossfades from the cell it's leaving into the next.
                    int headRow = int(floor(s.head));
                    float progress = s.head - float(headRow);
                    if (headRow >= 0 && r <= headRow && r >= headRow - len + 1) {
                        float distance = s.head - float(r);
                        vec3 color = paletteColor(colorBin(c, s, floor(distance)), trailLevel(distance, s.len));
                        acc = over(vec4(color, 1.0) * coverage, acc);
                    }
                    int headLevel = brightHeads ? LEVELS : LEVELS - 1;
                    float alpha = 0.0;
                    if (brightHeads && r == headRow) alpha = 1.0 - progress;
                    if (r == headRow + 1) alpha = progress;
                    if (alpha > 0.01) {
                        vec3 color = paletteColor(colorBin(c, s, 0.0), headLevel);
                        acc = over(vec4(color, 1.0) * alpha * coverage, acc);
                    }
                } else {
                    int head = int(s.head + 0.5);
                    if (head < 0 || r > head || r < head - len + 1) continue;
                    int distance = head - r;
                    int level = distance == 0 && brightHeads ? LEVELS : trailLevel(float(distance), s.len);
                    vec3 color = paletteColor(colorBin(c, s, float(distance)), level);
                    acc = over(vec4(color, 1.0) * coverage, acc);
                }
            }
        }
    }

    fragColor = acc * qt_Opacity;
}
