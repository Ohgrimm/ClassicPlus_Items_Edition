# 0.2.0-alpha.7-fix.11.2

**Critical loader hotfix:** Fix 11 / 11.1 exceed the Lua 5.1 limit of 60 upvalues in the Items entrypoint, causing the entire mod to fail before save validation. Split profile setup and custom item registration into a separate closure; the entrypoint has 50 Lua 5.1 upvalues. Mod ID and custom item IDs are unchanged. No gameplay or rate changes. Use a backup save from before item removal.

- Lua 5.1 compilation and 474 registry assertions passed, plus 980 additional checks. Android pending.

# 0.2.0-alpha.7-fix.11.1

- Fix 11.1 matches the integrated Complete Items module. Living Pokémon in slots 4–6 stack eligible habitat passives: Meowth/Persian outdoors, Diglett/Dugtrio caves, Paras/Parasect forests, Rattata/Raticate other dungeons, Psyduck/Golduck fishing/Surf, Ditto rare encounters. Treasure per slot +25/+10 percentage points (Ohgrimm/Viola), one common item max; fishing rescue +25/+15 pp, Surf +25/+15% (2x cap); Ditto +100/+50% rarest weight. Legacy supports preserved. Early custom item ID registration and inert reserved IDs in Original protect existing saves.
- 1454 passing synthetic assertions. Historical fixture failures also reproduce on the unchanged predecessor: test_coin_case.lua: assertion 160; test_hiker_collision.lua: collision expected false got nil. Android validation pending.

# Fix 9 — main publication

- See bilingual FIX9 notes and synthetic test report. Field controls and shared advanced menu integration. Android validation pending.

# Fix 8 Preview 1 — experimental

- Contextual Bag and passives (Items), DexNav PT-BR, field item/menu shortcuts, map controls, two-way MOVESET/MOVE7, new-game avatar selection and configurable NG+ (Exploration). Complete integrates both; Battle stays at Fix 7 Preview 1.
- See FIX8_EN.md / FIX8_PT-BR.md. Android validation pending.

# Hotfix 5 — 0.2.0-alpha.7-fix.5 (experimental)

- Correções de interface, atalhos, Bag e novos passivos configuráveis nas edições correspondentes.
- UI, contextual shortcuts, inventory fixes and configurable party support in the corresponding modules.
- [PT-BR](HOTFIX5_PT-BR.md) / [EN](HOTFIX5_EN.md)
- 35/35 synthetic suites passed; Android pending.

# Items 0.2.0-alpha.7 — experimental

Corresponds to Complete Beta 15. Carries Beta 14; optional existing LUCKY_EGG in first 6 slots grants x1.5 XP, never double-stacks with EXP.ALL Lucky Boost. No new Lucky Egg item ID (absent in native Gen 1); existing EXP.ALL x1.5 default retained. All earlier CP features carried forward.

Standalone only. Do not install alongside Complete. Back up saves. Android pending.

# Changelog — Items

## 0.2.0-alpha.4 (experimental)

- Escape Rope e Dig compartilham uma regra ampliada para dungeons e interiores: Rocket Hideout, Silph Co., Pokémon Mansion, Pokémon Tower, Seafoam Islands, Power Plant, Victory Road, Diglett’s Cave, Mt. Moon, Rock Tunnel, Cerulean Cave, Viridian Forest, S.S. Anne, além de prédios de cidades (inclusive Saffron). Todos os pisos/subsolos dos grupos suportados. Retorno nativo ao último Centro Pokémon, sem consumir a corda; Dig ainda exige o golpe aprendido. Outdoor comum, Safari e salas da Liga não recebem novas permissões; Teleport mantém a política anterior (dungeons e outdoor nativo).
- Dark Caves (padrão ligado): identifica as famílias de cavernas e tilesets cavern/cave e variantes de montanha interiores, incluindo mapas adicionais por identificador. Flash ilumina conforme as regras nativas, inclusive entre andares; fora de uma caverna escura, a iluminação volta a ser normal. Valida a aplicação imediata ao carregar um save dentro de uma caverna recém-incluída.
- Running Shoes já não tinha restrição de mapa; validado explicitamente em casas, Centros Pokémon, prédios, cavernas e rotas, conservando 1x/1,5x/2x e preservando movimentos forçados e transporte.

Os testes usam fixtures sintéticas da API; ainda falta validar a renderização e as saídas em jogo no Android. Não foi adicionada lógica para desviar de sessões especiais ou cutscenes, nem para alterar permissões da Liga/Safari.

## 0.2.0-alpha.3

- Bag passives (physical slots 1–6): Poké Balls boost the effective species catch-rate factor: 10/20/30/40/50% (Poké/Great/Ultra/Safari/Master), strongest only, not per unit or stack; combines with Poké Doll and caps catch rate at 255. It is not an additive final capture-probability bonus.
- Fishing Rods: strongest carried passive rescues 33/66/100% of otherwise failed bites in nonempty native fishing pools. Other encounter filters still apply; Old Rod's normal guaranteed bite is preserved.
- Nugget doubles trainer money and slot-machine coin payouts per physical stack in the first six, multiplying with Coin Case; native wallet and coin caps remain. No bonus on sales, refunds, existing balances or arbitrary script bonuses.
- Poké Flute no longer attracts owned Pokémon; it wakes the player's active sleeping Pokémon before its action/recharge check, without waking the opponent. Manual native Flute use remains unchanged.
- Poké Doll becomes a one-time mother gift after Dex and Town Map, key item, reusable on native wild escape, not sold or tossed. Old-save quantities are not destroyed; the new gift only supplies one.
- Running Shoes walking, Bicycle and Surf have independent 1x, 1.5x, 2x speed settings (1.5x default), rounded to native movement frames; ledges, slopes and scripted movement retain native timing.
- Native dark-map list extended to cavern/mountain-interior maps. Dark caves setting requires restart. Escape Rope/Dig/Teleport can use the native last-heal-point return in the named dungeon families (MT Moon, Rock Tunnel, Seafoam, Victory Road, Cerulean and Diglett caves, forest, tower, hideout, Silph, Power Plant, mansion and ship). Native outdoor Teleport preserved; Safari Zone and story-only League rooms are not newly unlocked.
- Rope Hiker prefers the tile one square north of the prior location, with walkable unoccupied fallback.


## 0.2.0-alpha.2-fix.5
- First six physical Bag slots are passive. Party affinity remains separate (three party leads).
- Native EXP.ALL in slots 1–6 grants full unsplit base EXP to every non-fainted party member, with optional 1.5x Lucky Boost default ON. Native traded EXP bonus retained, Stat Exp is divided across eligible recipients. Outside slots 1–6, only participants receive normal EXP. Setting FULL SHARE OFF restores native EXP.ALL behavior; Lucky Boost OFF retains full share.
- No second EXP item or external share mod required. Disable other EXP/capture EXP mods. Only awards actually produced by native battle flow are modified.

Prior releases remain unchanged.
