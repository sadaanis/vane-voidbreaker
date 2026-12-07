///|
/// Vane: Voidbreaker Alpha — Main Component Model Guest Runtime (`vane:game@0.1.0`).

let world_seed_ref : Ref[UInt64] = { val: 0UL }
let system_ref : Ref[StarSystem?] = { val: None }
let skirmish_ref : Ref[ @modes.OrbitSkirmishState? ] = { val: None }
let defense_ref : Ref[ @modes.SectorDefenseState? ] = { val: None }
let fleet_ref : Ref[ @modes.FleetStrikeState? ] = { val: None }
let drones_ref : Array[AiDroneState] = []
let killcam_journal : KillcamJournal = new_killcam_journal()
let ships_map : Map[UInt64, ShipFlightState] = Map::from_array([])
let ships_list : Array[ShipFlightState] = []
let projectiles : Array[ProjectileSlot] = new_projectile_pool()
let last_tick_ref : Ref[UInt] = { val: 0U }

///|
fn ensure_ship(entity_id : UInt64) -> ShipFlightState {
  match ships_map.get(entity_id) {
    Some(s) => s
    None => {
      let hull = hull_class_from_id((entity_id % 3UL).to_uint())
      let sys = match system_ref.val {
        Some(st) => st
        None => {
          let generated = generate_star_system(world_seed_ref.val)
          system_ref.val = Some(generated)
          generated
        }
      }
      let p0 = sys.planets[0]
      let mode = match skirmish_ref.val {
        Some(m) => m
        None => {
          let m = @modes.new_orbit_skirmish(
            Float::from_double(p0.center_x),
            Float::from_double(p0.center_y),
            Float::from_double(p0.center_z),
            p0.radius_m,
          )
          skirmish_ref.val = Some(m)
          m
        }
      }
      let spawn = @modes.select_spawn_beacon(mode, entity_id, last_tick_ref.val)
      let st = new_ship_state(
        entity_id,
        hull,
        spawn.x,
        spawn.y,
        spawn.z,
        world_seed_ref.val,
      )
      ships_map.set(entity_id, st)
      ships_list.push(st)
      st
    }
  }
}

///|
fn push_u16_le(buf : Array[Byte], v : UInt) -> Unit {
  buf.push((v & 0xFFU).to_byte())
  buf.push(((v >> 8) & 0xFFU).to_byte())
}

///|
fn push_u32_le(buf : Array[Byte], v : UInt) -> Unit {
  buf.push((v & 0xFFU).to_byte())
  buf.push(((v >> 8) & 0xFFU).to_byte())
  buf.push(((v >> 16) & 0xFFU).to_byte())
  buf.push(((v >> 24) & 0xFFU).to_byte())
}

///|
fn push_u64_le(buf : Array[Byte], v : UInt64) -> Unit {
  for i = 0; i < 8; i = i + 1 {
    buf.push(((v >> (i * 8)) & 0xFFUL).to_byte())
  }
}

///|
fn push_f32_le(buf : Array[Byte], v : Float) -> Unit {
  push_u32_le(buf, v.reinterpret_as_uint())
}

///|
fn emit_transform_cmd(buf : Array[Byte], ship : ShipFlightState) -> Unit {
  push_u16_le(buf, 0x0001U)
  push_u16_le(buf, 0U)
  push_u32_le(buf, 48U)
  push_u64_le(buf, ship.entity_id)
  push_f32_le(buf, ship.pos_x)
  push_f32_le(buf, ship.pos_y)
  push_f32_le(buf, ship.pos_z)
  push_f32_le(buf, ship.rot_x)
  push_f32_le(buf, ship.rot_y)
  push_f32_le(buf, ship.rot_z)
  push_f32_le(buf, ship.rot_w)
  push_f32_le(buf, 1.0F)
  push_f32_le(buf, 1.0F)
  push_f32_le(buf, 1.0F)
}

///|
fn emit_audio_cmd(
  buf : Array[Byte],
  entity_id : UInt64,
  tag : FixedArray[Byte],
  gain : Float,
  bus_id : UInt,
) -> Unit {
  push_u16_le(buf, 0x0004U)
  push_u16_le(buf, bus_id)
  push_u32_le(buf, 44U)
  push_u64_le(buf, entity_id)
  for i = 0; i < 32; i = i + 1 {
    buf.push(tag[i])
  }
  push_f32_le(buf, gain)
}

