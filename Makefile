.PHONY: verify godot-test godot-campaign-sim godot-coverage godot-sanity godot-precommit hooks export release

verify:
	python3 godot/tools/checks/run_checks.py --tests

godot-test:
	python3 godot/tools/checks/run_gut.py

godot-campaign-sim:
	@BIN="$${GODOT_BIN:-}"; \
	if [ -z "$$BIN" ]; then for f in godot/tools/Godot*_console.exe; do if [ -x "$$f" ]; then BIN="$$f"; break; fi; done; fi; \
	if [ -z "$$BIN" ]; then BIN=$$(command -v godot || command -v godot4 || true); fi; \
	if [ -z "$$BIN" ]; then echo "Set GODOT_BIN to the Godot binary"; exit 1; fi; \
	"$$BIN" --headless --path godot -s res://tests/simulations/campaign_sim.gd -- $(ARGS)

godot-sanity:
	python3 godot/tools/checks/run_checks.py

godot-precommit:
	python3 godot/tools/checks/run_checks.py --staged --tests

export:
	sh godot/tools/release/export_builds.sh

release:
	python3 godot/tools/release/package_release.py

hooks:
	git config core.hooksPath .githooks
	@echo "Git hooks enabled: pre-commit (staged checks + GUT + 80% coverage) and pre-push (full checks + 80% coverage)"

godot-coverage: godot-test
	python3 godot/tools/checks/check_changed_coverage.py
