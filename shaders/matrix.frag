#version 440

// Matrix Screens renderer: the Windows and macOS screen savers' rain
// (Rain.hlsl, RainRenderer.cs), worked out per pixel. Each pixel finds its
// cell, then walks the streams of its column (and, for the head glow, the
// neighbouring columns) to find what lights it: halos first, then glyphs
// over them, blended in the same order the other versions draw their
// instances. Stream heads move here (position at the base time plus
// velocity x time), and a lit cell's glyph is hashed from the cell, the
// stream lighting it and the glyph-change clock, so the CPU only sends a
// column when a stream starts or ends. See MatrixScreen.qml for the
// textures.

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
    float time;           // simulation seconds, wrapped hourly (rainbow drift, glyph changes)
    float streamTime;     // seconds since the stream texture's base time
    float glyphCount;     // glyphs in the atlas
    float glyphChanges;   // glyph changes per cell per second
    vec4 flags;           // gliding, bright heads, fade trails, glow
};

layout(binding = 1) uniform sampler2D streamTex;
layout(binding = 2) uniform sampler2D paletteTex;
layout(binding = 3) uniform sampler2D atlasTex;

const int LEVELS = 10;
const int MAX_SLOTS = 32;
const float COVERAGE_GAMMA = 0.75;

// Texels per state square (the canvases are scaled by the device ratio).
float streamScale;
float paletteScale;

float byteOf(float v) { return floor(v * 255.0 + 0.5); }

vec4 streamSquare(int x, int y) {
    return texelFetch(streamTex, ivec2(floor((vec2(x, y) + 0.5) * streamScale)), 0);
}

vec3 paletteColor(int bin, int level) {
    return texelFetch(paletteTex, ivec2(floor((vec2(level, bin) + 0.5) * paletteScale)), 0).rgb;
}

// Slot k of a column: false past the column's last stream. Reads the two
// squares every pixel needs; the variant is read only for lit cells.
bool streamAt(int column, int k, out float head, out float len) {
    vec4 b = streamSquare(column, 3 * k + 1);
    float flagsByte = byteOf(b.b);
    if (flagsByte < 128.0) return false;
    vec4 a = streamSquare(column, 3 * k);
    float velocity = (byteOf(b.r) * 256.0 + byteOf(b.g)) / 256.0;
    head = (byteOf(a.r) * 256.0 + byteOf(a.g)) / 32.0 - 1024.0 + velocity * streamTime;
    len = byteOf(a.b) + (flagsByte - 128.0) * 256.0;
    return true;
}

int variantAt(int column, int k) {
    vec4 c = streamSquare(column, 3 * k + 2);
    return int(byteOf(c.r) * 256.0 + byteOf(c.g));
}

uint hash(uint x) {
    x ^= x >> 16;
    x *= 0x7feb352du;
    x ^= x >> 15;
    x *= 0x846ca68bu;
    x ^= x >> 16;
    return x;
}

// A new glyph each time a stream's head reaches the cell (a new variant),
// then a new one every 1 / glyphChanges seconds, each cell on its own
// phase so the changes are spread out.
float glyphAt(int column, int row, int variant) {
    uint cell = hash(uint(column) * 0x9e3779b1u + uint(row));
    uint h = hash(cell ^ (uint(variant) * 0x85ebca77u));
    if (glyphChanges > 0.0) {
        float phase = float(cell & 0xffffu) / 65536.0;
        h = hash(h + uint(floor(time * glyphChanges + phase)) * 0xc2b2ae3du);
    }
    return float(h % uint(max(glyphCount, 1.0)));
}

int colorBin(int column, int variant, float len, float distance) {
    int n = int(bins);
    if (coloring < 0.5) return 0;
    if (coloring < 1.5) {
        float h = float(column) / gridSize.x + time * 0.04;
        return int((h - floor(h)) * float(n)) % n;
    }
    if (coloring < 2.5) return variant % n;
    // Each stream sweeps the whole spectrum head → tail, from a random point
    // and direction, bouncing off the ends.
    float start = float(variant % 256) / 255.0;
    float direction = (variant / 256) % 2 == 0 ? 1.0 : -1.0;
    float t = start + direction * distance / max(len - 1.0, 1.0);
    float wrapped = t - 2.0 * floor(t / 2.0);
    float position = wrapped <= 1.0 ? wrapped : 2.0 - wrapped;
    return int(floor(position * float(n - 1) + 0.5));
}

int trailLevel(float distance, float len) {
    if (flags.z < 0.5) return LEVELS - 1;
    float brightness = 1.0 - distance / len;
    return clamp(int(ceil(brightness * float(LEVELS))) - 1, 0, LEVELS - 1);
}