///|
/// Initializes Voidbreaker star system, Orbit Skirmish spawn beacons, and 8 default player ship slots.
pub fn vb_init(world_seed : UInt64) -> Unit {
  world_seed_ref.val = world_seed
  last_tick_ref.val = 0U
  ships_map.clear()
  ships_list.clear()
  let sys = generate_star_system(world_seed)
  system_ref.val = Some(sys)
  let p0 = sys.planets[0]
  skirmish_ref.val = Some(
    @modes.new_orbit_skirmish(
      Float::from_double(p0.center_x),
      Float::from_double(p0.center_y),
      Float::from_double(p0.center_z),
      p0.radius_m,
    ),
  )

  // Configure host planetary atmosphere, volumetric clouds, cockpit camera rig, and HUD node.
  @volumetrics.set_planet_atmosphere(
    @types.Vec3::{
      x: Float::from_double(p0.center_x),
      y: Float::from_double(p0.center_y),
      z: Float::from_double(p0.center_z),
    },
    p0.radius_m,
    p0.radius_m + p0.atmosphere_height_m,
    1.0F,
    0.45F,
  )
  @volumetrics.set_cloud_layer(
    @volumetrics.CloudMode::SPHERICAL_SHELL,
    1200.0F,
    3600.0F,
    0.45F,
    0.6F,
  )
  @camera.set_camera_rig(
    @camera.CameraRigMode::COCKPIT_6DOF,
    100UL,
    @types.Vec3::{ x: 0.0F, y: 0.85F, z: -0.4F },
    78.0F,
    0.2F,
  )
  let _ = @ui.upsert_hud_node(@ui.UiNodeDesc::{
    node_id: 1U,
    parent_id: None,
    direction: @ui.FlexDirection::ROW,
    size: @types.Vec2::{ x: 320.0F, y: 64.0F },
    z_order: 100,
    text: Some("SHIELD / FA ONLINE"),
    rgba_hex: 0x14B8A6FFU,
  })

    let p0 = sys.planets[0]
    if defense_ref.val is None {
      defense_ref.val = Some(@modes.new_sector_defense(
        Float::from_double(p0.center_x),
        Float::from_double(p0.center_y),
        Float::from_double(p0.center_z),
        p0.radius_m,
      ))
    }
    if fleet_ref.val is None {
      fleet_ref.val = Some(@modes.new_fleet_strike())
    }
    if drones_ref.length() == 0 {
      let spawned = spawn_drone_squadron(
        6,
        Float::from_double(p0.center_x),
        Float::from_double(p0.center_y) + p0.radius_m + 3500.0F,
        Float::from_double(p0.center_z),
      )
      for d = 0; d < spawned.length(); d = d + 1 {
        drones_ref.push(spawned[d])
      }
    }
  // Pre-seed deterministic ship entities 100..=107 for 8-player Orbit Skirmish.
  for i = 0; i < 8; i = i + 1 {
    let _ = ensure_ship(100UL + i.to_uint64())
  }
}

