///|
/// Deterministic procedural star system generator & bit-identical planetary terrain height sampler
/// matching `vane_planet::cubesphere` and `cubesphere_lod.wgsl`.

pub(all) enum BiomeKind {
  AridCanyon
  OceanicArchipelago
  VolcanicBasalt
  IceMoon
}

///|
pub(all) struct PlanetDef {
  id : UInt
  seed : UInt64
  center_x : Double
  center_y : Double
  center_z : Double
  radius_m : Float
  amplitude_m : Float
  noise_freq : Float
  surface_gravity : Float
  atmosphere_height_m : Float
  gravity_cutoff_m : Float
  biome : BiomeKind
}

///|
pub(all) struct AsteroidOrDerelict {
  id : UInt
  x : Double
  y : Double
  z : Double
  radius_m : Float
  is_derelict : Bool
}

///|
pub(all) struct StarSystem {
  world_seed : UInt64
  star_radius_m : Float
  planets : Array[PlanetDef]
  landmarks : Array[AsteroidOrDerelict]
}

///|
pub fn splitmix64_next(state : Ref[UInt64]) -> UInt64 {
  state.val = state.val + 0x9E37_79B9_7F4A_7C15UL
  let mut z = state.val
  z = (z ^ (z >> 30)) * 0xBF58_476D_1CE4_E5B9UL
  z = (z ^ (z >> 27)) * 0x94D0_49BB_1331_11EBUL
  z ^ (z >> 31)
}

///|
fn unit_float(rng : Ref[UInt64]) -> Double {
  let v = splitmix64_next(rng) >> 11
  v.to_double() / 9007199254740992.0
}

///|
/// Generates a deterministic Voidbreaker star system from `world_seed`:
/// 1 central star + 3-4 flyable Cube-Sphere planets + asteroid belt & orbital derelicts.
pub fn generate_star_system(world_seed : UInt64) -> StarSystem {
  let rng : Ref[UInt64] = { val: world_seed ^ 0x564F_4944_4252_4B31UL }
  let planet_count = 3 + (splitmix64_next(rng) & 1UL).to_int()
  let planets : Array[PlanetDef] = []
  let biomes : Array[BiomeKind] = [
    BiomeKind::AridCanyon,
    BiomeKind::OceanicArchipelago,
    BiomeKind::VolcanicBasalt,
    BiomeKind::IceMoon,
  ]

  for i = 0; i < planet_count; i = i + 1 {
    let pseed = splitmix64_next(rng)
    let angle = unit_float(rng) * 6.283185307179586
    let orbit_dist = 80000.0 + i.to_double() * 65000.0 + unit_float(rng) * 15000.0
    let radius_m : Float = Float::from_double(8500.0 + unit_float(rng) * 7000.0)
    let biome = biomes[i % 4]
    let elev_y = (unit_float(rng) - 0.5) * 6000.0
    planets.push(PlanetDef::{
      id: i.reinterpret_as_uint(),
      seed: pseed,
      center_x: @math.cos(angle) * orbit_dist,
      center_y: elev_y,
      center_z: @math.sin(angle) * orbit_dist,
      radius_m,
      amplitude_m: Float::from_double(520.0 + unit_float(rng) * 180.0),
      noise_freq: 3.25F,
      surface_gravity: Float::from_double(7.5 + unit_float(rng) * 3.5),
      atmosphere_height_m: 4500.0F,
      gravity_cutoff_m: 28000.0F,
      biome,
    })
  }

  let landmarks : Array[AsteroidOrDerelict] = []
  // Anchor asteroid belt & orbital derelicts around planet 0 (the primary Orbit Skirmish arena).
  let p0 = planets[0]
  for i = 0; i < 24; i = i + 1 {
    let a = (i.to_double() / 24.0) * 6.283185307179586 + unit_float(rng) * 0.15
    let ring_r = p0.radius_m.to_double() + 14000.0 + unit_float(rng) * 8000.0
    let dy = (unit_float(rng) - 0.5) * 2800.0
    let is_derelict = i % 6 == 0
    landmarks.push(AsteroidOrDerelict::{
      id: (100 + i).reinterpret_as_uint(),
      x: p0.center_x + @math.cos(a) * ring_r,
      y: p0.center_y + dy,
      z: p0.center_z + @math.sin(a) * ring_r,
      radius_m: if is_derelict { 95.0F } else { Float::from_double(18.0 + unit_float(rng) * 55.0) },
      is_derelict,
    })
  }

  StarSystem::{ world_seed, star_radius_m: 38000.0F, planets, landmarks }
}

