# URBARYS — correção de HUD e M10 (indústrias especializadas)

## Defeito de interface corrigido

O resumo lateral comprimia `Label` de valor financeiro até
uma largura mínima de poucos pixels. Como os valores estavam com
`AUTOWRAP_WORD_SMART`, números eram desenhados em coluna vertical.
Agora cada valor tem pelo menos 112px, alinhamento à direita,
`AUTOWRAP_OFF`, clipping e elipse no estouro. O painel aumentou
de 246 para 298px de largura e possui botão independente
`CollapseCityPanel` (◀ recolher / ▶ Cidade expandir).
O recolhimento é somente visual e não altera câmera, mapa ou save.
Em resoluções pequenas continua oculto automaticamente.

Esta é a **correção mínima de legibilidade**. A revisão final do menu
fica para depois de concluir funcionalidades do simulador.

## Indústrias reais para bens especializados

Os edifícios da aba Materiais passam a incluir:

| Instalação | Nível urbano | Custo (R$) | Produção mensal/tier | Consumo mensal/tier |
|---|---:|---:|---|---|
| Serraria | 1 | 48.000 | 9 madeira | 12 energia / 6 água |
| Concreteira | 2 | 90.000 | 7 concreto | 24 energia / 18 água |
| Siderúrgica | 3 | 170.000 | 5 aço | 36 energia / 25 água |

- Construção e upgrade de instalações usam o fluxo **existente**:
  verificar área, custo, lotes, custo de materiais, iniciar obra,
  esperar conclusão e só então produzir.
- Cada instalação tem **modelo procedural diferente**, com MultiMesh.
  Não importa assets novos e não altera terreno, vias ou texturas.
- É necessário ter ramal de energia e água até 45m do local de obra.
  A geração especializada depende também de cobertura global mínima
  de 75% de energia e água. Essa é uma aproximação da simulação:
  queda de tensão/pressão por componente ainda não está modelada.
- Fábrica de Materiais antiga continua produzindo como antes para
  preservar saves existentes; plantas especializadas ampliam a oferta.
- A produção acontece **uma vez por mês**, limitada ao armazenamento
  de 120 unidades por produto e por tipo.
- O mercado existente [I] continua comprando/vendendo madeira,
  concreto e aço com valores de revenda menores que os de compra.
- Os estoques continuam no Save v2, e as novas zonas são
  serializadas na chave `lots[]` já existente.

## Mais diversidade de arquitetura

Edifícios residenciais de nível 2/3 variam entre sacadas, fachada
envidraçada, condomínio com terraço ajardinado e revestimento claro,
segundo o estilo persistido no lote. Comerciais evoluídos recebem
marquises e coroamentos diferenciados.
As alterações são visuais: não modificam população nem o valor do terreno.

## Evolução urbana

O limite de progressão foi estendido de 6 para 10 níveis por população:

`[0, 200, 500, 1000, 1800, 3000, 4500, 6500, 9000, 12000]`.

Aeroportos regional/internacional continuam como **projetos futuros
não construíveis**. Precisam de grandes lotes, pistas, acessos viários,
logística, terreno adequado e expansão territorial. A moeda premium
continua pendente de backend e validação de pagamento real; nenhum
saldo premium foi criado no save.

## Homologação

Com Godot fechado:

```bash
cd /mnt/ows-data/urbacity
git status --short
git pull --ff-only origin main
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/ui_layout_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/specialized_industry_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/city_extensions_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/mission_smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

Validar manualmente: abrir/recolher/expandir painel; números da
coluna de resumo sem quebra; abrir Materiais; construir serraria,
esperar obra, observar produção no Mercado [I], vender 5 unidades,
conferir crédito e persistência; verificar que concreteira e
siderúrgica estão bloqueadas até os respectivos níveis.
Inspecionar prédios residenciais evoluídos visualmente.

Não rodamos Godot pelo conector GitHub. A confirmação de compilação,
regressões e FPS cabe à homologação local no Debian 13/GT 730.

## Rollback

Salve uma cópia do `user://urbarys_save.json` antes de gravar.
O código anterior está no commit
`09b21402700e3e79aa72b885bef14f1e6a12a37b`.

Para comparação com a árvore Git limpa:
`git switch --detach 09b21402700e3e79aa72b885bef14f1e6a12a37b`.
Voltar à branch: `git switch main`.
Não use `reset --hard`, não apague saves nem assets locais.
