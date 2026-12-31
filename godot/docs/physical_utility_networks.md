# URBARYS — M09: redes urbanas reais e balanceamento acessível

## Objetivo

Infraestrutura construtível para energia, água e esgoto com conexão física
ao longo das ruas. Cada rede é instalada **por segmento**, com custo baseado
no comprimento, sem APIs, dependências novas ou backend. Godot e assets
Quaternius continuam locais na máquina do desenvolvedor.

## Gameplay e controles

A nova aba **Redes** no dock contém:
- **Dutos Elétricos:** R$ 35 por metro de via;
- **Rede de Água:** R$ 30 por metro;
- **Rede de Esgoto:** R$ 25 por metro;
- **Estação de Tratamento de Esgoto (ETE):** R$ 68 mil e 12t de materiais.

Selecione uma ferramenta de rede e clique numa **rua existente**. A
instalação é única por tipo/trecho; não é possível comprar o mesmo duto
duas vezes. Abra o Raio-X [U] para ver somente os segmentos e ramais
efetivamente instalados. Ruas construídas depois não recebem redes de
graça. Demolir via remove os dutos correspondentes. Unidades de energia,
água e esgoto só podem ser construídas perto da rede respectiva.

O motor `utility_network.gd` identifica os **componentes conectados**
pela interseção/terminação dos segmentos, projeta edifícios na malha a até
45m, contabiliza demanda por zona e capacidade de cada fonte conectada.
Capacidade de uma central isolada **não atende bairros desconectados**.
A saúde pública e a economia sofrem efeitos de insuficiência, e o
saneamento afeta diretamente a felicidade da população.

Os três segmentos originais começam com dutos das três redes — concessão
existente para evitar travar o novo jogo. A cobrança dos contratos não
depende do consumo; é interrompida quando existe uma central operacional
conectada à malha municipal do respectivo recurso.

### Valores atuais de game design

| Item | Valor |
|---|---:|
| Caixa inicial de **novas cidades** | R$ 480 mil |
| Residencial | R$ 21 mil |
| Comercial | R$ 34 mil |
| Indústria Leve | R$ 39 mil |
| Produção de energia | Central R$ 110 mil / 380 MW |
| Produção de água | ETA R$ 85 mil / 360 un. |
| Tratamento de esgoto | ETE R$ 68 mil / 320 un. |
| Contrato inicial energia | 230 MW / R$ 3.000 por mês |
| Contrato inicial água | 225 un. / R$ 2.200 por mês |
| Contrato inicial esgoto | 225 un. / R$ 1.400 por mês |

A receita base foi reajustada de multiplicador **0,34 para 0,57**;
custos operacionais de **1,8× para 1,3×**. Manutenção por lote caiu
de R$ 650 para R$ 420 mensais e por rua de R$ 1.400 para R$ 950.
A economia não dá dinheiro infinito: moradores, empregos, impostos e
manutenção ainda determinam o saldo, e novos bairros exigem redes.

São **valores de balanceamento de jogo**, não contratos reais de
concessionárias brasileiras.

## Limitações

- Rede segue o eixo das vias, sem editor de tubulação livre ou válvulas.
- Novas instalações precisam de uma rede próxima; ainda não simulamos
  pressão hidráulica, queda de tensão, perdas na transmissão ou
  sentido do esgoto por gravidade.
- Não existe ainda estação elevatória, transformador, tratamento químico
  nem licenciamento.
- O Raio-X inclui **metrô decorativo**, que continua sem transporte real.
- Malhas são recalculadas em eventos de construção/demolição, não por frame.
- O Save v2 aceita uma chave opcional `sim.utility_network`. Saves
  antigos sem essa chave recebem as tubulações das **três vias originais,
  se ainda existirem**; dutos novos são versionados por chaves dos
  endpoints das ruas, não por índice. Save v3 ainda pendente.

## Homologação local obrigatória

Antes de atualizar, faça uma cópia do save em
`user://urbarys_save.json` (não apague ou sobrescreva o original).
Com o Godot fechado e o Git sem modificações rastreadas:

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
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

Inspeção: construir rua nova, instalar dutos de cada tipo, observar
suprimento e saneamento no orçamento, remover rua e confirmar que a
rede desaparece, salvar e carregar cidade. Não é possível assumir
desempenho satisfatório na GT 730 sem medição local.

Rollback de código com alterações locais previamente preservadas:
`git switch --detach 5d461c3dccfd6824efcc8374fd409ab1e1737af4`.
Para voltar ao código atual: `git switch main`. Nunca use
`git reset --hard` ou descarte saves.
