# Fix 8 Preview 1 — experimental

**Faça backup externo do save antes de instalar.** Gen1Recomp v0.4.17 / API 3, Red, Blue e Yellow. Testes sintéticos; Android e renderização real pendentes. Use Complete OU os módulos independentes.

## Bag
DexNav > Config. do Mod > Edição Itens > Organizar Mochila.
- Perfis contextuais (desligados por padrão): mapa externo, caverna, água (Surf), floresta, dungeon, batalha de treinador e selvagem. Cada perfil herda o mapa externo ou define sua própria ordem dos cinco bolsos e itens.
- Ordem virtual; inventário e quantidades físicas não são alterados pela classificação. CIMA no primeiro item seleciona o cabeçalho numerado; SELECT + ESQUERDA/DIREITA troca posição do bolso; BAIXO retorna aos itens. SELECT duas vezes nos itens troca manualmente. Aba Passivos separada.
- Classificação: manual, batalha, captura, exploração, preço, eficiência, mais usados, alfabética, quantidade; crescente/decrescente, por bolso ou todos. Proteção dos seis primeiros slots inicialmente ligada. Eficiência é uma heurística efeito/preço para cura, repelentes e bolas; valores não comparáveis ficam no final. Frequência conta consumos observados e usos confirmados de Escape Rope, não todos os reutilizáveis.
- Passivos contextuais desligados inicialmente; cada perfil pode usar seus seis primeiros slots por bolso ou os slots físicos. Configure slot por slot. Trocar a posição coloca o bolso em modo manual.

## Exploração / DexNav
- PT-BR padrão para configurações novas; inglês selecionável em Config. do Mapa > Idioma, sem avançado. Menus e rótulos CP traduzidos; texto original, nomes dos golpes/espécies e alguns detalhes dinâmicos/ajudas legadas não são tradução integral da ROM. Legenda do menu raiz alinhada.
- MOVESET e MOVE7 alternam com esquerda/direita nos dois sentidos. Confirmações nativas preservadas.
- L2 afasta e R2 aproxima o mapa local de campo (8–48 tiles, passo 2, passa para manual); SELECT + L escolhe Classic, SELECT + R Dragon. Opcionais nas configurações do mapa. Item/menu registrado no gatilho tem prioridade. Controles virtuais ainda não testados.
- Atalhos de Campo > Atalhos Registrados: itens, DexNav, Pokédex, mapa, equipe, Bag, PC e HMs disponíveis nos atalhos SELECT + direção/A/B, X/Y/L2/R2. Respeitam aquisição, Safari, equipe e permissões nativas. HMs lista ações disponíveis e Fly quando permitido; operações com alvo usam Party. Batalha continua com itens somente. SELECT simples para bicicleta removido; bicicleta permanece registrável.
- Novo Jogo oferece menino/menina antes da introdução nativa. Sugestões masculinas Red, Ohgrimm, Ash; femininas Green, Viola, Luna. Nome livre permanece. Sprites CP originais de caminhada/bicicleta/surf da Fix 7 preservados; retrato da introdução não foi substituído.

## NG+ personalizável
Acesso depois da Liga ou no modo desenvolvedor: CIMA CIMA BAIXO BAIXO SELECT em Config. do Mapa. Escolha dinheiro/moedas (desligado, manter, máximo), equipe, Pokémon do PC, itens Bag, itens-chave, itens PC, insígnias, Pokédex, ID de treinador e configurações. A escolha explícita de avatar no Novo Jogo prevalece. História, rival, posição e registros Nuzlocke reiniciam.
1. Faça backup externo.
2. Prepare e confirme NG+.
3. Retorne ao título sem fechar o aplicativo e inicie novo jogo na mesma versão.
4. Receba o inicial e saia do laboratório após a sequência nativa. A transferência adiada entrega equipe/PC/itens/dados. Itens excedentes vão ao PC. Elenco completamente cheio exige liberar um slot. Itens-chave e insígnias podem alterar o ritmo da campanha: são opcionais.
Não há importação entre versões, editor arbitrário de níveis/atributos ou sexo dos Pokémon nesta prévia. Gen 1 não tem sexo nativo.

## Validação
120 verificações novas: Bag 31, personagem 14, NG+ 34, atalhos 27, zoom 9, MOVESET 5. Mais 112 verificações Fix 7 repetidas, total 232. Lua validada. Android pendente. 35 suítes históricas Fix 6 não repetidas; teste Battle com falha já existente na Fix 6 não contado. Battle permanece Fix 7 Preview 1.
