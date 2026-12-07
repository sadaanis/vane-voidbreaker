# Modding *Vane: Voidbreaker*

*Vane: Voidbreaker* (`MIT / Apache-2.0`) compiles pure MoonBit (`src/*.mbt`, `src/modes/*.mbt`) to the deterministic `vane:game@0.1.0` WebAssembly Component Model ABI.

## 1. Repository & Toolchain Prerequisites
- Install MoonBit (`moon`), `wasm-tools`, and `cargo` (for manifest Ed25519 signing).
- Open `Vane/voidbreaker/` or edit directly inside **Vane VANTAGE** Studio (`Ctrl+F5` Multiplayer Lab, `< 500 ms` Wasm hot-reload).

## 2. Creating Custom Modes, Hulls, or WESL Shaders
1. Add a new hull in `src/hulls.mbt` or game mode in `src/modes/`. Keep rollback payloads strictly `<= 256 bytes/entity` (see `src/rollback_state.mbt`).
2. Add custom `.wesl` / `.wgsl` shaders under `shaders/`. Every shader must pass headless `vane-shader-guard` (zero unbounded loops or side effects).
3. Run deterministic simulation tests:
   ```bash
   moon test
   ```

## 3. Building & Publishing `.vanepkg` to `https://vane.sadaani.com/market`
```bash
moon build --target wasm --release
wasm-tools component embed ../sdk/wit --world guest-module \
  _build/wasm/release/build/gen/gen.wasm \
  | wasm-tools component new -o dist/voidbreaker_client.wasm
cp dist/voidbreaker_client.wasm dist/voidbreaker_server.wasm
```
Sign `vane-world.manifest.json` with your Ed25519 publisher key and submit via **Publish Wizard** in Vane VANTAGE or `POST https://vane.sadaani.com/api/v1/market/publish`.
