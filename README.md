# Classic Plus — Items Edition

**Nightly / experimental prerelease — v0.2.0-alpha.7-fix.2**

[Download Android mod ZIP](dist/ClassicPlus_Items_Edition_v0.2.0-alpha.7-fix.2.zip) · [Nightly notes](NIGHTLY.md)

Android validation pending; 28 adapted synthetic test suites passed on combined project. Backup save. Install Complete OR individual modules, never both. No base ROM included. 

---

## Prior documentation (historical)

# Classic Plus — Items Edition

**Alpha 2 Fix 4 · v0.2.0-alpha.2-fix.4 · Public testing preview / Versão de testes**

Independent, optional Classic Plus add-on for Gen1recomp (native API 3), targeting
American Red, Blue and Yellow. Interface reference: v0.4.17. Actual Android
validation of this exact build is still pending.

## Download

[Download the installable ZIP](dist/ClassicPlus_Items_Edition_v0.2.0-alpha.2-fix.4.zip) · [Releases](https://github.com/Ohgrimm/ClassicPlus_Items_Edition/releases) · [SHA-256](dist/SHA256SUMS.txt)

Import the named release ZIP, **not** GitHub's automatic source-code archive.
See [installation](INSTALLATION.md) and [changelog](CHANGELOG.md).

## Included features

- Full mart-stock overrides, no duplicates, maximum 10 products per vendor; custom shops and item prices.
- Escape Rope unique gift from a collidable Hiker inside the Mt. Moon Pokémon Center; reusable, not sold or stacked. Reusable TMs, Link Cord and Bottle Caps.
- HP healing/repriced consumables, Repel auto-reuse and passive first-three-Bag-slot encounter effects with optional Exploration/DexNav integration.
- Coin Case in the first three actual Bag slots: 10× virtual Game Corner rewards and existing 10× trainer payout when enabled, with native cap of 9,999 casino coins. No change to the outcome or stakes.
- Post-League Team Rocket vendor at Silph Co. 1F: $100,000 Master Ball, one purchase credit per verified League win. Credits are per-save and consumed only on successful purchase. Battle's win count is authoritative when present.
- Safari Ball at Indigo Plateau; both Caps in the vitamin vendor inventory; Link Cord at Celadon.

## Compatibility and testing

The compatible independent trio is **Exploration R38 + Items Alpha 2 Fix 4 +
Battle Alpha 4** (each optional for its own scope). Their runtime sources and
manifests are byte-for-byte the same as those bundled in Complete Beta 1.
Never enable Complete alongside any standalone editions or older CP01/CP02.
Keep the existing mod ID `classic_plus_items_edition` when replacing an older revision.

18,610 synthetic assertions passed across the three standalone editions,
including cross-edition integration. The full Complete suites add 5,347
assertions (23,957 total). See [test results](docs/TEST_RESULTS.txt).
These are simulated API and behavior checks, not actual Android gameplay.

Live shop and NPC interactions, actual coin payout, persistent Rocket ledger, capture/escape effects and Key Item behavior need Android validation. Bottle Cap manual DV selection and final fine-tuning of provisional passive values remain pending. Old unrecorded League victories are not reconstructed.

## Português (Brasil)

**Versão independente atual: Alpha 2 Fix 4**. Importável separadamente, compatível
com as outras duas edições na combinação indicada acima. Faça backup dos
saves, desative versões antigas e não ative junto da Complete.

- Override total dos estoques, limite de 10 produtos por vendedor e nenhum item duplicado.
- Escape Rope como item-chave reutilizável, entregue pelo Hiker com colisão; TMs reutilizáveis, Link Cord e Bottle Caps.
- Reequilíbrio de preços, cura, repelentes e efeitos passivos da Bag; opções internas via DexNav quando Exploration está ativa.
- Coin Case nos três primeiros slots: 10× nos ganhos virtuais do Game Corner e dos treinadores quando o efeito está ligado; limite nativo de 9.999 moedas.
- Rocket no Silph Co. 1F pós-Liga vende Master Ball por $100.000, uma compra por vitória completa registrada.
- Safari Ball e Caps no Indigo Plateau, Link Cord em Celadon.

18.610 verificações sintéticas nas três edições separadas; 23.957 incluindo a
Complete. Testes reais em Android ainda pendentes. Em caso de problema, abra uma
[Issue](https://github.com/Ohgrimm/ClassicPlus_Items_Edition/issues) com versão, jogo, aparelho, módulos ativos, passos para
reproduzir e comportamento observado. Não envie ROMs ou dados privados.

## Other editions

- [Exploration Edition](https://github.com/Ohgrimm/ClassicPlus_Exploration_Edition)
- [Battle Edition](https://github.com/Ohgrimm/ClassicPlus_Battle_Edition)
- [Complete Edition](https://github.com/Ohgrimm/ClassicPlus_Complete_Edition)

## License / Licença

[Classic Plus Personal Use and Distribution License v1.0](LICENSE).
Free for personal non-commercial use, with private modifications and sharing of
official links permitted. New public redistribution and commercialization need
permission, subject to prior grants and third-party rights. Earlier Exploration
v1.0.2 GPL-3.0-only grants remain unaffected. See [NOTICE](NOTICE.md).
This source-available license is not open source in the OSI sense.

Maintained by [Ohgrimm](https://github.com/Ohgrimm) with AI-assisted development.
Independent fan project, no ROM or original game assets included.
