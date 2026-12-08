APP     := build/VietVoice.app
DEST    := $(HOME)/Applications
SUPPORT := $(HOME)/Library/Application Support/VietVoice

.PHONY: build venv install uninstall

build:
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	swiftc -O VietVoice.swift -o $(APP)/Contents/MacOS/VietVoice
	cp Info.plist $(APP)/Contents/Info.plist
	cp worker.py $(APP)/Contents/Resources/
	swift ../scripts/make-appicon.swift voice $(APP)/Contents/Resources/AppIcon.icns
	codesign --force --sign - $(APP)

# Cần uv và chip Apple. Model Whisper (~1,6 GB) phải có sẵn trong cache Hugging Face.
venv:
	mkdir -p "$(SUPPORT)"
	test -x "$(SUPPORT)/venv/bin/python" || uv venv "$(SUPPORT)/venv"
	uv pip install --python "$(SUPPORT)/venv/bin/python" mlx-whisper==0.4.3
	test -f "$(SUPPORT)/terms.txt" || cp terms.txt "$(SUPPORT)/terms.txt"

install: build venv
	-pkill -x VietVoice
	mkdir -p "$(DEST)"
	rm -rf "$(DEST)/VietVoice.app"
	cp -R $(APP) "$(DEST)/"

uninstall:
	-pkill -x VietVoice
	rm -rf "$(DEST)/VietVoice.app" "$(SUPPORT)"
