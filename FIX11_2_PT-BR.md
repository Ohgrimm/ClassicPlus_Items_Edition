# Items 0.2.0-alpha.7-fix.11.2

**Hotfix crítico de carregamento:** Fix 11 / 11.1 ultrapassam o limite de 60 upvalues do Lua 5.1 na inicialização de Items; o mod inteiro falha antes da validação do save. A configuração de perfil e o cadastro de itens foram separados em outra função; a entrada agora tem 50 upvalues no Lua 5.1. IDs do mod e dos itens permanecem iguais. Sem alterações de jogabilidade ou taxas. Utilize um backup anterior à remoção.

Compilação Lua 5.1 e 474 verificações de registro aprovadas em ambiente simulado; 980 verificações sintéticas adicionais aprovadas. Teste Android pendente. Itens já apagados de um save não são recriados automaticamente.
