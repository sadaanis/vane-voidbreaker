// Vane: Voidbreaker Alpha — Fresnel Energy Shield & Impact Ripple Shader (WESL).

struct ShieldUniforms {
    impact_dir: vec3<f32>,
    impact_flash: f32,
    shield_color: vec4<f32>,
};

@group(0) @binding(0)
var<uniform> u_shield: ShieldUniforms;

struct ShieldIn {
    @location(0) local_pos: vec3<f32>,
    @location(1) view_normal: vec3<f32>,
};

@fragment
fn fs_main(in: ShieldIn) -> @location(0) vec4<f32> {
    let n = normalize(in.view_normal);
    let fresnel = pow(clamp(1.0 - abs(n.z), 0.0, 1.0), 2.5);
    let p_dir = normalize(in.local_pos);
    let ripple_dot = max(dot(p_dir, normalize(u_shield.impact_dir)), 0.0);
    let impact = pow(ripple_dot, 8.0) * u_shield.impact_flash;
    let alpha = clamp(fresnel * 0.45 + impact * 0.85, 0.0, 0.95);
    let hdr_glow = u_shield.shield_color.rgb * (1.2 + impact * 2.5);
    return vec4<f32>(hdr_glow, alpha);
}
