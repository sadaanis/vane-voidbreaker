///|
/// Compact 128-byte per-ship rollback state codec (`<= 256 bytes/ship` Exit Gate 10.1 guarantee).

pub const MAX_SHIP_ROLLBACK_BYTES : Int = 256
pub const SHIP_ROLLBACK_BYTES : Int = 128

///|
fn write_u32_le(buf : FixedArray[Byte], off : Int, v : UInt) -> Unit {
  for i = 0; i < 4; i = i + 1 {
    buf[off + i] = ((v >> (i * 8)) & 0xFFU).to_byte()
  }
}

///|
fn read_u32_le(buf : FixedArray[Byte], off : Int) -> UInt {
  let mut acc = 0U
  for i = 0; i < 4; i = i + 1 {
    acc = acc | (buf[off + i].to_uint() << (i * 8))
  }
  acc
}

///|
fn write_u64_le(buf : FixedArray[Byte], off : Int, v : UInt64) -> Unit {
  for i = 0; i < 8; i = i + 1 {
    buf[off + i] = ((v >> (i * 8)) & 0xFFUL).to_byte()
  }
}

///|
fn read_u64_le(buf : FixedArray[Byte], off : Int) -> UInt64 {
  let mut acc = 0UL
  for i = 0; i < 8; i = i + 1 {
    acc = acc | (buf[off + i].to_uint64() << (i * 8))
  }
  acc
}

///|
fn write_f32_le(buf : FixedArray[Byte], off : Int, v : Float) -> Unit {
  write_u32_le(buf, off, v.reinterpret_as_uint())
}

///|
fn read_f32_le(buf : FixedArray[Byte], off : Int) -> Float {
  Float::reinterpret_from_uint(read_u32_le(buf, off))
}

///|
/// Serializes `ship` + `world_seed` + `last_tick` into an exact 128-byte buffer (`<= 256 B`).
pub fn serialize_ship_rollback_state(
  world_seed : UInt64,
  last_tick : UInt,
  ship : ShipFlightState,
) -> FixedArray[Byte] {
  let out = FixedArray::make(SHIP_ROLLBACK_BYTES, b'\x00')
  write_u64_le(out, 0, world_seed)
  write_u64_le(out, 8, ship.prng)
  write_u32_le(out, 16, last_tick)

  let fa_bit : UInt = if ship.flight_assist { 1U } else { 0U }
  let flags = (hull_class_id(ship.hull) & 0x3U) |
    ((fa_bit & 0x1U) << 2) |
    ((ship.intact_parts & 0x1FU) << 3) |
    ((ship.capacitor & 0xFFFFU) << 16)
  write_u32_le(out, 20, flags)

  write_f32_le(out, 24, ship.pos_x)
  write_f32_le(out, 28, ship.pos_y)
  write_f32_le(out, 32, ship.pos_z)

  write_f32_le(out, 36, ship.vel_x)
  write_f32_le(out, 40, ship.vel_y)
  write_f32_le(out, 44, ship.vel_z)

  write_f32_le(out, 48, ship.rot_x)
  write_f32_le(out, 52, ship.rot_y)
  write_f32_le(out, 56, ship.rot_z)
  write_f32_le(out, 60, ship.rot_w)

  write_f32_le(out, 64, ship.ang_x)
  write_f32_le(out, 68, ship.ang_y)
  write_f32_le(out, 72, ship.ang_z)

  write_u32_le(out, 76, (ship.hull_hp & 0xFFFFU) | ((ship.shield_hp & 0xFFFFU) << 16))
  write_f32_le(out, 80, ship.shield_flash)
  write_u32_le(
    out,
    84,
    (ship.primary_cooldown & 0xFFFFU) |
      ((ship.missile_cooldown & 0xFFU) << 16) |
      ((ship.missile_ammo & 0xFFU) << 24),
  )
  write_u64_le(out, 88, ship.lock_target)
  write_u32_le(
    out,
    96,
    (ship.lock_progress & 0xFFFFU) |
      ((ship.kills & 0xFFU) << 16) |
      ((ship.deaths & 0xFFU) << 24),
  )
  out
}

///|
/// Restores `ship` deterministically from a 128-byte snapshot and returns `(world_seed, last_tick)`.
pub fn deserialize_ship_rollback_state(
  ship : ShipFlightState,
  bytes : FixedArray[Byte],
) -> (UInt64, UInt) {
  if bytes.length() < SHIP_ROLLBACK_BYTES {
    return (0UL, 0U)
  }
  let world_seed = read_u64_le(bytes, 0)
  ship.prng = read_u64_le(bytes, 8)
  let last_tick = read_u32_le(bytes, 16)

  let flags = read_u32_le(bytes, 20)
  ship.flight_assist = ((flags >> 2) & 0x1U) != 0U
  ship.intact_parts = (flags >> 3) & 0x1FU
  ship.capacitor = (flags >> 16) & 0xFFFFU

  ship.pos_x = read_f32_le(bytes, 24)
  ship.pos_y = read_f32_le(bytes, 28)
  ship.pos_z = read_f32_le(bytes, 32)

  ship.vel_x = read_f32_le(bytes, 36)
  ship.vel_y = read_f32_le(bytes, 40)
  ship.vel_z = read_f32_le(bytes, 44)

  ship.rot_x = read_f32_le(bytes, 48)
  ship.rot_y = read_f32_le(bytes, 52)
  ship.rot_z = read_f32_le(bytes, 56)
  ship.rot_w = read_f32_le(bytes, 60)

  ship.ang_x = read_f32_le(bytes, 64)
  ship.ang_y = read_f32_le(bytes, 68)
  ship.ang_z = read_f32_le(bytes, 72)

  let hp = read_u32_le(bytes, 76)
  ship.hull_hp = hp & 0xFFFFU
  ship.shield_hp = (hp >> 16) & 0xFFFFU
  ship.shield_flash = read_f32_le(bytes, 80)

  let cd = read_u32_le(bytes, 84)
  ship.primary_cooldown = cd & 0xFFFFU
  ship.missile_cooldown = (cd >> 16) & 0xFFU
  ship.missile_ammo = (cd >> 24) & 0xFFU

  ship.lock_target = read_u64_le(bytes, 88)
  let score = read_u32_le(bytes, 96)
  ship.lock_progress = score & 0xFFFFU
  ship.kills = (score >> 16) & 0xFFU
  ship.deaths = (score >> 24) & 0xFFU

  (world_seed, last_tick)
}
