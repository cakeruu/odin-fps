.PHONY: build

CLIENT_DIST := client-dist
SERVER_DIST := server-dist

build-client:
	if not exist "$(CLIENT_DIST)" mkdir "$(CLIENT_DIST)"
	powershell -NoProfile -Command "$$output = (Resolve-Path '$(CLIENT_DIST)').Path; $$assets = Get-ChildItem -Path . -Directory -Filter assets -Recurse | Where-Object { -not $$_.FullName.StartsWith($$output) } | Select-Object -First 1; New-Item -ItemType Directory -Path '$(CLIENT_DIST)/assets' -Force | Out-Null; if ($$assets) { Copy-Item -Path (Join-Path $$assets.FullName '*') -Destination '$(CLIENT_DIST)/assets' -Recurse -Force }"
	odin build ./client -out:$(CLIENT_DIST)/client.exe

build-server:
	if not exist "$(SERVER_DIST)" mkdir "$(SERVER_DIST)"
	copy /Y "libs\ws.dll" "$(SERVER_DIST)\ws.dll"
	odin build ./server -out:$(SERVER_DIST)/server.exe
