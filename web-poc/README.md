# web-poc — browser feasibility spike

Proves the real Monster Battle Lua engine runs unmodified in WebAssembly
(via wasmoon). If it runs in Node's WASM, it runs in a browser's WASM.

## Run
    # from the repo root: writes fixtures under archive/legacy_lua/
    python3 archive/legacy_lua/scripts/setup_test_env.py
    cd web-poc
    npm install wasmoon
    node prove_engine.mjs

Expected: prints `nodes=19`, `cards_loaded=1595`, `OK engine booted in WASM`.

See ../archive/legacy_lua/docs/BROWSER_VERSION_RESEARCH.md for the architecture this validates.
