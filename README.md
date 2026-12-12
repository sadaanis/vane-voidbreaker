<p align="center">
  <img src="https://raw.githubusercontent.com/sadaanis/Vane/main/docs/assets/banner.png" alt="Vane: Voidbreaker" width="100%">
</p>

<p align="center">
  <a href="https://vane.sadaani.com"><img alt="Website" src="https://img.shields.io/badge/play-vane.sadaani.com-2DD4BF?style=for-the-badge&labelColor=0B0F14"></a>
  <img alt="MoonBit" src="https://img.shields.io/badge/MoonBit-3B82F6?style=flat-square">
  <img alt="Rust" src="https://img.shields.io/badge/engine-Rust_+_Bevy-000000?style=flat-square&logo=rust&logoColor=white">
  <img alt="WebAssembly" src="https://img.shields.io/badge/WebAssembly-654FF0?style=flat-square&logo=webassembly&logoColor=white">
  <img alt="License" src="https://img.shields.io/badge/MIT_or_Apache--2.0-22C55E?style=flat-square">
</p>

# Vane: Voidbreaker

An open-source space sandbox and dogfighter built on [Vane](https://github.com/sadaanis/Vane). Fly between stars, dive through cloud decks and land on planets, with no loading screens.

<p align="center">
  <img src="https://raw.githubusercontent.com/sadaanis/Vane/main/docs/assets/voidbreaker-flight.jpg" alt="Flying past a planet in Voidbreaker" width="90%">
</p>

## Highlights

- 🌌 **Endless procedural space**: star systems from a 64-bit seed, with planets, gas giants and asteroid belts.
- 🪐 **Seamless planets**: a distant world is a cheap globe; get close and it becomes real, high-resolution terrain you can fly into.
- 🛩️ **6-DoF flight**: Flight Assist on or off (full Newtonian drift), twin cannons and a lock-on target system.
- 🔧 **Breakable ships**: hulls are built from physical parts joined by constraints, so wings can shear off.
- 🌐 **Online**: deterministic 60 Hz rollback netcode and a compact 256-byte per-ship state.
- 🧩 **Moddable**: gameplay is MoonBit on Vane's public API. See [`MODDING.md`](MODDING.md).

## Run it

Build the Vane client, then launch the game:

```bash
git clone https://github.com/sadaanis/Vane.git && cd Vane
cargo build --release --bin vane-client-linux
./target/release/vane-client-linux --voidbreaker
```

Press **H** in game for the controls and **Tab** for the star map.

## Credits

Starfighter by **JazOone** and raider by **Jungle Jim**, both CC-BY-4.0. See [`ATTRIBUTIONS.md`](ATTRIBUTIONS.md).

Dual-licensed under MIT (`LICENSE-MIT`) or Apache-2.0 (`LICENSE-APACHE`).
