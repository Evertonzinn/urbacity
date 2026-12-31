# URBARYS — Diário, arquiteturas, governo e indústria especializada

## Entrega

1. Novo **Diário do Prefeito**: painel responsivo com abas em andamento,
   concluídas e desbloqueios; barras de progresso por objetivo, resgate de
   recompensa e apresentação clara dos capítulos. Tecla J.
   O progresso permanece no catálogo existente e os pagamentos continuam
   centralizados em `city_sim.gd`.
2. **Variações residenciais procedurais** de nível 1: três tipologias
   adicionais conforme o estilo persistido do lote. Evolução de edifícios
   emprega alturas, detalhes de fachada e combinações de acabamento
   conforme o nível. Os glTF Quaternius não foram alterados/versionados.
3. **Gabinete do Prefeito**: tecla G; decisões em saneamento,
   indústria e mobilidade; cada política tem três alternativas,
   custo inicial, impacto em receita, manutenção e felicidade.
   Autoridade da escolha, débito e bloqueio de repetição pertencem ao
   `city_sim.gd`; decisões são registradas no Save v2 opcional.
4. **Indústria especializada**: tecla I para mercado de madeira, concreto
   e aço. Uma fábrica nível 1 produz madeira; níveis 2 e 3
   adicionam concreto e aço, respectivamente. Materiais podem ser
   comprados ou vendidos, com preço de revenda sempre inferior ao de compra.
   Construções novas e evoluções de zonas residencial, comercial e industrial
   consomem uma receita específica desses recursos; o material genérico
   anterior continua sendo utilizado para compatibilidade. O jogo inicia
   com estoque básico para evitar bloqueio de construção inicial.
   A produção depende de fábricas operacionais e ocorre mensalmente.
5. **Aeroportos** aparecem na aba de desbloqueios como projetos futuros:
   regional a partir do nível 7, internacional a partir do nível 10.
   **Não são construíveis**: exigem novo sistema de expansão territorial,
   pista, acessos, logística, custos e persistência. O limite de nível urbano
   atual também precisa evoluir para tornar seus requisitos atingíveis.

## Monetização e segurança

A moeda premium **não foi implementada**. A regra de produto é que ela
seja obtida somente com dinheiro real e registrada por backend autoritativo
após confirmação de pagamento. Não criar saldo premium em Save v2 ou
comandos de frontend que possam gerar créditos. Não implementar checkout
até definir as plataformas e seus provedores de cobrança. Preferir itens
cosméticos/personalização; não exigir pagamento para serviços básicos.

## Compatibilidade

O Save v2 recebe apenas campos opcionais `government_choices` e
`goods_stock`; saves anteriores usam valores padrão. Não foram
alterados volumes, segredos, assets locais nem códigos do jogo HTML.
Economia dos saves existentes não recebe automaticamente uma
recompensa premium. Os estoques e as decisões já gravados são restaurados.

## Testar localmente

```bash
cd /mnt/ows-data/urbacity
git status --short
git pull --ff-only origin main
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/integrity_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/progression_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/mission_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/utilities_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/utility_network_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/city_extensions_smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

Teste manual: J (Diário), G (Gabinete), I (Mercado). Construa uma
residência e verifique madeira baixando; compre e venda cinco unidades
para verificar spread negativo; evolua a fábrica e observe as taxas de
produção por nível; salve F5 fora de obras, carregue F9 e confirme que
decisões e estoques foram preservados. Avalie FPS e draw calls na GT 730.

## Rollback

Com árvore de trabalho limpa e saves previamente copiados, compare o
código anterior com:

```bash
git switch --detach 4a9b4ccd8bfe44c32efb0509685c52331b688b57
```

Para voltar à branch de desenvolvimento: `git switch main`. Não
apague saves nem execute reset hard. Alterar código não desfaz um save
gravado com as novas decisões.