///|
/// Bit-exact `UInt` lattice hash matching `vane_planet::cubesphere::hash3_u32` and WGSL.
pub fn hash3_u32(
  seed_lo : UInt,
  seed_hi : UInt,
  x : Int,
  y : Int,
  z : Int,
) -> UInt {
  let mut h = seed_lo ^
    (seed_hi * 0x9E37_79B9U) ^
    (x.reinterpret_as_uint() * 0x85EB_CA6BU) ^
    (y.reinterpret_as_uint() * 0xC2B2_AE35U) ^
    (z.reinterpret_as_uint() * 0x27D4_EB2FU)
  h = h ^ (h >> 16)
  h = h * 0x85EB_CA6BU
  h = h ^ (h >> 13)
  h = h * 0xC2B2_AE35U
  h ^ (h >> 16)
}

///|
fn fade_f32(t : Float) -> Float {
  t * t * t * (t * (t * 6.0F - 15.0F) + 10.0F)
}

///|
fn mix_f32(a : Float, b : Float, t : Float) -> Float {
  a + (b - a) * t
}

///|
fn grad_dot_f32(hash : UInt, dx : Float, dy : Float, dz : Float) -> Float {
  match (hash & 15U).reinterpret_as_int() {
    0 => dx + dy
    1 => -dx + dy
    2 => dx - dy
    3 => -dx - dy
    4 => dx + dz
    5 => -dx + dz
    6 => dx - dz
    7 => -dx - dz
    8 | 12 => dy + dz
    9 | 13 => -dy + dz
    10 | 14 => dy - dz
    _ => -dy - dz
  }
}

///|
fn gradient_noise_3d_f32(
  seed_lo : UInt,
  seed_hi : UInt,
  px : Float,
  py : Float,
  pz : Float,
) -> Float {
  let fx = Float::from_double(px.to_double().floor())
  let fy = Float::from_double(py.to_double().floor())
  let fz = Float::from_double(pz.to_double().floor())
  let xi = fx.to_int()
  let yi = fy.to_int()
  let zi = fz.to_int()

  let xf = px - fx
  let yf = py - fy
  let zf = pz - fz

  let u = fade_f32(xf)
  let v = fade_f32(yf)
  let w = fade_f32(zf)

  let c000 = grad_dot_f32(hash3_u32(seed_lo, seed_hi, xi, yi, zi), xf, yf, zf)
  let c100 = grad_dot_f32(
    hash3_u32(seed_lo, seed_hi, xi + 1, yi, zi),
    xf - 1.0F,
    yf,
    zf,
  )
  let c010 = grad_dot_f32(
    hash3_u32(seed_lo, seed_hi, xi, yi + 1, zi),
    xf,
    yf - 1.0F,
    zf,
  )
  let c110 = grad_dot_f32(
    hash3_u32(seed_lo, seed_hi, xi + 1, yi + 1, zi),
    xf - 1.0F,
    yf - 1.0F,
    zf,
  )
  let c001 = grad_dot_f32(
    hash3_u32(seed_lo, seed_hi, xi, yi, zi + 1),
    xf,
    yf,
    zf - 1.0F,
  )
  let c101 = grad_dot_f32(
    hash3_u32(seed_lo, seed_hi, xi + 1, yi, zi + 1),
    xf - 1.0F,
    yf,
    zf - 1.0F,
  )
  let c011 = grad_dot_f32(
    hash3_u32(seed_lo, seed_hi, xi, yi + 1, zi + 1),
    xf,
    yf - 1.0F,
    zf - 1.0F,
  )
  let c111 = grad_dot_f32(
    hash3_u32(seed_lo, seed_hi, xi + 1, yi + 1, zi + 1),
    xf - 1.0F,
    yf - 1.0F,
    zf - 1.0F,
  )

  let x00 = mix_f32(c000, c100, u)
  let x10 = mix_f32(c010, c110, u)
  let x01 = mix_f32(c001, c101, u)
  let x11 = mix_f32(c011, c111, u)

  let y0 = mix_f32(x00, x10, v)
  let y1 = mix_f32(x01, x11, v)
  mix_f32(y0, y1, w)
}