///|
/// Executes one deterministic `60 Hz` simulation tick for *Vane: Voidbreaker* Alpha.
pub fn vb_tick(tick_index : UInt, dt_secs : Float) -> Unit {
  last_tick_ref.val = tick_index
  let sys = match system_ref.val {
    Some(s) => s
    None => {
      vb_init(0x564F_4944_4252_4B31UL)
      system_ref.val.unwrap()
    }
  }
  let p0 = sys.planets[0]
  let cmd_buf : Array[Byte] = []

  for i = 0; i < ships_list.length(); i = i + 1 {
    let ship = ships_list[i]
    let seed_rng : Ref[UInt64] = { val: ship.prng ^ tick_index.to_uint64() }
    ship.prng = splitmix64_next(seed_rng)

    let maybe_in = @input.read_input_frame(ship.entity_id)
    let (tx, ty, tz, pitch, yaw, roll, boost, toggle_fa, fire_p, fire_m) = match maybe_in {
      Some(frame) => {
        let bits = frame.action_bits
        (
          frame.thrust_axis.x,
          frame.thrust_axis.y,
          frame.thrust_axis.z,
          frame.rotation_axis.x,
          frame.rotation_axis.y,
          frame.rotation_axis.z,
          (bits & 0x4UL) != 0UL,
          (bits & 0x10UL) != 0UL,
          (bits & 0x1UL) != 0UL || frame.triggers.x > 0.25F,
          (bits & 0x2UL) != 0UL || frame.triggers.y > 0.25F,
        )
      }
      None =>
        // Deterministic autonomous micro-maneuver when no human input frame is injected
        (0.0F, 0.0F, 0.35F, 0.0F, 0.05F, 0.02F, false, false, false, false)
    }

    let (ix, iy, iz) = step_ship_flight(
      ship,
      tx,
      ty,
      tz,
      pitch,
      yaw,
      roll,
      boost,
      toggle_fa,
      p0,
      dt_secs,
    )
    @physics.apply_impulse(ship.entity_id, @types.Vec3::{ x: ix, y: iy, z: iz })

    // Lock-on progression against nearest enemy ship within 2.5 km.
    let mut best_dist = 6250000.0F
    let mut best_id = 0UL
    for j = 0; j < ships_list.length(); j = j + 1 {
      let other = ships_list[j]
      if other.entity_id == ship.entity_id || other.hull_hp == 0U {
        continue
      }
      let dx = other.pos_x - ship.pos_x
      let dy = other.pos_y - ship.pos_y
      let dz = other.pos_z - ship.pos_z
      let d2 = dx * dx + dy * dy + dz * dz
      if d2 < best_dist {
        best_dist = d2
        best_id = other.entity_id
      }
    }
    if best_id != 0UL {
      if ship.lock_target == best_id {
        if ship.lock_progress < 60U {
          ship.lock_progress = ship.lock_progress + 1U
        }
      } else {
        ship.lock_target = best_id
        ship.lock_progress = 1U
      }
    }

    let (fired_p, fired_m) = try_fire_weapons(ship, fire_p, fire_m, projectiles)
    if fired_p {
      emit_audio_cmd(cmd_buf, ship.entity_id, audio_tag_pulse(), 0.75F, 0U)
    }
    if fired_m {
      emit_audio_cmd(cmd_buf, ship.entity_id, audio_tag_missile(), 0.9F, 0U)
    }
    record_killcam_input(
      killcam_journal,
      tick_index,
      ship.entity_id,
      tz,
      yaw,
      fire_p,
    )
    emit_transform_cmd(cmd_buf, ship)
  }

  let active_drones = step_ai_drones(
    drones_ref,
    Float::from_double(p0.center_x),
    Float::from_double(p0.center_y) + p0.radius_m + 3500.0F,
    Float::from_double(p0.center_z),
    dt_secs,
  )
  match defense_ref.val {
    Some(def) => {
      let _ = @modes.step_sector_defense(def, active_drones)
    }
    None => ()
  }

  let kills = step_projectiles(projectiles, ships_list, dt_secs)
  for k = 0; k < kills.length(); k = k + 1 {
    let (killer_id, victim_id) = kills[k]
    match ships_map.get(killer_id) {
      Some(killer) => killer.kills = killer.kills + 1U
      None => ()
    }
    match ships_map.get(victim_id) {
      Some(victim) => {
        victim.deaths = victim.deaths + 1U
        emit_audio_cmd(cmd_buf, victim_id, audio_tag_explosion(), 1.0F, 0U)
        // Respawn at Orbit Skirmish beacon.
        let spec = hull_spec(victim.hull)
        victim.hull_hp = spec.max_hull_hp
        victim.shield_hp = spec.max_shield_hp
        victim.intact_parts = part_mask_all
        let mode = skirmish_ref.val.unwrap()
        let beacon = @modes.select_spawn_beacon(mode, victim_id, tick_index)
        victim.pos_x = beacon.x
        victim.pos_y = beacon.y
        victim.pos_z = beacon.z
        victim.vel_x = 0.0F
        victim.vel_y = 0.0F
        victim.vel_z = 0.0F
      }
      None => ()
    }
  }

  match skirmish_ref.val {
    Some(m) =>
      if m.match_ticks_remaining > 0U {
        m.match_ticks_remaining = m.match_ticks_remaining - 1U
      }
    None => ()
  }

  if cmd_buf.length() > 0 {
    let _ = @world.submit_command_buffer(FixedArray::from_array(cmd_buf))
  }
}

///|
pub fn vb_save_rollback_state(entity_id : UInt64) -> FixedArray[Byte] {
  let ship = ensure_ship(entity_id)
  serialize_ship_rollback_state(world_seed_ref.val, last_tick_ref.val, ship)
}

///|
pub fn vb_load_rollback_state(
  entity_id : UInt64,
  bytes : FixedArray[Byte],
) -> Unit {
  let ship = ensure_ship(entity_id)
  let (seed, tick) = deserialize_ship_rollback_state(ship, bytes)
  if seed != 0UL {
    world_seed_ref.val = seed
  }
  last_tick_ref.val = tick
}
