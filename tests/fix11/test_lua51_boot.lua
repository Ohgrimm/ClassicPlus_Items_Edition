-- Run from repository root with lua5.1 tests/fix11/test_lua51_boot.lua main.lua items .
assert(_VERSION=="Lua 5.1","Run this gate in Lua 5.1, not a newer runtime")
assert(loadfile(arg[1] or "main.lua"))
assert(loadfile("options.lua"))
dofile("tests/fix11/test_item_registry.lua")
