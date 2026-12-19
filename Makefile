.PHONY: verify static campaign-data lua-campaign web-ui godot-test godot-campaign-sim godot-coverage godot-sanity godot-precommit hooks

verify: static lua-campaign web-ui

static:
	python3 archive/legacy_lua/tests/static_checks.py

campaign-data:
	python3 archive/legacy_lua/scripts/refresh_campaign_data.py --verify

lua-campaign:
	@if command -v luajit >/dev/null 2>&1; then LUA=luajit; \
	elif command -v lua >/dev/null 2>&1; then LUA=lua; \
	else echo "SKIP lua campaign tests (no lua/luajit)"; exit 0; fi; \
	cd archive/legacy_lua && \
	$$LUA tests/campaign_test.lua && $$LUA tests/campaign_balance_diag.lua && \
	$$LUA tests/level_w1_test.lua && $$LUA tests/campaign_service_test.lua && \
	$$LUA tests/campaign_battle_test.lua && $$LUA tests/campaign_client_test.lua && \
	$$LUA tests/campaign_ui_test.lua && $$LUA tests/integration_test.lua && \
	$$LUA tests/guide_battle_test.lua && $$LUA tests/battle_stall_test.lua && \
	$$LUA tests/home_battle_button_test.lua && $$LUA tests/web_bridge_test.lua

web-ui:
	@if command -v node >/dev/null 2>&1; then \
		node --test web/tests/lua_list.test.mjs web/tests/ui.test.mjs && \
		(cd web && node tests/bridge_recruit.mjs && node tests/dist_boot.mjs); \
	else echo "SKIP web UI tests (no node)"; fi

godot-test:
	python3 godot/tools/run_gut.py

godot-campaign-sim:
	@BIN="$${GODOT_BIN:-}"; \
	if [ -z "$$BIN" ]; then for f in godot/tools/Godot*_console.exe; do if [ -x "$$f" ]; then BIN="$$f"; break; fi; done; fi; \
	if [ -z "$$BIN" ]; then BIN=$$(command -v godot || command -v godot4 || true); fi; \
	if [ -z "$$BIN" ]; then echo "Set GODOT_BIN to the Godot binary"; exit 1; fi; \
	"$$BIN" --headless --path godot -s res://tests/campaign_sim.gd -- $(ARGS)

godot-sanity:
	python3 godot/tools/run_checks.py

godot-precommit:
	python3 godot/tools/run_checks.py --staged

hooks:
	git config core.hooksPath .githooks
	@echo "Git hooks enabled: pre-commit (duplicates + sanity) and pre-push (full checks)"

godot-coverage: godot-test
	python3 godot/tools/check_changed_coverage.py
