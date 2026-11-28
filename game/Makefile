GODOT ?= /home/user/tools/godot/godot
XVFB := xvfb-run -a --server-args="-screen 0 1280x720x24"
SCENE ?= res://scenes/game/game.tscn

.PHONY: import test run shots demo export-web export-windows export-linux serve

import:
	$(GODOT) --headless --path . --import

test:
	$(GODOT) --headless --path . res://tests/test_3d.tscn

run:
	$(XVFB) $(GODOT) --path . $(SCENE) --rendering-driver opengl3

# 截图：make shots SCENE=game OUT=/tmp/x.png
shots:
	$(XVFB) $(GODOT) --path . res://tests/shots.tscn -- $(MODE) $(OUT)

demo:
	$(XVFB) $(GODOT) --path . res://scenes/game/game.tscn --rendering-driver opengl3 \
		--write-movie /tmp/city.avi --fixed-fps 30 --quit-after 480 -- --demo

export-web:
	mkdir -p build/web
	$(GODOT) --headless --path . --export-release "Web" build/web/index.html

deploy-web: export-web
	python3 tools/deploy_pages.py --dir build/web --version v$$(date +%Y.%m.%d-%H%M)

export-windows:
	mkdir -p build/windows
	$(GODOT) --headless --path . --export-release "Windows Desktop" build/windows/CityLife.exe

export-linux:
	mkdir -p build/linux
	$(GODOT) --headless --path . --export-release "Linux" build/linux/CityLife.x86_64

serve:
	cd build/web && python3 -m http.server 8000
