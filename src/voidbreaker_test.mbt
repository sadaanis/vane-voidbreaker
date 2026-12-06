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
