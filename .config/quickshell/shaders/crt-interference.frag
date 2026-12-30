#version 440
// Analog TV interference for DesktopNsqkWidget. Rebuild the .qsb after editing:
//   /usr/lib/qt6/bin/qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o crt-interference.frag.qsb crt-interference.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;    // seconds
    float burst;   // 0..1, short signal hits
    float roll;    // 0..1, vertical hold slip
    float snow;    // base static level
    float gain;    // 0..1, how far the lines and the chroma move
    vec2 res;      // logical pixels
};
layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise(float x, float seed) {
    float i = floor(x);
    float f = fract(x);
    return mix(hash(vec2(i, seed)), hash(vec2(i + 1.0, seed)), f * f * (3.0 - 2.0 * f));
}

void main() {
    vec2 size = max(res, vec2(1.0));
    vec2 uv = qt_TexCoord0;
    float frame = mod(floor(time * 24.0), 997.0);
    float line = floor(uv.y * size.y);
    float px = 1.0 / size.x;

    // Tracking band drifting down the tube, ragged at its edges
    float bandY = fract(time / 6.5) * 1.4 - 0.2;
    float band = 1.0 - smoothstep(0.0, 0.085, abs(uv.y - bandY + (noise(line * 0.35, frame) - 0.5) * 0.03));

    // Head-switching noise along the bottom lines
    float head = smoothstep(size.y - 9.0, size.y - 1.0, line);

    // Blocks of lines torn sideways during a burst
    float block = floor(uv.y * 11.0 + noise(frame, 3.0) * 4.0);
    float torn = step(0.62, hash(vec2(block, frame))) * burst;

    float shift = (noise(line * 0.18 + time * 5.0, 7.0) - 0.5) * 1.6;
    shift += (hash(vec2(line, frame)) - 0.5) * (0.7 + band * 13.0 + burst * 5.0);
    shift += band * 7.0 * sin(time * 3.0);
    shift += torn * (hash(vec2(block, frame + 11.0)) - 0.5) * 46.0;
    shift += head * head * (16.0 + 14.0 * noise(time * 7.0, 5.0));

    shift *= gain;

    vec2 p = vec2(uv.x + shift * px, fract(uv.y + roll));

    // Chroma arrives late and early around the luma
    float split = (1.5 + band * 3.5 + burst * 3.6) * px * gain;
    vec3 col = vec3(texture(source, p + vec2(split, 0.0)).r,
                    texture(source, p).g,
                    texture(source, p - vec2(split, 0.0)).b);

    // Multipath ghost, a dim copy to the right
    col += texture(source, p - vec2(13.0 * px, 0.0)).rgb * (0.10 + burst * 0.10);

    // Vertical hold bar while the picture rolls
    float seam = min(p.y, 1.0 - p.y) * size.y;
    col *= mix(1.0, smoothstep(2.0, 9.0, seam), step(0.001, roll));

    // Mains hum: a slow dark bar and a little flicker
    col *= 0.93 + 0.10 * sin((uv.y * 1.3 - time * 0.22) * 6.2832) + 0.03 * (hash(vec2(frame, 1.0)) - 0.5);

    // Snow in short horizontal dashes, denser in the band, the bottom and the bursts
    vec2 cell = vec2(floor(uv.x * size.x / 2.0 + hash(vec2(line, frame)) * 7.0), line);
    float grain = hash(cell + frame * vec2(1.7, 3.1));
    float density = snow + band * 0.30 + head * 0.34 + burst * 0.09;
    float speck = step(1.0 - density, grain);
    col = mix(col, vec3(0.80, 0.86, 0.95) * (0.45 + 0.55 * hash(cell.yx + frame)), speck * 0.62);
    col += (hash(uv * size * 1.7 + frame) - 0.5) * 0.085;

    // Dropouts: a few lines lose their signal for one frame
    float dropLine = step(0.9965 - burst * 0.02, hash(vec2(line, frame + 29.0)));
    float dropX = hash(vec2(line, frame + 31.0));
    float drop = dropLine * step(dropX * 0.7, uv.x) * step(uv.x, dropX * 0.7 + 0.35);
    col = mix(col, vec3(0.86, 0.91, 1.0), drop * 0.55);

    fragColor = vec4(clamp(col, 0.0, 1.0), 1.0) * qt_Opacity;
}
