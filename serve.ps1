Set-Location -LiteralPath $PSScriptRoot
Write-Host "Hitbox expander served at http://127.0.0.1:8080/loadstring/hitbox-expander.lua"
python -m http.server 8080
