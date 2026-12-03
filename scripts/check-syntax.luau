--!nocheck
-- Vérifie la syntaxe de tous les .luau de src/ (compilation Luau, sans exécution).
-- Usage : lune run scripts/check-syntax (depuis la racine du dépôt).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ROOT = "src"

local function walk(dir: string, out: { string })
	local entries = fs.readDir(dir)
	table.sort(entries)
	for _, name in entries do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			walk(path, out)
		elseif string.sub(name, -5) == ".luau" then
			table.insert(out, path)
		end
	end
end

local files: { string } = {}
walk(ROOT, files)

local failures = 0
for _, path in files do
	local ok, err = pcall(luau.compile, fs.readFile(path))
	if ok then
		print("✓ " .. path)
	else
		failures += 1
		print("✗ " .. path .. " : " .. tostring(err))
	end
end

print(string.format("%d fichier(s), %d erreur(s)", #files, failures))
if failures > 0 then
	process.exit(1)
end
