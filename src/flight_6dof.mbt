///|
/// Responsive 6-DoF flight controller supporting Flight Assist ON (velocity-damped coupled
/// vectoring) and Flight Assist OFF (pure Newtonian drift), radial planetary gravity,
/// atmospheric drag, and asymmetric spin on broken wings.

pub(all) struct ShipFlightState {
  entity_id : UInt64
  hull : HullClass
  mut flight_assist : Bool
  mut pos_x : Float
  mut pos_y : Float
  mut pos_z : Float
  mut vel_x : Float
  mut vel_y : Float
  mut vel_z : Float
  mut rot_x : Float
  mut rot_y : Float
  mut rot_z : Float
  mut rot_w : Float
  mut ang_x : Float
  mut ang_y : Float
  mut ang_z : Float
  mut intact_parts : UInt
  mut hull_hp : UInt
  mut shield_hp : UInt
  mut shield_flash : Float
  mut capacitor : UInt
  mut primary_cooldown : UInt
  mut missile_ammo : UInt
  mut missile_cooldown : UInt
  mut lock_target : UInt64
  mut lock_progress : UInt
  mut prng : UInt64
  mut kills : UInt
  mut deaths : UInt
}

///|
pub fn new_ship_state(
  entity_id : UInt64,
  hull : HullClass,
  px : Float,
  py : Float,
  pz : Float,
  seed : UInt64,
) -> ShipFlightState {
  let spec = hull_spec(hull)
  ShipFlightState::{
    entity_id,
    hull,
    flight_assist: true,
    pos_x: px,
    pos_y: py,
    pos_z: pz,
    vel_x: 0.0F,
    vel_y: 0.0F,
    vel_z: 0.0F,
    rot_x: 0.0F,
    rot_y: 0.0F,
    rot_z: 0.0F,
    rot_w: 1.0F,
    ang_x: 0.0F,
    ang_y: 0.0F,
    ang_z: 0.0F,
    intact_parts: part_mask_all,
    hull_hp: spec.max_hull_hp,
    shield_hp: spec.max_shield_hp,
    shield_flash: 0.0F,
    capacitor: 1000U,
    primary_cooldown: 0U,
    missile_ammo: 6U,
    missile_cooldown: 0U,
    lock_target: 0UL,
    lock_progress: 0U,
    prng: seed ^ entity_id,
    kills: 0U,
    deaths: 0U,
  }
}

