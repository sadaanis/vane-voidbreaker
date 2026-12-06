///|
/// Vane: Voidbreaker Alpha — `vane:game@0.1.0` `guest-module` Component Model exports.

pub fn init_(world_seed : UInt64) -> Unit {
  @vb.vb_init(world_seed)
}

///|
pub fn tick(tick_index : UInt, dt_secs : Float) -> Unit {
  @vb.vb_tick(tick_index, dt_secs)
}

///|
pub fn save_rollback_state(entity : UInt64) -> FixedArray[Byte] {
  @vb.vb_save_rollback_state(entity)
}

///|
pub fn load_rollback_state(entity : UInt64, bytes : FixedArray[Byte]) -> Unit {
  @vb.vb_load_rollback_state(entity, bytes)
}
