///|
/// Mid-match Salvage Pickup Economy & Ship Upgrades (`<= 256 B` rollback compatible).

pub(all) struct ShipUpgradeState {
  mut salvage_scrap : UInt
  mut shield_tier : UInt
  mut cannon_tier : UInt
  mut thruster_tier : UInt
}

///|
pub fn new_ship_upgrades() -> ShipUpgradeState {
  ShipUpgradeState::{
    salvage_scrap: 0U,
    shield_tier: 0U,
    cannon_tier: 0U,
    thruster_tier: 0U,
  }
}

///|
pub fn add_salvage_scrap(up : ShipUpgradeState, amount : UInt) -> Unit {
  up.salvage_scrap = up.salvage_scrap + amount
}

///|
/// Upgrades subsystem (`0 = shield_regen`, `1 = cannon_rate`, `2 = thruster_boost`), max tier `3`.
/// Cost scales by tier (`50`, `100`, `150` salvage scrap).
pub fn try_purchase_upgrade(up : ShipUpgradeState, slot : Int) -> Bool {
  let cur_tier = match slot {
    0 => up.shield_tier
    1 => up.cannon_tier
    2 => up.thruster_tier
    _ => return false
  }
  if cur_tier >= 3U {
    return false
  }
  let cost = (cur_tier + 1U) * 50U
  if up.salvage_scrap < cost {
    return false
  }
  up.salvage_scrap = up.salvage_scrap - cost
  match slot {
    0 => up.shield_tier = up.shield_tier + 1U
    1 => up.cannon_tier = up.cannon_tier + 1U
    _ => up.thruster_tier = up.thruster_tier + 1U
  }
  true
}

///|
pub fn thruster_multiplier(up : ShipUpgradeState) -> Float {
  1.0F + Float::from_int(up.thruster_tier.reinterpret_as_int()) * 0.12F
}

///|
pub fn pack_upgrades_u32(up : ShipUpgradeState) -> UInt {
  (up.salvage_scrap & 0xFFFFU) |
    ((up.shield_tier & 0xFU) << 16) |
    ((up.cannon_tier & 0xFU) << 20) |
    ((up.thruster_tier & 0xFU) << 24)
}
