# URBARYS — Infraestrutura inicial de energia e água

> **Atualização:** os custos, capacidades de contrato e regras de conexão deste documento foram substituídos pelo M09. Consulte `godot/docs/physical_utility_networks.md` para os valores e mecânicas atuais. Este arquivo permanece como histórico da implementação anterior.

## Decisão de game design

A cidade começa com **concessões provisórias pagas**, não com geração
gratuita. Isso mantém o bairro inicial funcionando e dá ao jogador um
objetivo econômico: substituir contratos por instalações próprias.

| Recurso | Contrato inicial | Mensalidade | Instalação própria | Investimento |
|---|---:|---:|---:|---:|
| Energia | 230 MW | R$ 4.500/mês | Central, 380 MW por Tier | R$ 110.000 + 22t |
| Água | 225 unidades | R$ 3.500/mês | Estação, 360 un. por Tier | R$ 85.000 + 16t |

- Ambos os empreendimentos estão disponíveis no **nível urbano 1**.
- Início de campanha: R$ 350.000 e 140t de materiais, suficientes
  para contratar **nenhum novo financiamento** e instalar as duas
  centrais (investimento total R$ 195.000 + 38t).
- O contrato paga uma capacidade fixa mensal, não proporcional ao consumo.
  O consumo cresce com a evolução dos lotes. A falta de oferta reduz
  felicidade/população pela regra já existente.
- A unidade nova só produz **depois de a construção terminar**.
  Enquanto houver obra, o contrato permanece ativo e cobrado.
- Quando existe pelo menos uma central **operacional** do recurso,
  o contrato correspondente é cancelado automaticamente.
  Se o jogador demolir a última central, o contrato retorna. Não há
  acumulação silenciosa de fornecimento contratado + próprio.
- A zona **Indústria Leve** (antiga "Infra / Serviços") continua
  gerando empregos e 6t de materiais por Tier, mas não cria energia
  ou água: consome ambos.
- O painel Orçamento [B] discrimina **Contrato de energia** e
  **Contrato de água**; os tooltips MW/H2O indicam a origem da oferta.
- A estação de tratamento utiliza geometria procedural MultiMesh,
  sem baixar ou versionar novos assets. O recurso ainda não depende
  de rede de tubulações nem modela esgoto; isso exige etapas próprias.

## Compatibilidade e riscos

O Save v2 continua aceito, incluindo cidades anteriores. Não há nova
versão do arquivo ou migration destrutiva: fornecimento e contrato
são derivados dos lotes operacionais ao recalcular a simulação.
**O balanceamento muda também nas cidades salvas:** a antiga produção
gratuita foi removida; o orçamento passa a cobrar contratos até que o
jogador instale as centrais. Faça backup do save antes de gravar
novamente. O contrato é uma regra de gameplay, não uma assinatura real.

## Homologação no Debian

Com Git limpo e Godot fechado:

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
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

### Testar no jogo

1. Abrir Orçamento [B]: contratos somam R$ 8 mil mensais no bairro inicial.
2. Em Materiais, construir Estação de Água e Central de Energia.
3. Durante as obras, nenhuma nova oferta é contada.
4. Ao concluir, o contrato específico zera e aparece a produção própria.
5. Demolir uma central: somente seu contrato volta.
6. Expandir a cidade: demanda pode ultrapassar a oferta e reduzir
   a felicidade, exigindo nova planta ou evolução.
7. Verificar que as 12 casas iniciais continuam carregando corretamente.

Rollback de código com árvore de trabalho preservada:
`git switch --detach 3d0a62e85fc703fb0934bb19a351e37fc752a2f8`.
Retorno: `git switch main`. Não use `reset --hard` e não apague saves.
