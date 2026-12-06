///|
/// Three balanced Voidbreaker ship hulls assembled from 5 breakable physical sub-parts
/// (`CockpitCore`, `LeftWing`, `RightWing`, `MainThruster`, `DorsalTurret`).

pub(all) enum HullClass {
  ViperInterceptor
  KestrelStriker
  BastionGunship
}

///|
pub(all) enum SubPartSlot {
  CockpitCore
  LeftWing
  RightWing
  MainThruster
  DorsalTurret
}

///|
pub(all) struct HullSpec {
  hull_class : HullClass
  mass_kg : Float
  main_thrust_n : Float
  strafe_thrust_n : Float
  torque_strength : Float
  max_hull_hp : UInt
  max_shield_hp : UInt
  part_max_hp : UInt
  wing_lever_arm_m : Float
}

///|
pub fn hull_spec(hull : HullClass) -> HullSpec {
  match hull {
    HullClass::ViperInterceptor =>
      HullSpec::{
        hull_class: hull,
        mass_kg: 1100.0F,
        main_thrust_n: 52000.0F,
        strafe_thrust_n: 26000.0F,
        torque_strength: 18500.0F,
        max_hull_hp: 160U,
        max_shield_hp: 120U,
        part_max_hp: 55U,
        wing_lever_arm_m: 2.8F,
      }
    HullClass::KestrelStriker =>
      HullSpec::{
        hull_class: hull,
        mass_kg: 1550.0F,
        main_thrust_n: 64000.0F,
        strafe_thrust_n: 30000.0F,
        torque_strength: 16000.0F,
        max_hull_hp: 220U,
        max_shield_hp: 160U,
        part_max_hp: 75U,
        wing_lever_arm_m: 3.4F,
      }
    HullClass::BastionGunship =>
      HullSpec::{
        hull_class: hull,
        mass_kg: 2400.0F,
        main_thrust_n: 78000.0F,
        strafe_thrust_n: 34000.0F,
        torque_strength: 13500.0F,
        max_hull_hp: 340U,
        max_shield_hp: 240U,
        part_max_hp: 110U,
        wing_lever_arm_m: 4.1F,
      }
  }
}

///|
pub fn hull_class_id(hull : HullClass) -> UInt {
  match hull {
    HullClass::ViperInterceptor => 0U
    HullClass::KestrelStriker => 1U
    HullClass::BastionGunship => 2U
  }
}

///|
pub fn hull_class_from_id(id : UInt) -> HullClass {
  match id % 3U {
    0U => HullClass::ViperInterceptor
    1U => HullClass::KestrelStriker
    _ => HullClass::BastionGunship
  }
}

///|
/// Intact sub-part bitmask constants (`bit 0..4` for the 5 physical sub-parts).
pub let part_bit_core : UInt = 1U << 0
pub let part_bit_left_wing : UInt = 1U << 1
pub let part_bit_right_wing : UInt = 1U << 2
pub let part_bit_thruster : UInt = 1U << 3
pub let part_bit_turret : UInt = 1U << 4
pub let part_mask_all : UInt = 0x1FU

///|
/// Computes asymmetric yaw/roll torque bias when a left or right wing has sheared off.
pub fn compute_wing_asymmetry_torque(
  intact_mask : UInt,
  forward_throttle : Float,
  spec : HullSpec,
) -> (Float, Float) {
  let has_left = (intact_mask & part_bit_left_wing) != 0U
  let has_right = (intact_mask & part_bit_right_wing) != 0U
  let abs_t = if forward_throttle < 0.0F {
    -forward_throttle
  } else {
    forward_throttle
  }
  if has_left && !has_right {
    // Missing right wing pulls yaw/roll to starboard.
    (abs_t * spec.torque_strength * 0.42F, -abs_t * spec.torque_strength * 0.35F)
  } else if !has_left && has_right {
    // Missing left wing pulls yaw/roll to port.
    (-abs_t * spec.torque_strength * 0.42F, abs_t * spec.torque_strength * 0.35F)
  } else {
    (0.0F, 0.0F)
  }
}
