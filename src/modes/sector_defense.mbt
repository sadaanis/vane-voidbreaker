///|
/// Sector Defense (1–4 Player Co-op): Protect the central Orbital Relay Core against escalating
/// deterministic AI interceptor & bomber waves plus Boss Frigate milestones.

pub(all) struct SectorDefenseState {
  mut relay_hp : Int
  max_relay_hp : Int
  mut wave_index : UInt
  mut wave_ticks_elapsed : UInt
  mut boss_active : Bool
  mut victory : Bool
  mut relay_pos_x : Float
  mut relay_pos_y : Float
  mut relay_pos_z : Float
}

///|
pub fn new_sector_defense(
  planet_x : Float,
  planet_y : Float,
  planet_z : Float,
  planet_radius_m : Float,
) -> SectorDefenseState {
  SectorDefenseState::{
    relay_hp: 5000,
    max_relay_hp: 5000,
    wave_index: 1U,
    wave_ticks_elapsed: 0U,
    boss_active: false,
    victory: false,
    relay_pos_x: planet_x + planet_radius_m + 3500.0F,
    relay_pos_y: planet_y + 400.0F,
    relay_pos_z: planet_z,
  }
}

///|
/// Returns the target AI drone count for `wave_index` (scales smoothly up to wave Boss milestone).
pub fn target_drones_for_wave(wave_index : UInt) -> Int {
  let raw = 4 + wave_index.reinterpret_as_int() * 2
  if raw > 16 { 16 } else { raw }
}

///|
/// Advances Sector Defense state by 1 fixed `60 Hz` tick; returns `true` when advancing to next wave.
pub fn step_sector_defense(
  state : SectorDefenseState,
  active_drones : Int,
) -> Bool {
  if state.relay_hp <= 0 || state.victory {
    return false
  }
  state.wave_ticks_elapsed = state.wave_ticks_elapsed + 1U
  if active_drones == 0 && state.wave_ticks_elapsed >= 120U {
    if state.wave_index >= 5U {
      state.victory = true
      return false
    }
    state.wave_index = state.wave_index + 1U
    state.wave_ticks_elapsed = 0U
    state.boss_active = state.wave_index % 3U == 0U
    return true
  }
  false
}

///|
pub fn damage_relay_core(state : SectorDefenseState, dmg : Int) -> Unit {
  if dmg > 0 {
    let next = state.relay_hp - dmg
    state.relay_hp = if next < 0 { 0 } else { next }
  }
}
