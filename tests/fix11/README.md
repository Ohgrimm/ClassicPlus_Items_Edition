Run texlua tests/fix11/test_support.lua main.lua and texlua tests/fix11/test_item_registry.lua main.lua items; test_rocket_merchant.lua also passed. Historical Coin Case/Hiker fixtures fail identically on Fix 9.

**Mandatory Lua 5.1 gate:** from repo root run `lua5.1 tests/fix11/test_lua51_boot.lua main.lua items` before building release ZIPs. Do not substitute newer Lua.
