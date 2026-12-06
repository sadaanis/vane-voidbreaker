// Vane: Voidbreaker Alpha — Planetary Triplanar Biome Surface Shader (WESL).
// Bounded and validated by vane-shader-guard (zero unbounded loops, <= 16 samples).

struct PlanetSurfaceUniforms {
    sun_dir: vec3<f32>,
    planet_radius_m: f32,
    biome_tint: vec4<f32>,
    atmo_rim_color: vec4<f32>,
};

@group(0) @binding(0)
var<uniform> u_surface: PlanetSurfaceUniforms;

struct SurfaceIn {
    @location(0) world_pos: vec3<f32>,
    @location(1) world_normal: vec3<f32>,
    @location(2) splat_weights: vec4<f32>,
};

@fragment
fn fs_main(in: SurfaceIn) -> @location(0) vec4<f32> {
    let n = normalize(in.world_normal);
    let sun = normalize(u_surface.sun_dir);
    let ndotl = max(dot(n, sun), 0.04);

    let sand = vec3<f32>(0.72, 0.50, 0.32) * in.splat_weights.x;
    let rock = vec3<f32>(0.42, 0.28, 0.22) * in.splat_weights.y;
    let basalt = vec3<f32>(0.18, 0.20, 0.24) * in.splat_weights.z;
    let dust = vec3<f32>(0.58, 0.56, 0.54) * in.splat_weights.w;
    let albedo = (sand + rock + basalt + dust) * u_surface.biome_tint.rgb;

    let strata = 0.92 + 0.08 * sin(length(in.world_pos) * 0.15);
    let rim = pow(clamp(1.0 - max(dot(n, normalize(-in.world_pos)), 0.0), 0.0, 1.0), 3.0);
    let color = albedo * strata * ndotl + u_surface.atmo_rim_color.rgb * rim * 0.35;
    return vec4<f32>(color, 1.0);
}
