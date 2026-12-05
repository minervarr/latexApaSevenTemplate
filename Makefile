.PHONY: status ready check-roadmap

# Roadmap board (owned by the roadmap; P0-01 adds build/test/lint/clean/examples below)
status:
	@python3 scripts/roadmap_status.py

ready:
	@python3 scripts/roadmap_status.py --ready

check-roadmap:
	@python3 scripts/roadmap_status.py --check
