--!nocheck
-- Lanceur de tests Lune : lune run tests/run (depuis la racine du dépôt).
-- Chaque tests/**/*.spec.luau renvoie une table { [nom] = function() ... end }.

local fs = require("@lune/fs")
local process = require("@lune/process")

local ROOT = "tests"
local SUFFIX = ".spec.luau"
local EXT = ".luau"

-- Parcourt récursivement et renvoie les chemins relatifs à ROOT, sans extension.
local function discover(dir: string, prefix: string, out: { string })
	local entries = fs.readDir(dir)
	table.sort(entries)
	for _, name in entries do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			discover(path, prefix .. name .. "/", out)
		elseif #name >= #SUFFIX and string.sub(name, -#SUFFIX) == SUFFIX then
			table.insert(out, prefix .. string.sub(name, 1, #name - #EXT))
		end
	end
end

local specs: { string } = {}
discover(ROOT, "", specs)

local passed, failed = 0, 0

for _, spec in specs do
	print("# " .. spec)
	local loaded, suite = pcall(require, "./" .. spec)
	if not loaded then
		failed += 1
		print("✗ (chargement) " .. spec .. ": " .. tostring(suite))
		continue
	end

	if type(suite) ~= "table" then
		failed += 1
		print("✗ (format) " .. spec .. ": le spec doit renvoyer une table")
		continue
	end

	local names = {}
	for name in suite do
		table.insert(names, name)
	end
	table.sort(names)

	for _, name in names do
		local ok, err = pcall(suite[name])
		if ok then
			passed += 1
			print("✓ " .. name)
		else
			failed += 1
			print("✗ " .. name .. ": " .. tostring(err))
		end
	end
end

print(string.format("%d passed, %d failed", passed, failed))
if passed + failed == 0 then
	print("Aucun test découvert : échec")
	process.exit(1)
end
if failed > 0 then
	process.exit(1)
end
