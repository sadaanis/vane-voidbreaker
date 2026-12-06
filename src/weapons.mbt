///|
/// Dual-mode pulse cannons (`PreSpawned` deterministic projectile pool), lock-on micro-missiles,
/// shield impact HUD flashes, wing-shear damage, and CommandBuffer audio/transform packing.

pub(all) enum ProjectileKind {
  PulseBolt
  MicroMissile
}

///|
pub(all) struct ProjectileSlot {
  mut active : Bool
  mut kind : ProjectileKind
  mut owner_entity : UInt64
  mut target_entity : UInt64
  mut px : Float
  mut py : Float
  mut pz : Float
  mut vx : Float
  mut vy : Float
  mut vz : Float
  mut ttl_ticks : UInt
  mut damage : UInt
}

///|
pub const MAX_PROJECTILES : Int = 64

///|
pub fn new_projectile_pool() -> Array[ProjectileSlot] {
  let pool : Array[ProjectileSlot] = []
  for _i = 0; _i < MAX_PROJECTILES; _i = _i + 1 {
    pool.push(ProjectileSlot::{
      active: false,
      kind: ProjectileKind::PulseBolt,
      owner_entity: 0UL,
      target_entity: 0UL,
      px: 0.0F,
      py: 0.0F,
      pz: 0.0F,
      vx: 0.0F,
      vy: 0.0F,
      vz: 0.0F,
      ttl_ticks: 0U,
      damage: 0U,
    })
  }
  pool
}

///|
/// Deterministic SFX clip hashes (tagged by canonical names so host audio maps them cleanly).
pub fn audio_tag_pulse() -> FixedArray[Byte] {
  let out = FixedArray::make(32, b'\x00')
  out[0] = b'\x50'
  out[1] = b'\x55'
  out[2] = b'\x4C'
  out[3] = b'\x53'
  out
}

///|
pub fn audio_tag_missile() -> FixedArray[Byte] {
  let out = FixedArray::make(32, b'\x00')
  out[0] = b'\x4D'
  out[1] = b'\x49'
  out[2] = b'\x53'
  out[3] = b'\x4C'
  out
}

///|
pub fn audio_tag_explosion() -> FixedArray[Byte] {
  let out = FixedArray::make(32, b'\x00')
  out[0] = b'\x45'
  out[1] = b'\x58'
  out[2] = b'\x50'
  out[3] = b'\x4C'
  out
}

///|
fn alloc_projectile(pool : Array[ProjectileSlot]) -> ProjectileSlot? {
  for i = 0; i < pool.length(); i = i + 1 {
    if !pool[i].active {
      return Some(pool[i])
    }
  }
  None
}

///|
/// Fires pulse cannon or lock-on micro-missile from `ship` if cooldown & capacitor allow.
pub fn try_fire_weapons(
  ship : ShipFlightState,
  fire_primary : Bool,
  fire_missile : Bool,
  pool : Array[ProjectileSlot],
) -> (Bool, Bool) {
  let mut fired_pulse = false
  let mut fired_missile = false

  if ship.primary_cooldown > 0U {
    ship.primary_cooldown = ship.primary_cooldown - 1U
  }
  if ship.missile_cooldown > 0U {
    ship.missile_cooldown = ship.missile_cooldown - 1U
  }

  let (fwd_x, fwd_y, fwd_z) = quat_rotate_vec(
    ship.rot_x,
    ship.rot_y,
    ship.rot_z,
    ship.rot_w,
    0.0F,
    0.0F,
    -1.0F,
  )

  if fire_primary && ship.primary_cooldown == 0U && ship.capacitor >= 20U {
    match alloc_projectile(pool) {
      Some(slot) => {
        slot.active = true
        slot.kind = ProjectileKind::PulseBolt
        slot.owner_entity = ship.entity_id
        slot.target_entity = 0UL
        slot.px = ship.pos_x + fwd_x * 4.5F
        slot.py = ship.pos_y + fwd_y * 4.5F
        slot.pz = ship.pos_z + fwd_z * 4.5F
        slot.vx = ship.vel_x + fwd_x * 650.0F
        slot.vy = ship.vel_y + fwd_y * 650.0F
        slot.vz = ship.vel_z + fwd_z * 650.0F
        slot.ttl_ticks = 90U
        slot.damage = 28U
        ship.primary_cooldown = 8U
        ship.capacitor = ship.capacitor - 20U
        fired_pulse = true
      }
      None => ()
    }
  }

  if fire_missile &&
    ship.missile_cooldown == 0U &&
    ship.missile_ammo > 0U &&
    ship.lock_progress >= 45U {
    match alloc_projectile(pool) {
      Some(slot) => {
        slot.active = true
        slot.kind = ProjectileKind::MicroMissile
        slot.owner_entity = ship.entity_id
        slot.target_entity = ship.lock_target
        slot.px = ship.pos_x + fwd_x * 5.0F
        slot.py = ship.pos_y + fwd_y * 5.0F - 1.0F
        slot.pz = ship.pos_z + fwd_z * 5.0F
        slot.vx = ship.vel_x + fwd_x * 260.0F
        slot.vy = ship.vel_y + fwd_y * 260.0F
        slot.vz = ship.vel_z + fwd_z * 260.0F
        slot.ttl_ticks = 180U
        slot.damage = 75U
        ship.missile_ammo = ship.missile_ammo - 1U
        ship.missile_cooldown = 45U
        ship.lock_progress = 0U
        fired_missile = true
      }
      None => ()
    }
  }

  (fired_pulse, fired_missile)
}