// Premultiplied `src` over `dst`.
vec4 over(vec4 src, vec4 dst) { return src + dst * (1.0 - src.a); }

void main() {
    streamScale = float(textureSize(streamTex, 0).x) / gridSize.x;
    paletteScale = float(textureSize(paletteTex, 0).x) / float(LEVELS + 2);

    vec2 g = qt_TexCoord0 * itemSize - gridOrigin;
    vec2 cellF = floor(g / cellSize);
    int c = int(cellF.x);
    int r = int(cellF.y);
    int columns = int(gridSize.x);
    int rows = int(gridSize.y);
    int slots = min(int(streamSlots), MAX_SLOTS);
    bool gliding = flags.x > 0.5;
    bool brightHeads = flags.y > 0.5;
    bool perStream = coloring > 1.5;
    vec4 acc = vec4(0.0);
    float head;
    float len;

    // Glow: a soft radial halo 1.6 cells across around every head, 55% at the
    // center, 18% at 45% of the radius, nothing at the edge.
    if (flags.w > 0.5) {
        vec2 halfGlow = cellSize * 0.8;
        for (int dc = -1; dc <= 1; dc++) {
            int cc = c + dc;
            if (cc < 0 || cc >= columns) continue;
            float dx = (g.x - (float(cc) + 0.5) * cellSize.x) / halfGlow.x;
            if (abs(dx) >= 1.0) continue;
            for (int k = 0; k < slots; k++) {
                if (!streamAt(cc, k, head, len)) break;
                float shown = gliding ? head : floor(head);
                if (gliding ? (shown <= -1.0 || shown >= float(rows)) : (shown < 0.0 || shown >= float(rows))) continue;
                float dy = (g.y - (shown + 0.5) * cellSize.y) / halfGlow.y;
                float rr = length(vec2(dx, dy));
                if (rr >= 1.0) continue;
                float alpha = rr < 0.45 ? mix(0.55, 0.18, rr / 0.45) : mix(0.18, 0.0, clamp((rr - 0.45) / 0.55, 0.0, 1.0));
                int variant = perStream ? variantAt(cc, k) : 0;
                vec3 color = paletteColor(colorBin(cc, variant, len, 0.0), LEVELS + 1);
                acc = over(vec4(color * alpha, alpha), acc);
            }
        }
    }

    if (c >= 0 && r >= 0 && c < columns && r < rows) {
        vec2 local = g - cellF * cellSize;
        for (int k = 0; k < slots; k++) {
            if (!streamAt(c, k, head, len)) break;
            int n = int(len);
            int headRow = int(floor(head));
            // What this stream does to the cell: its trail (with a distance
            // from the head) and/or its head (with an opacity).
            bool trail = headRow >= 0 && r <= headRow && r >= headRow - n + 1;
            float distance = gliding ? head - float(r) : float(headRow - r);
            float headAlpha = 0.0;
            if (gliding) {
                // Characters stay in their cells; only the light moves.
                // Trail brightness follows the fractional head, and the head
                // crossfades from the cell it's leaving into the next.
                float progress = head - float(headRow);
                if (brightHeads && r == headRow) headAlpha = 1.0 - progress;
                if (r == headRow + 1) headAlpha = progress;
                if (headAlpha <= 0.01) headAlpha = 0.0;
            }
            if (!trail && headAlpha == 0.0) continue;

            int variant = variantAt(c, k);
            float glyph = glyphAt(c, r, variant);
            float atlasRow = floor(glyph / atlasColumns);
            vec2 tile = vec2(glyph - atlasRow * atlasColumns, atlasRow);
            float coverage = texture(atlasTex, (tile * cellSize + local) / atlasSize).a;
            if (coverage <= 0.0) continue;
            coverage = pow(coverage, COVERAGE_GAMMA);

            if (gliding) {
                if (trail) {
                    vec3 color = paletteColor(colorBin(c, variant, len, floor(distance)), trailLevel(distance, len));
                    acc = over(vec4(color, 1.0) * coverage, acc);
                }
                if (headAlpha > 0.0) {
                    vec3 color = paletteColor(colorBin(c, variant, len, 0.0), brightHeads ? LEVELS : LEVELS - 1);
                    acc = over(vec4(color, 1.0) * headAlpha * coverage, acc);
                }
            } else {
                int level = distance == 0.0 && brightHeads ? LEVELS : trailLevel(distance, len);
                vec3 color = paletteColor(colorBin(c, variant, len, distance), level);
                acc = over(vec4(color, 1.0) * coverage, acc);
            }
        }
    }

    fragColor = acc * qt_Opacity;
}
