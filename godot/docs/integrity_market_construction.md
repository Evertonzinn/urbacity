# URBARYS — Correção de integridade e separação de responsabilidades

Escopo: arbitragem financeira, estado operacional das obras, custo de cópia
dos lotes em incidentes e extração pontual de serviços de `main.gd`.

## 1. Mercado de materiais

O cálculo do preço foi movido para `material_market.gd`. A venda é limitada
a 90% do preço de compra vigente, para **todos** os tiers 0–3 e com/sem
prefeitura. O custo/receita dos botões usa essa mesma função centralizada.

## 2. Obras x operação

Os lotes agora distinguem:
- `tier`: nível previsto para o modelo visual.
- `operational_tier`: nível econômico já concluído (zero em obra nova).
- `under_construction`: impedimento de ocorrência em obra/reforma.

Uma construção nova não produz materiais, serviços, empregos ou moradores
antes da conclusão. Uma reforma mantém os efeitos **do nível anterior**
até ficar pronta; seu nível novo só passa a contar ao concluir a obra.
Incêndios e assaltos não são gerados para lotes em construção/reforma.

No fim da obra, `main.gd` chama `houses.finish_construction`,
recalcula a simulação e atualiza o overlay de cobertura.

## 3. Performance dos incidentes

`city_sim._update_incidents` não realiza mais
`buildings.get_lots().duplicate(true)` por frame. A validade/estado de um
lote é consultada por dicionário em `buildings.gd` (O(1)).
O snapshot defensivo só ocorre no momento pouco frequente de gerar
uma ocorrência; o restante da API pública mantém cópias defensivas.

## 4. Separação de responsabilidades

- `main.gd`: continua orquestrando o jogo; delega toasts,
  cobertura espacial e composição/leitura de saves.
- `toast_overlay.gd`: UI e tempo de animação das notificações.
- `coverage_overlay.gd`: renderização dos raios de serviço.
- `city_save_codec.gd`: serialização e validação do formato v2.
- `material_market.gd`: função pura de preços de materiais.

A separação foi feita sem trocar scripts por classes novas de domínio,
sem incluir plugins e sem tocar nos assets locais ou no jogo HTML.

## 5. Importante — Save v2

O save v2 **não grava o progresso de construções**. Para impedir o
exploit de salvar uma obra e recarregá-la concluída, `F5` rejeita salvar
enquanto houver obras ativas. Saves v2 antigos e completos continuam
compatíveis. Save v3 (obras, incidentes e recuperação) permanece uma
etapa própria, sem migração destrutiva nesta mudança.

## 6. Homologação no Debian

Com árvore Git limpa e Godot fechado:

```bash
cd /mnt/ows-data/urbacity
git status --short
git pull --ff-only origin main
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/integrity_smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

Confirme manualmente: preço de venda menor que compra; fabrica nova sem
produção antes de terminar; população não sobe durante reforma; obras
concluídas passam a gerar efeitos; overlay e toasts continuam aparecendo.
Mensure FPS e draw calls no mesmo enquadramento.

### Reversão

O commit anterior a esta entrega permanece íntegro no histórico. Caso
necessário, após preservar quaisquer mudanças locais:

```bash
git switch --detach 0844fbb3667b3034e0e87332f2e40c31f76c9d50
```

Depois de inspecionar, volte para a branch principal com `git switch main`.
Não execute reset hard nem exclua arquivos de saves.
