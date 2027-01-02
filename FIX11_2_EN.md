# Items 0.2.0-alpha.7-fix.11.2

**Critical loader hotfix:** Fix 11 / 11.1 exceed the Lua 5.1 limit of 60 upvalues in the Items entrypoint, causing the entire mod to fail before save validation. Split profile setup and custom item registration into a separate closure; the entrypoint has 50 Lua 5.1 upvalues. Mod ID and custom item IDs are unchanged. No gameplay or rate changes. Use a backup save from before item removal.

Lua 5.1 compilation and 474 registry assertions passed on a synthetic host. 980 additional synthetic assertions passed. Android validation pending. Items already deleted from a saved campaign cannot be reconstructed automatically.
