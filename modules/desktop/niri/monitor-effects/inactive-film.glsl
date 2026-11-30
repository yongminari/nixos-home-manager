// The desktop stays live under this premultiplied, translucent film.
void main() {
    float frame = floor(progress * 12.0);
    vec2 grainCell = floor(gl_FragCoord.xy / 2.0);
    float grain = hash(grainCell + mod(frame, 251.0) * vec2(7.0, 13.0));
    float fade = smoothstep(0.0, 0.3, progress);
    float alpha = (0.105 + 0.045 * (grain - 0.5)) * fade;
    vec3 tint = vec3(0.42, 0.36, 0.29) + 0.30 * (grain - 0.5);

    // A brief exposure dip with a plateau long enough to register at 12 fps.
    float cycle = floor(progress / 3.0);
    float onset = 0.3 + 0.65 * hash(vec2(cycle, 1.0));
    float t = mod(progress, 3.0) - onset;
    float pulse = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.20, 0.38, t));
    float dip = pulse * mix(0.12, 0.16, hash(vec2(cycle, 2.0)));

    // A soft CRT tracking band rolls down the screen. The fine scanlines
    // travel inside it, so text is clear between passes.
    float y = 1.0 - gl_FragCoord.y / resolution.y;
    float center = mix(-0.12, 1.12, t / 1.65);
    float band = 1.0 - smoothstep(0.025, 0.12, abs(y - center));
    float lines = 0.5 + 0.5 * cos(gl_FragCoord.y * 1.5708 - frame * 0.5);
    float shadow = band * (0.10 + 0.12 * lines);
    float dim = (1.0 - (1.0 - dip) * (1.0 - shadow)) * fade;
    fragColor = vec4(tint * alpha * (1.0 - dim), alpha + (1.0 - alpha) * dim);
}
