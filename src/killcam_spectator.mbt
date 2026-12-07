///|
/// Lockstep-lite 6-second (`360`-frame @ `60 Hz`) deterministic input journal ring buffer for
/// instant Kill-Cam replays & free-orbit Spectator switching.

pub const KILLCAM_RING_FRAMES : Int = 360

///|
pub(all) struct JournalInputEntry {
  tick_index : UInt
  entity_id : UInt64
  thrust_z : Float
  yaw : Float
  fire_primary : Bool
}

///|
pub(all) struct KillcamJournal {
  entries : FixedArray[JournalInputEntry]
  mut cursor : Int
  mut count : Int
  mut spectator_target_entity : UInt64
}

///|
pub fn new_killcam_journal() -> KillcamJournal {
  let empty = JournalInputEntry::{
    tick_index: 0U,
    entity_id: 0UL,
    thrust_z: 0.0F,
    yaw: 0.0F,
    fire_primary: false,
  }
  KillcamJournal::{
    entries: FixedArray::make(KILLCAM_RING_FRAMES, empty),
    cursor: 0,
    count: 0,
    spectator_target_entity: 0UL,
  }
}

///|
pub fn record_killcam_input(
  journal : KillcamJournal,
  tick_index : UInt,
  entity_id : UInt64,
  thrust_z : Float,
  yaw : Float,
  fire_primary : Bool,
) -> Unit {
  journal.entries[journal.cursor] = JournalInputEntry::{
    tick_index,
    entity_id,
    thrust_z,
    yaw,
    fire_primary,
  }
  journal.cursor = (journal.cursor + 1) % KILLCAM_RING_FRAMES
  if journal.count < KILLCAM_RING_FRAMES {
    journal.count = journal.count + 1
  }
}

///|
pub fn cycle_spectator_target(
  journal : KillcamJournal,
  candidates : Array[UInt64],
) -> UInt64 {
  if candidates.length() == 0 {
    journal.spectator_target_entity = 0UL
    return 0UL
  }
  for i = 0; i < candidates.length(); i = i + 1 {
    if candidates[i] == journal.spectator_target_entity {
      let next_idx = (i + 1) % candidates.length()
      journal.spectator_target_entity = candidates[next_idx]
      return journal.spectator_target_entity
    }
  }
  journal.spectator_target_entity = candidates[0]
  journal.spectator_target_entity
}
