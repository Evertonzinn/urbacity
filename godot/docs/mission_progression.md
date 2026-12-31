# URBARYS — M08: motor local de missões e preparação da progressão

## Escopo entregue

Motor de **15 missões declarativas**, sem dependências externas.
Objetivos são calculados a partir de indicadores reais da simulação:
moradores, empregos, lotes **operacionais** por categoria, cobertura
de saúde, polícia, educação e bombeiros, quantidade de vias,
áreas adquiridas e caixa/superávit mensal.

As missões são organizadas em 4 capítulos e têm dependências
explícitas. Objetivos completos tornam a missão **pronta para resgate**,
não pagam automaticamente. O jogador resgata pela interface:
botão **Missões [J]** abaixo da barra superior ou tecla **J**.
A interface aceita mouse e toque. O modal fecha com Esc.

## Integridade econômica

- `mission_catalog.gd`: dados fixos de objetivos, recompensas e
  requisitos de conteúdo futuro, sem manipulação de saldo.
- `city_sim.gd`: única autoridade local do resgate.
  `claim_mission` revalida as metas e os pré-requisitos,
  rejeita ID desconhecido e evita recompensa duplicada.
- Recompensas pequenas (R$ 3–22 mil), não substituem a receita
  ou os custos de construção. Não há bônus automático por abrir
  a interface.
- `get_mission_board` usa contagens já calculadas por
  `recalculate`, sem percorrer/copy profundamente lotes no frame.
- O estado fica no novo campo opcional
  `sim.claimed_missions` do **Save v2**. Saves v2 anteriores
  continuam válidos, com lista inicial vazia; o save só é gravado
  quando F5 é usado. **Ainda não há autosave**.
- O impedimento já existente de salvar durante construções
  continua válido; o motor de missões não modifica esse fluxo.
- Dados locais não são verificação antifraude para sistemas online;
  uma futura economia competitiva requer validação autoritativa
  no backend. Nenhum backend foi criado nesta entrega.

## Avenidas e metrô

A tela informa quais condições da cidade são necessárias:
- **Avenidas**: nível urbano 4, missão `regional_corridor`
  concluída e R$ 120 mil de caixa.
- **Metrô**: nível urbano 6, missão `metro_preparation`
  concluída e R$ 400 mil de caixa.

Os requisitos podem aparecer como cumpridos, mas ambos os
sistemas são **conteúdo futuro, ainda não implementado**.
Nenhuma rota, veículo, túnel ou ferramenta de avenida é gerado
por essas condições neste módulo.

## Homologação local

Feche o jogo e confirme que não há alterações locais rastreadas.
Use o Godot em janela separada do VS Code:

```bash
cd /mnt/ows-data/urbacity
git status --short
git pull --ff-only origin main
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/integrity_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/progression_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/mission_smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

Critérios manuais: abrir painel via botão/J; primeiro resgate de
Fundação Urbana adiciona R$ 3 mil apenas uma vez; missões
subsequentes exibem dependências e progresso; salvar com F5
fora de obras e carregar com F9 mantém as missões resgatadas;
painel mostra avenidas/metrô como **em desenvolvimento**.

## Reversão

Com mudanças locais preservadas, teste o código anterior em
`git switch --detach 5452e25fd821e8976962e7405f3c808f4eecb9fb`.
Volte com `git switch main`. Não use `reset --hard` nem
exclua saves. O campo opcional de missões não interfere no
leitor v2 antigo.
