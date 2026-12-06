///|
/// Orbit Skirmish (FFA) game mode: orbital derelict & planetary canyon spawn beacons,
/// deterministic respawn placement, and kill/death scoring.

pub(all) struct SkirmishSpawnBeacon {
  x : Float
  y : Float
  z : Float
}

///|
pub(all) struct OrbitSkirmishState {
  mut match_ticks_remaining : UInt
  score_limit : UInt
  beacons : Array[SkirmishSpawnBeacon]
}

///|
pub fn new_orbit_skirmish(
  planet_x : Float,
  planet_y : Float,
  planet_z : Float,
  planet_radius_m : Float,
) -> OrbitSkirmishState {
  let r_orbit = planet_radius_m + 14500.0F
  let r_canyon = planet_radius_m + 650.0F
  let beacons : Array[SkirmishSpawnBeacon] = [
    SkirmishSpawnBeacon::{ x: planet_x + r_orbit, y: planet_y, z: planet_z },
    SkirmishSpawnBeacon::{ x: planet_x - r_orbit, y: planet_y, z: planet_z },
    SkirmishSpawnBeacon::{ x: planet_x, y: planet_y + r_orbit, z: planet_z },
    SkirmishSpawnBeacon::{ x: planet_x, y: planet_y, z: planet_z + r_orbit },
    SkirmishSpawnBeacon::{ x: planet_x + r_canyon, y: planet_y + 200.0F, z: planet_z },
    SkirmishSpawnBeacon::{ x: planet_x, y: planet_y + r_canyon, z: planet_z + 200.0F },
    SkirmishSpawnBeacon::{ x: planet_x - r_canyon, y: planet_y + 200.0F, z: planet_z },
    SkirmishSpawnBeacon::{ x: planet_x, y: planet_y + 200.0F, z: planet_z - r_canyon },
  ]
  OrbitSkirmishState::{
    match_ticks_remaining: 36000U, // 10 minutes @ 60 Hz
    score_limit: 25U,
    beacons,
  }
}

///|
pub fn select_spawn_beacon(
  mode : OrbitSkirmishState,
  entity_id : UInt64,
  tick_index : UInt,
) -> SkirmishSpawnBeacon {
  let idx = ((entity_id + tick_index.to_uint64()) % mode.beacons.length().to_uint64()).to_int()
  mode.beacons[idx]
}
