#version 300 es
precision highp float;
uniform sampler2D wallpaper;
uniform vec2 resolution;
uniform vec2 image_size;
uniform float progress;
uniform vec2 direction;
out vec4 frag_color;

// Scatter small white bubbles in the sheet of spray ahead of the breaking crest.
float bubbles(vec2 point) {
    vec2 cell = floor(point);
    vec3 hash = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
    hash += dot(hash, hash.yzx + 33.33);
    vec3 seed = fract((hash.xxy + hash.yzz) * hash.zyx);
    vec2 center = mix(vec2(0.25), vec2(0.75), seed.xy);
    float d = length(fract(point) - center);
    float radius = mix(0.08, 0.24, seed.z);
    return 1.0 - smoothstep(radius - 0.045, radius + 0.045, d);
}

// A broad leading swell and a smaller wake travel away from the output edge.
vec4 pool_wave(vec2 uv) {
    float inward = -direction.x;
    float x = inward > 0.0 ? uv.x : 1.0 - uv.x;
    if (x >= 0.47) return vec4(0.0);
    float phase = 6.2831853 * uv.y - 2.0 * progress;
    float bend = 0.012 * sin(phase) + 0.0065 * sin(1.8 * phase + 0.7);
    float front = mix(-0.10, 0.34, 1.0 - pow(1.0 - progress, 1.8)) + bend;
    float lead = (x - front) / 0.105;
    float wake = (x - front + 0.18) / 0.075;
    float crest = exp(-lead * lead);
    float trailing = 0.42 * exp(-wake * wake);
    float fade = 1.0 - 0.42 * x;
    float mask = min(1.0, crest + trailing) * fade
               * smoothstep(0.0, 0.055, progress)
               * (1.0 - smoothstep(0.92, 1.0, progress));
    float reach = 1.0 - smoothstep(0.425, 0.47, x);
    mask *= reach;
    float burst = smoothstep(0.60, 0.98, progress);
    float sprayWidth = mix(0.012, 0.095, burst);
    float ahead = x - front;
    float spray = smoothstep(-0.028, -0.008, ahead)
                * (1.0 - smoothstep(0.0, sprayWidth, ahead));
    float foam = 0.0;
    if (spray > 0.0 && progress > 0.60) {
        vec2 point = vec2((x - 0.10 * burst) * resolution.x / resolution.y, uv.y);
        float drops = bubbles(point * 86.0) + 0.55 * bubbles(point * 143.0 + 7.3);
        foam = min(1.0, drops) * spray * reach * smoothstep(0.60, 0.75, progress)
             * (1.0 - smoothstep(0.83, 1.0, progress));
    }
    if (max(mask, foam) < 0.002) return vec4(0.0);

    // Opposite slopes push the sampled image together and then apart.
    float slope = 2.0 * (lead * crest + wake * trailing);
    float aspect = resolution.x / resolution.y;
    float tilt = -6.2831853 * aspect
               * (0.012 * cos(phase) + 0.0117 * cos(1.8 * phase + 0.7));
    vec2 normal = normalize(vec2(inward, tilt));
    vec2 offset = normal * min(resolution.x, resolution.y) / resolution;
    vec3 color = texture(wallpaper, uv - offset * 0.027 * slope * fade).rgb;
    color *= 1.0 - 0.12 * max(-slope, 0.0);
    color = mix(color, vec3(0.75, 0.87, 0.9), 0.14 * max(slope, 0.0));
    return mix(vec4(color * mask, mask), vec4(0.96, 0.98, 1.0, 1.0), foam);
}

void main() {
    // PIL image rows run top to bottom; preserve the existing centered crop.
    vec2 uv = vec2(gl_FragCoord.x / resolution.x, 1.0 - gl_FragCoord.y / resolution.y);
    vec2 scale = resolution / min(resolution.x, resolution.y);
    if (direction.x != 0.0) {
        frag_color = pool_wave(uv);
        return;
    }
    vec2 p = (uv - 0.5) * scale;
    float radius = length(p);
    vec2 radial = p / max(radius, 0.0001);

    // One expanding annulus, with a fixed thickness of 20% of the short side.
    // Move only the wave front: never zoom the image or pull it from the center.
    float half_width = 0.10;
    float reach = length(scale * 0.5);
    float front = (reach + half_width) * progress;
    float distance = (radius - front) / half_width;
    float band = 1.0 - smoothstep(0.55, 1.0, abs(distance));
    float envelope = smoothstep(0.0, 0.035, progress)
                   * (1.0 - smoothstep(0.96, 1.0, progress));
    float center = smoothstep(0.0, 0.025, radius);
    float edge = smoothstep(0.0, 0.025, uv.x) * smoothstep(0.0, 0.025, 1.0 - uv.x)
               * smoothstep(0.0, 0.025, uv.y) * smoothstep(0.0, 0.025, 1.0 - uv.y);
    float mask = band * envelope * center * edge;
    if (mask <= 0.0) {
        frag_color = vec4(0.0);
        return;
    }

    // Local refraction across the ring's cross-section, not radial image scaling.
    float wave = sin(distance * 3.14159265);
    vec2 displacement = radial / scale * 0.012 * wave * mask;
    float screen_aspect = resolution.x / resolution.y;
    float image_aspect = image_size.x / image_size.y;
    vec2 crop = vec2(min(1.0, screen_aspect / image_aspect),
                     min(1.0, image_aspect / screen_aspect));
    vec3 color = texture(wallpaper, (uv - displacement - 0.5) * crop + 0.5).rgb;
    frag_color = vec4(color * mask, mask);
}
