.PHONY: verify static campaign-data lua-campaign web-ui godot-test godot-coverage godot-sanity godot-precommit hooks

verify: static lua-campaign web-ui

static:
	python3 tests/static_checks.py

campaign-data:
	python3 scripts/refresh_campaign_data.py --verify

lua-campaign:
	@if command -v luajit >/dev/null 2>&1; then LUA=luajit; \
	elif command -v lua >/dev/null 2>&1; then LUA=lua; \
	else echo "SKIP lua campaign tests (no lua/luajit)"; exit 0; fi; \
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

COVERAGE_BASE ?= aafcaaf

godot-test:
	python3 godot/tools/run_gut.py

godot-sanity:
	python3 godot/tools/check_duplication.py
	python3 godot/tools/check_godot_sanity.py

godot-precommit:
	python3 godot/tools/check_duplication.py --staged
	python3 godot/tools/check_godot_sanity.py

hooks:
	git config core.hooksPath .githooks
	@echo "Git hooks enabled: pre-commit (duplicates + sanity) and pre-push (GUT + coverage)"

godot-coverage: godot-test
	python3 godot/tools/check_changed_coverage.py --base $(COVERAGE_BASE)