///|
fn eval_fbm4_f32(
  seed_lo : UInt,
  seed_hi : UInt,
  dx : Float,
  dy : Float,
  dz : Float,
  freq : Float,
) -> Float {
  let mut sum = 0.0F
  let mut amp = 0.5F
  let mut f = freq
  for i = 0; i < 4; i = i + 1 {
    let off = i.reinterpret_as_uint() * 1013U
    sum = sum + amp * gradient_noise_3d_f32(seed_lo + off, seed_hi, dx * f, dy * f, dz * f)
    f = f * 2.0F
    amp = amp * 0.5F
  }
  sum
}

///|
fn eval_ridged4_f32(
  seed_lo : UInt,
  seed_hi : UInt,
  dx : Float,
  dy : Float,
  dz : Float,
  freq : Float,
) -> Float {
  let mut sum = 0.0F
  let mut amp = 0.5F
  let mut f = freq
  for i = 0; i < 4; i = i + 1 {
    let off = i.reinterpret_as_uint() * 2027U + 17U
    let n = gradient_noise_3d_f32(seed_lo + off, seed_hi, dx * f, dy * f, dz * f)
    let r = 1.0F - (if n < 0.0F { -n } else { n })
    sum = sum + amp * (r * r)
    f = f * 2.0F
    amp = amp * 0.5F
  }
  sum
}

///|
/// Evaluates planetary terrain height (meters relative to `planet.radius_m`) matching `vane-planet`.
pub fn eval_planet_height_m(
  planet : PlanetDef,
  dir_x : Float,
  dir_y : Float,
  dir_z : Float,
) -> Float {
  let len = (dir_x * dir_x + dir_y * dir_y + dir_z * dir_z).sqrt()
  let inv = if len > 1.0e-6F { 1.0F / len } else { 1.0F }
  let dx = dir_x * inv
  let dy = dir_y * inv
  let dz = dir_z * inv
  let seed_lo = (planet.seed & 0xFFFF_FFFFUL).to_uint()
  let seed_hi = (planet.seed >> 32).to_uint()
  let base = eval_fbm4_f32(seed_lo, seed_hi, dx, dy, dz, planet.noise_freq)
  let ridge = eval_ridged4_f32(
    seed_lo,
    seed_hi,
    dx,
    dy,
    dz,
    planet.noise_freq * 1.75F,
  )

  let h_norm = match planet.biome {
    BiomeKind::AridCanyon => {
      let plateau = Float::from_double((base * 5.0F + 0.5F).to_double().floor()) * 0.2F
      let abs_b = if base < 0.0F { -base } else { base }
      let c = 1.0F - abs_b * 3.5F
      let canyon = if c > 0.0F { c } else { 0.0F }
      (plateau * 0.55F + ridge * 0.45F) - canyon * 0.65F
    }
    BiomeKind::OceanicArchipelago => base * 0.8F + (ridge - 0.35F) * 0.45F
    BiomeKind::VolcanicBasalt => (ridge - 0.4F) * 1.25F + base * 0.3F
    BiomeKind::IceMoon => {
      let t = ridge - 0.55F
      let t_pos = if t > 0.0F { t } else { 0.0F }
      base * 0.4F + t_pos * 0.9F
    }
  }
  h_norm * planet.amplitude_m
}
