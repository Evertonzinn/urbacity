# URBARYS — M11: expansão territorial e grandes empreendimentos

## Escopo implementado

**Território:** o mapa aumenta de 7×7 (49 setores, 1,68 × 1,68 km) para
9×9 (81 setores, 2,16 × 2,16 km). Cada setor continua medindo
240×240 m; o centro, as coordenadas, a semente e os setores antigos
continuam idênticos. A compra segue a ferramenta **Áreas [7]**, exigindo
adjacência e cobrando o anel externo (R$ 95 mil por novo setor no anel 4).

O renderizador continua criando os setores bloqueados com malha
grosseira (24 m de passo), refinando a malha a 3 m apenas quando o setor
é adquirido. A ampliação acrescenta 32 setores inicialmente leves;
desempenho **ainda deve ser medido** na NVIDIA GT 730.

**Grande empreendimento disponível:** aeroporto regional, na aba
**Vias**, desbloqueado no **nível urbano 7**. Selecionar a ferramenta,
comprar os setores e clicar no centro da área reservada.

| Requisito | Valor |
|---|---:|
| Área reservada | 600 × 160 m |
| Pista visual | 552 m |
| Custo inicial | R$ 900 mil |
| Materiais genéricos | 90 t |
| Concreto | 18 unidades |
| Aço | 8 unidades |
| Duração | 90 segundos simulados |
| Receita quando abastecido e acessível | R$ 48 mil/mês |
| Manutenção após conclusão | R$ 23 mil/mês |
| Empregos operacionais | 140 |
| Movimento básico estimado | 270 passageiros/mês |

A área deve estar completamente comprada, dentro dos limites do
mapa e sem lotes/vias atravessando a pista. Terrenos alagados e
desníveis superiores a 35 m são recusados. A terraplenagem aplica um
plano topográfico apenas ao corredor reservado, com transição de
35 m nas bordas; não altera a semente nem a topografia de bairros
distantes. Árvores sob a pista são ocultadas.

A obra possui dois estados: `building` e `operational`. O aeroporto
não gera empregos ou receitas antes da conclusão; a manutenção
começa após a entrega, mesmo sem serviços conectados. A receita exige:
via perto da entrada, redes próximas ao terminal e **oferta real de
energia e água suficiente no componente conectado** (70% da demanda
do componente). O aeroporto consome 52 de energia, 34 de água e 34
de esgoto quando concluído. A via próxima é, nesta versão, uma
verificação de acesso espacial; ainda não há roteamento completo da
avenida até o centro, nem aeronaves animadas ou simulação de voos.

**Segunda etapa:** terminal de cargas, disponível no **nível urbano 8**,
selecionando a ferramenta **Terminal de Cargas**, depois clicando na
área do aeroporto já construído.

| Requisito | Valor |
|---|---:|
| Custo | R$ 280 mil |
| Materiais genéricos | 35 t |
| Concreto | 12 unidades |
| Aço | 6 unidades |
| Duração | 55 segundos simulados |
| Receita adicional sob operação | R$ 36 mil/mês |
| Manutenção adicional | R$ 12 mil/mês |
| Empregos adicionais | 70 |
| Capacidade nominal | 95 t/mês |

O terminal acrescenta 28 de energia e 16 de água/esgoto à demanda
da infraestrutura aeroportuária. O volume de cargas é uma **métrica
de capacidade**: não é vendido automaticamente no mercado e não
duplica materiais industriais. A operação depende dos mesmos acessos
e serviços que a pista.

## Persistência e destruição segura

O Save v2 permanece aceito; é adicionada apenas a chave de topo
opcional `megaprojects`, que persiste a posição, a cota, os dois
estados de obra e seus tempos decorridos. Saves legados sem o campo
não criam aeroportos automaticamente. Salvar com F5 durante
construção do **aeroporto** é permitido, e F9 retoma o progresso.
O bloqueio antigo de F5 durante obras de **lotes normais** permanece,
pois essas obras ainda não têm Save v3 completo.

Vias não podem cruzar o corredor aeroportuário e novos lotes não
podem ocupar sua área. Para remover o aeroporto, use Demolir,
clique sobre a pista e **confirme clicando novamente em até
5 segundos**. Não existe venda com lucro: o reembolso é de 40%
do investimento de cada etapa inacabada, ou 15% do aeroporto
concluído e 10% do terminal concluído; materiais e recursos
especializados não são reembolsados. A topografia local é restaurada.
Árvores ocultadas durante a implantação não são automaticamente
replantadas após demolir.

## Limitações explícitas

- O aeroporto **regional** é uma primeira grande construção: não há
  aviões voando, controle aéreo, voos, itinerários, logística rodoviária
  completa, passageiros individuais ou animação de pouso/decolagem.
- A pista modelada mede 552 m. Não é um aeroporto comercial real
  certificado. Os números econômicos são **valores de jogo**, não
  valores de aeroportos brasileiros.
- Há no máximo um aeroporto regional por cidade nesta etapa.
- Aeroporto internacional, metrô e avenidas de múltiplas faixas
  continuam no roadmap, **não construíveis**.
- Não foi criado backend, checkout ou moeda premium.
- Nenhum asset Quaternius foi colocado no Git, e nenhuma dependência
  nova foi adicionada.

## Homologação local

Com o Godot fechado, revise alterações locais e preserve cópia do
save em `user://urbarys_save.json`:

```bash
cd /mnt/ows-data/urbacity
git status --short
git pull --ff-only origin main
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/utility_network_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/mission_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/large_projects_smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

Resultado esperado da última linha de teste:
`URBARYS LARGE PROJECTS PASS: 9x9, posse, pista, custos, obras, cargas, redes, Save v2 e demolição.`

Teste manual: compre setores contíguos pelo `[7]`; evolua até
nível 7; selecione Vias > Aeroporto Regional, observe reserva
600×160 m; simule conclusão em 1× e 3×; conecte vias/energia/água;
inspecione receita/manutenção; construa terminal de cargas ao
nível 8; salve e carregue durante obra; tente duplicar aeroporto
e atravessar pista com ruas (devem falhar); teste demolição com
confirmação e saldo abaixo do investimento original. Meça FPS em
1152×720 e 1920×1080 com a GT 730.

## Rollback de código

Commit anterior: `d5b4c41df3827d0c5a776d6f427b69ce79ba832b`.
Com árvore Git limpa:
`git switch --detach d5b4c41df3827d0c5a776d6f427b69ce79ba832b`.
Voltar ao código atualizado: `git switch main`.
Nunca apague seus saves ou assets locais.
