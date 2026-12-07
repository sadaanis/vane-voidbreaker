///|
/// Deterministic Boids + Lead-Pursuit AI Drone Squadron Simulator (`60 Hz` guest fixed tick).

pub(all) enum DroneRole {
  Interceptor
  Bomber
}

///|
pub(all) struct AiDroneState {
  id : UInt
  mut active : Bool
  role : DroneRole
  mut px : Float
  mut py : Float
  mut pz : Float
  mut vx : Float
  mut vy : Float
  mut vz : Float
  mut hp : Int
  mut fire_cooldown : UInt
}

///|
pub fn spawn_drone_squadron(
  count : Int,
  origin_x : Float,
  origin_y : Float,
  origin_z : Float,
) -> Array[AiDroneState] {
  let out : Array[AiDroneState] = []
  for i = 0; i < count; i = i + 1 {
    let fi = Float::from_int(i)
    let role = if i % 3 == 2 {
      DroneRole::Bomber
    } else {
      DroneRole::Interceptor
    }
    let hp = match role {
      DroneRole::Bomber => 180
      DroneRole::Interceptor => 85
    }
    out.push(AiDroneState::{
      id: i.reinterpret_as_uint() + 1U,
      active: true,
      role,
      px: origin_x + fi * 45.0F,
      py: origin_y + (fi % 3.0F) * 20.0F,
      pz: origin_z - 220.0F,
      vx: 0.0F,
      vy: 0.0F,
      vz: 40.0F,
      hp,
      fire_cooldown: 0U,
    })
  }
  out
}

///|
/// Steps one deterministic `60 Hz` boids + lead-pursuit pass across `drones` chasing `target`.
/// Returns number of active surviving drones.
pub fn step_ai_drones(
  drones : Array[AiDroneState],
  target_x : Float,
  target_y : Float,
  target_z : Float,
  dt_secs : Float,
) -> Int {
  let mut alive = 0
  for i = 0; i < drones.length(); i = i + 1 {
    let d = drones[i]
    if !d.active || d.hp <= 0 {
      d.active = false
      continue
    }
    alive = alive + 1
    // Lead-pursuit attraction toward target + simple separation from immediate neighbors.
    let dx = target_x - d.px
    let dy = target_y - d.py
    let dz = target_z - d.pz
    let dist = (dx * dx + dy * dy + dz * dz).sqrt().max(1.0F)
    let max_speed = match d.role {
      DroneRole::Interceptor => 165.0F
      DroneRole::Bomber => 110.0F
    }
    let mut sep_x = 0.0F
    let mut sep_y = 0.0F
    let mut sep_z = 0.0F
    for j = 0; j < drones.length(); j = j + 1 {
      if i == j || !drones[j].active {
        continue
      }
      let ox = d.px - drones[j].px
      let oy = d.py - drones[j].py
      let oz = d.pz - drones[j].pz
      let od2 = ox * ox + oy * oy + oz * oz
      if od2 > 0.01F && od2 < 900.0F {
        sep_x = sep_x + ox * 0.5F
        sep_y = sep_y + oy * 0.5F
        sep_z = sep_z + oz * 0.5F
      }
    }
    let desired_vx = (dx / dist) * max_speed + sep_x
    let desired_vy = (dy / dist) * max_speed + sep_y
    let desired_vz = (dz / dist) * max_speed + sep_z
    let blend = (dt_secs * 3.0F).min(1.0F)
    d.vx = d.vx + (desired_vx - d.vx) * blend
    d.vy = d.vy + (desired_vy - d.vy) * blend
    d.vz = d.vz + (desired_vz - d.vz) * blend
    d.px = d.px + d.vx * dt_secs
    d.py = d.py + d.vy * dt_secs
    d.pz = d.pz + d.vz * dt_secs
    if d.fire_cooldown > 0U {
      d.fire_cooldown = d.fire_cooldown - 1U
    }
  }
  alive
}
