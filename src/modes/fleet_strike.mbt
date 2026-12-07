///|
/// Fleet Strike (Team-vs-Team): Two opposing fleets (Vanguard vs Syndicate) assault each other's
/// Capital Ship subsystems (`Shields`, `Bridge`, `Reactor`) while managing respawn tickets.

pub(all) enum FleetTeam {
  Vanguard
  Syndicate
}

///|
pub(all) struct CapitalShipSubsystems {
  mut shield_gen_hp : Int
  mut bridge_hp : Int
  mut reactor_hp : Int
  mut tickets : Int
}

///|
pub(all) struct FleetStrikeState {
  vanguard : CapitalShipSubsystems
  syndicate : CapitalShipSubsystems
  mut winner : FleetTeam?
}

///|
pub fn new_fleet_strike() -> FleetStrikeState {
  FleetStrikeState::{
    vanguard: CapitalShipSubsystems::{
      shield_gen_hp: 1500,
      bridge_hp: 1000,
      reactor_hp: 2000,
      tickets: 30,
    },
    syndicate: CapitalShipSubsystems::{
      shield_gen_hp: 1500,
      bridge_hp: 1000,
      reactor_hp: 2000,
      tickets: 30,
    },
    winner: None,
  }
}

///|
/// Applies subsystem strike damage to `target_team` (reactor vulnerable once shields fall).
pub fn strike_capital_subsystem(
  state : FleetStrikeState,
  target_team : FleetTeam,
  subsystem_kind : Int,
  damage : Int,
) -> Unit {
  if state.winner is Some(_) || damage <= 0 {
    return
  }
  let cap = match target_team {
    FleetTeam::Vanguard => state.vanguard
    FleetTeam::Syndicate => state.syndicate
  }
  if subsystem_kind == 0 {
    cap.shield_gen_hp = if cap.shield_gen_hp > damage {
      cap.shield_gen_hp - damage
    } else {
      0
    }
  } else if subsystem_kind == 1 {
    cap.bridge_hp = if cap.bridge_hp > damage { cap.bridge_hp - damage } else { 0 }
  } else if cap.shield_gen_hp == 0 {
    cap.reactor_hp = if cap.reactor_hp > damage { cap.reactor_hp - damage } else { 0 }
  }

  if cap.reactor_hp == 0 {
    state.winner = Some(match target_team {
      FleetTeam::Vanguard => FleetTeam::Syndicate
      FleetTeam::Syndicate => FleetTeam::Vanguard
    })
  }
}

///|
pub fn consume_fleet_ticket(state : FleetStrikeState, team : FleetTeam) -> Unit {
  if state.winner is Some(_) {
    return
  }
  let cap = match team {
    FleetTeam::Vanguard => state.vanguard
    FleetTeam::Syndicate => state.syndicate
  }
  cap.tickets = if cap.tickets > 0 { cap.tickets - 1 } else { 0 }
  if cap.tickets == 0 {
    state.winner = Some(match team {
      FleetTeam::Vanguard => FleetTeam::Syndicate
      FleetTeam::Syndicate => FleetTeam::Vanguard
    })
  }
}