///|
fn clamp_f32(v : Float, lo : Float, hi : Float) -> Float {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
/// Rotates local vector `(vx, vy, vz)` by unit quaternion `(qx, qy, qz, qw)`.
pub fn quat_rotate_vec(
  qx : Float,
  qy : Float,
  qz : Float,
  qw : Float,
  vx : Float,
  vy : Float,
  vz : Float,
) -> (Float, Float, Float) {
  let tx = 2.0F * (qy * vz - qz * vy)
  let ty = 2.0F * (qz * vx - qx * vz)
  let tz = 2.0F * (qx * vy - qy * vx)
  let rx = vx + qw * tx + (qy * tz - qz * ty)
  let ry = vy + qw * ty + (qz * tx - qx * tz)
  let rz = vz + qw * tz + (qx * ty - qy * tx)
  (rx, ry, rz)
}

///|
/// Integrates quaternion orientation by angular velocity `(ax, ay, az) * dt` and normalizes.
fn integrate_quat(
  qx : Float,
  qy : Float,
  qz : Float,
  qw : Float,
  ax : Float,
  ay : Float,
  az : Float,
  dt : Float,
) -> (Float, Float, Float, Float) {
  let half_dt = 0.5F * dt
  let dx = ax * half_dt
  let dy = ay * half_dt
  let dz = az * half_dt
  let nx = qx + (qw * dx + dy * qz - dz * qy)
  let ny = qy + (qw * dy - dx * qz + dz * qx)
  let nz = qz + (qw * dz + dx * qy - dy * qx)
  let nw = qw - (dx * qx + dy * qy + dz * qz)
  let len = (nx * nx + ny * ny + nz * nz + nw * nw).sqrt()
  let inv = if len > 1.0e-6F { 1.0F / len } else { 1.0F }
  (nx * inv, ny * inv, nz * inv, nw * inv)
}

///|
/// Advances deterministic 6-DoF flight physics by one fixed tick `dt_secs` (`1/60 s`).
pub fn step_ship_flight(
  ship : ShipFlightState,
  thrust_x : Float,
  thrust_y : Float,
  thrust_z : Float,
  pitch_in : Float,
  yaw_in : Float,
  roll_in : Float,
  boost_active : Bool,
  toggle_fa : Bool,
  planet : PlanetDef,
  dt_secs : Float,
) -> (Float, Float, Float) {
  if toggle_fa {
    ship.flight_assist = !ship.flight_assist
  }
  let spec = hull_spec(ship.hull)
  let has_thruster = (ship.intact_parts & part_bit_thruster) != 0U
  let thrust_scale = if has_thruster { 1.0F } else { 0.45F }
  let boost_mult = if boost_active && ship.capacitor > 30U {
    ship.capacitor = ship.capacitor - 8U
    1.65F
  } else {
    if ship.capacitor < 1000U {
      ship.capacitor = if ship.capacitor + 4U > 1000U {
        1000U
      } else {
        ship.capacitor + 4U
      }
    }
    1.0F
  }

  let lx = clamp_f32(thrust_x, -1.0F, 1.0F) * spec.strafe_thrust_n * thrust_scale
  let ly = clamp_f32(thrust_y, -1.0F, 1.0F) * spec.strafe_thrust_n * thrust_scale
  let lz = clamp_f32(thrust_z, -1.0F, 1.0F) * spec.main_thrust_n * thrust_scale * boost_mult

  let (fx, fy, fz) = quat_rotate_vec(
    ship.rot_x,
    ship.rot_y,
    ship.rot_z,
    ship.rot_w,
    lx,
    ly,
    -lz,
  )

  // Compute radial gravity & atmospheric drag relative to primary planet.
  let rx = ship.pos_x - Float::from_double(planet.center_x)
  let ry = ship.pos_y - Float::from_double(planet.center_y)
  let rz = ship.pos_z - Float::from_double(planet.center_z)
  let dist = (rx * rx + ry * ry + rz * rz).sqrt()
  let alt = dist - planet.radius_m
  let mut gx = 0.0F
  let mut gy = 0.0F
  let mut gz = 0.0F
  let mut atmo_drag = 0.0F
  if dist > 1.0F && alt < planet.gravity_cutoff_m {
    let ratio = planet.radius_m / (if dist > planet.radius_m { dist } else { planet.radius_m })
    let gmag = planet.surface_gravity * ratio * ratio
    let inv_d = 1.0F / dist
    gx = -rx * inv_d * gmag
    gy = -ry * inv_d * gmag
    gz = -rz * inv_d * gmag
    if alt < planet.atmosphere_height_m {
      let norm = clamp_f32(
        (planet.atmosphere_height_m - (if alt > 0.0F { alt } else { 0.0F })) /
        planet.atmosphere_height_m,
        0.0F,
        1.0F,
      )
      atmo_drag = norm * norm * 0.35F
    }
  }

  let inv_mass = 1.0F / spec.mass_kg
  ship.vel_x = ship.vel_x + (fx * inv_mass + gx) * dt_secs
  ship.vel_y = ship.vel_y + (fy * inv_mass + gy) * dt_secs
  ship.vel_z = ship.vel_z + (fz * inv_mass + gz) * dt_secs

  // Flight Assist ON applies gentle coupled retro-damping; FA OFF is pure Newtonian drift.
  let lin_damp = (if ship.flight_assist { 0.55F } else { 0.0F }) + atmo_drag
  let damp_factor = clamp_f32(1.0F - lin_damp * dt_secs, 0.0F, 1.0F)
  ship.vel_x = ship.vel_x * damp_factor
  ship.vel_y = ship.vel_y * damp_factor
  ship.vel_z = ship.vel_z * damp_factor

  ship.pos_x = ship.pos_x + ship.vel_x * dt_secs
  ship.pos_y = ship.pos_y + ship.vel_y * dt_secs
  ship.pos_z = ship.pos_z + ship.vel_z * dt_secs

  // Angular torque + wing-shear asymmetry.
  let (asym_yaw, asym_roll) = compute_wing_asymmetry_torque(
    ship.intact_parts,
    thrust_z,
    spec,
  )
  let inertia_inv = 1.0F / (spec.mass_kg * 3.5F)
  let tx = clamp_f32(pitch_in, -1.0F, 1.0F) * spec.torque_strength
  let ty = clamp_f32(yaw_in, -1.0F, 1.0F) * spec.torque_strength + asym_yaw
  let tz = clamp_f32(roll_in, -1.0F, 1.0F) * spec.torque_strength + asym_roll

  ship.ang_x = ship.ang_x + tx * inertia_inv * dt_secs
  ship.ang_y = ship.ang_y + ty * inertia_inv * dt_secs
  ship.ang_z = ship.ang_z + tz * inertia_inv * dt_secs

  let ang_damp = if ship.flight_assist { 3.2F } else { 0.25F }
  let adamp = clamp_f32(1.0F - ang_damp * dt_secs, 0.0F, 1.0F)
  ship.ang_x = ship.ang_x * adamp
  ship.ang_y = ship.ang_y * adamp
  ship.ang_z = ship.ang_z * adamp

  let (nqx, nqy, nqz, nqw) = integrate_quat(
    ship.rot_x,
    ship.rot_y,
    ship.rot_z,
    ship.rot_w,
    ship.ang_x,
    ship.ang_y,
    ship.ang_z,
    dt_secs,
  )
  ship.rot_x = nqx
  ship.rot_y = nqy
  ship.rot_z = nqz
  ship.rot_w = nqw

  // Shield regen & flash decay.
  if ship.shield_flash > 0.0F {
    ship.shield_flash = clamp_f32(ship.shield_flash - dt_secs * 3.0F, 0.0F, 1.0F)
  }
  if ship.shield_hp < spec.max_shield_hp && ship.capacitor > 50U {
    ship.shield_hp = ship.shield_hp + 1U
  }

  // Also forward deterministic impulse to host physics entity if registered.
  (fx * dt_secs, fy * dt_secs, fz * dt_secs)
}