///|
/// Applies hit damage to `target` (absorbs into shields first, triggers cockpit HUD flash,
/// and can shear off left/right wing on heavy side hits). Returns `true` if hull destroyed.
pub fn apply_damage_to_ship(
  target : ShipFlightState,
  damage : UInt,
  hit_local_x : Float,
) -> Bool {
  target.shield_flash = 1.0F
  let mut rem = damage
  if target.shield_hp > 0U {
    if target.shield_hp >= rem {
      target.shield_hp = target.shield_hp - rem
      return false
    } else {
      rem = rem - target.shield_hp
      target.shield_hp = 0U
    }
  }

  // Wing shear check on lateral impact when shields collapse.
  if hit_local_x < -0.5F && (target.intact_parts & part_bit_left_wing) != 0U && rem >= 25U {
    target.intact_parts = target.intact_parts & (part_bit_left_wing ^ 0xFFFFU)
  } else if hit_local_x > 0.5F &&
    (target.intact_parts & part_bit_right_wing) != 0U &&
    rem >= 25U {
    target.intact_parts = target.intact_parts & (part_bit_right_wing ^ 0xFFFFU)
  }

  if target.hull_hp <= rem {
    target.hull_hp = 0U
    true
  } else {
    target.hull_hp = target.hull_hp - rem
    false
  }
}

///|
/// Steps active projectiles, homing micro-missiles, and ship collision hits deterministically.
pub fn step_projectiles(
  pool : Array[ProjectileSlot],
  ships : Array[ShipFlightState],
  dt_secs : Float,
) -> Array[(UInt64, UInt64)] {
  let kills : Array[(UInt64, UInt64)] = []
  for i = 0; i < pool.length(); i = i + 1 {
    let p = pool[i]
    if !p.active {
      continue
    }
    if p.ttl_ticks == 0U {
      p.active = false
      continue
    }
    p.ttl_ticks = p.ttl_ticks - 1U

    // Homing guidance for micro-missiles.
    match p.kind {
      ProjectileKind::MicroMissile =>
        for j = 0; j < ships.length(); j = j + 1 {
          if ships[j].entity_id == p.target_entity {
            let dx = ships[j].pos_x - p.px
            let dy = ships[j].pos_y - p.py
            let dz = ships[j].pos_z - p.pz
            let d = (dx * dx + dy * dy + dz * dz).sqrt()
            if d > 1.0F {
              let inv = 1.0F / d
              p.vx = p.vx + (dx * inv * 320.0F - p.vx) * 0.12F
              p.vy = p.vy + (dy * inv * 320.0F - p.vy) * 0.12F
              p.vz = p.vz + (dz * inv * 320.0F - p.vz) * 0.12F
            }
          }
        }
      ProjectileKind::PulseBolt => ()
    }

    p.px = p.px + p.vx * dt_secs
    p.py = p.py + p.vy * dt_secs
    p.pz = p.pz + p.vz * dt_secs

    for j = 0; j < ships.length(); j = j + 1 {
      let s = ships[j]
      if s.entity_id == p.owner_entity || s.hull_hp == 0U {
        continue
      }
      let dx = p.px - s.pos_x
      let dy = p.py - s.pos_y
      let dz = p.pz - s.pos_z
      let dist_sq = dx * dx + dy * dy + dz * dz
      if dist_sq <= 36.0F {
        p.active = false
        let destroyed = apply_damage_to_ship(s, p.damage, dx)
        if destroyed {
          kills.push((p.owner_entity, s.entity_id))
        }
        break
      }
    }
  }
  kills
}
