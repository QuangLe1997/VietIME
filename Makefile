APP     := build/VietIME.app
DEST    := $(HOME)/Library/Input Methods
SOURCES := $(wildcard Sources/*.swift)

.PHONY: build test install uninstall clean release

build: $(APP)

$(APP): $(SOURCES) Resources/Info.plist scripts/make-icon.swift scripts/make-appicon.swift
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	swiftc -O -target arm64-apple-macos12 $(SOURCES) -o build/VietIME-arm64
	swiftc -O -target x86_64-apple-macos12 $(SOURCES) -o build/VietIME-x86_64
	lipo -create build/VietIME-arm64 build/VietIME-x86_64 -output $(APP)/Contents/MacOS/VietIME
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	swift scripts/make-icon.swift $(APP)/Contents/Resources/icon.tiff
	swift scripts/make-appicon.swift ime $(APP)/Contents/Resources/AppIcon.icns
	codesign --force --sign - $(APP)

test:
	mkdir -p build
	swiftc Sources/VietEngine.swift Sources/EnglishWords.swift Tests/main.swift -o build/tests
	./build/tests
	swiftc Sources/VietEngine.swift Sources/EnglishWords.swift Sources/AppState.swift Sources/InputController.swift Tests/Controller/main.swift -o build/ctltests
	./build/ctltests

install: build
	-pkill -x VietIME
	rm -rf "$(DEST)/VietIME.app"
	mkdir -p "$(DEST)"
	cp -R $(APP) "$(DEST)/"
	"$(DEST)/VietIME.app/Contents/MacOS/VietIME" --register
	@echo ""
	@echo "Xong. Vào System Settings → Keyboard → Input Sources → Edit… → + → Vietnamese → VietIME."
	@echo "Lần đầu nếu chưa thấy thì đăng xuất/đăng nhập lại."

uninstall:
	-pkill -x VietIME
	rm -rf "$(DEST)/VietIME.app"

# build/VietIME.zip để đính vào GitHub Release (install.sh tải file này).
release: test build
	ditto -c -k --keepParent $(APP) build/VietIME-new.zip
	mv -f build/VietIME-new.zip build/VietIME.zip
	@echo "build/VietIME.zip — phiên bản $$($(APP)/Contents/MacOS/VietIME --version)"

clean:
	rm -rf build
