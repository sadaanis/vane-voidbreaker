test "star_system_and_height_eval_deterministic" {
  let sys1 = @src.generate_star_system(0x564F_4944_4252_4B31UL)
  let sys2 = @src.generate_star_system(0x564F_4944_4252_4B31UL)
  assert_eq(sys1.planets.length(), sys2.planets.length())
  assert_true(sys1.planets.length() >= 3 && sys1.planets.length() <= 4)
  assert_true(sys1.landmarks.length() == 24)
  let h1 = @src.eval_planet_height_m(sys1.planets[0], 0.0F, 1.0F, 0.0F)
  let h2 = @src.eval_planet_height_m(sys2.planets[0], 0.0F, 1.0F, 0.0F)
  assert_eq(h1.reinterpret_as_uint(), h2.reinterpret_as_uint())
}

test "rollback_payload_strictly_under_256_bytes_and_roundtrips" {
  let ship = @src.new_ship_state(
    100UL,
    @src.HullClass::ViperInterceptor,
    120.5F,
    -45.25F,
    980.0F,
    0xDEAD_BEEFUL,
  )
  ship.flight_assist = false
  ship.intact_parts = @src.part_mask_all & (@src.part_bit_left_wing ^ 0xFFFFU)
  ship.kills = 3U
  ship.deaths = 1U

  let bytes = @src.serialize_ship_rollback_state(
    0x1234_5678_9ABC_DEF0UL,
    420U,
    ship,
  )
  assert_true(bytes.length() <= @src.MAX_SHIP_ROLLBACK_BYTES)
  assert_eq(bytes.length(), @src.SHIP_ROLLBACK_BYTES)

  let restored = @src.new_ship_state(
    100UL,
    @src.HullClass::ViperInterceptor,
    0.0F,
    0.0F,
    0.0F,
    0UL,
  )
  let (seed, tick) = @src.deserialize_ship_rollback_state(restored, bytes)
  assert_eq(seed, 0x1234_5678_9ABC_DEF0UL)
  assert_eq(tick, 420U)
  assert_eq(restored.flight_assist, false)
  assert_eq(restored.intact_parts, ship.intact_parts)
  assert_eq(restored.kills, 3U)
  assert_eq(restored.deaths, 1U)
  assert_eq(
    restored.pos_x.reinterpret_as_uint(),
    ship.pos_x.reinterpret_as_uint(),
  )
}

test "wing_shear_induces_asymmetric_spin_under_thrust" {
  let sys = @src.generate_star_system(42UL)
  let ship = @src.new_ship_state(
    101UL,
    @src.HullClass::KestrelStriker,
    0.0F,
    50000.0F,
    0.0F,
    42UL,
  )
  // Shear off left wing
  let _ = @src.apply_damage_to_ship(ship, 200U, -1.5F)
  assert_eq(ship.intact_parts & @src.part_bit_left_wing, 0U)
  for _i = 0; _i < 15; _i = _i + 1 {
    let _ = @src.step_ship_flight(
      ship,
      0.0F,
      0.0F,
      1.0F,
      0.0F,
      0.0F,
      0.0F,
      false,
      false,
      sys.planets[0],
      1.0F / 60.0F,
    )
  }
  // Asymmetric yaw and roll must be non-zero when left wing is sheared off!
  assert_true(ship.ang_y < -0.05F)
  assert_true(ship.ang_z > 0.05F)
}

test "phase20_modes_ai_drones_salvage_upgrades_and_killcam_journal" {
  // 1. Sector Defense co-op wave advancement
  let sd = @modes.new_sector_defense(0.0F, 0.0F, 0.0F, 12000.0F)
  assert_eq(@modes.target_drones_for_wave(1U), 6)
  for _t = 0; _t < 125; _t = _t + 1 {
    let _ = @modes.step_sector_defense(sd, 0)
  }
  assert_eq(sd.wave_index, 2U)

  // 2. Fleet Strike capital subsystem cascade (reactor protected until shields down)
  let fs = @modes.new_fleet_strike()
  @modes.strike_capital_subsystem(fs, @modes.FleetTeam::Syndicate, 2, 500)
  assert_eq(fs.syndicate.reactor_hp, 2000)
  @modes.strike_capital_subsystem(fs, @modes.FleetTeam::Syndicate, 0, 1500)
  assert_eq(fs.syndicate.shield_gen_hp, 0)
  @modes.strike_capital_subsystem(fs, @modes.FleetTeam::Syndicate, 2, 2000)
  assert_true(fs.winner is Some(@modes.FleetTeam::Vanguard))

  // 3. Deterministic AI drones boids + lead pursuit
  let d1 = @src.spawn_drone_squadron(6, 0.0F, 16000.0F, 0.0F)
  let d2 = @src.spawn_drone_squadron(6, 0.0F, 16000.0F, 0.0F)
  let a1 = @src.step_ai_drones(d1, 200.0F, 16000.0F, 100.0F, 1.0F / 60.0F)
  let a2 = @src.step_ai_drones(d2, 200.0F, 16000.0F, 100.0F, 1.0F / 60.0F)
  assert_eq(a1, 6)
  assert_eq(a2, 6)
  assert_eq(d1[0].px.reinterpret_as_uint(), d2[0].px.reinterpret_as_uint())

  // 4. Salvage upgrade economy
  let up = @src.new_ship_upgrades()
  @src.add_salvage_scrap(up, 120U)
  assert_true(@src.try_purchase_upgrade(up, 2))
  assert_eq(up.thruster_tier, 1U)
  assert_true(@src.thruster_multiplier(up) > 1.10F)

  // 5. Kill-cam ring buffer & spectator switching
  let jc = @src.new_killcam_journal()
  for tick = 0U; tick < 400U; tick = tick + 1U {
    @src.record_killcam_input(jc, tick, 100UL, 1.0F, 0.0F, tick % 2U == 0U)
  }
  assert_eq(jc.count, @src.KILLCAM_RING_FRAMES)
  let t1 = @src.cycle_spectator_target(jc, [100UL, 101UL, 102UL])
  let t2 = @src.cycle_spectator_target(jc, [100UL, 101UL, 102UL])
  assert_eq(t1, 100UL)
  assert_eq(t2, 101UL)
}
