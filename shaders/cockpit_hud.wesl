// Vane: Voidbreaker Alpha — Cockpit HUD Reticle & Shield Impact Flash Shader (WESL).

struct CockpitHudUniforms {
    prograde_uv: vec2<f32>,
    shield_flash: f32,
    fa_enabled: f32,
    accent_color: vec4<f32>,
};

@group(0) @binding(0)
var<uniform> u_hud: CockpitHudUniforms;

@fragment
fn fs_main(@location(0) uv: vec2<f32>) -> @location(0) vec4<f32> {
    let center = uv - vec2<f32>(0.5, 0.5);
    let dist = length(center);
    let ring = smoothstep(0.032, 0.029, abs(dist - 0.045));

    let pro_dist = length(uv - u_hud.prograde_uv);
    let pro_marker = smoothstep(0.015, 0.012, abs(pro_dist - 0.018));

    let edge_v = max(abs(center.x), abs(center.y)) * 2.0;
    let shield_vignette = smoothstep(0.75, 1.0, edge_v) * u_hud.shield_flash;

    let fa_tint = mix(vec3<f32>(0.96, 0.62, 0.14), u_hud.accent_color.rgb, u_hud.fa_enabled);
    let col = fa_tint * (ring + pro_marker) + vec3<f32>(0.18, 0.82, 0.96) * shield_vignette;
    let alpha = clamp(ring * 0.85 + pro_marker * 0.9 + shield_vignette * 0.55, 0.0, 1.0);
    return vec4<f32>(col, alpha);
}
