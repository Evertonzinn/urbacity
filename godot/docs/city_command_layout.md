# URBARYS — Interface de comando da cidade (HUD)

## Objetivo da entrega

Aproximar o HUD do conceito visual aprovado sem modificar malha do terreno,
câmera, estrada, geração de edifícios, shaders, assets ou economia. Os
elementos são sobreposições de `Control` na CanvasLayer existente.

## Implementado

- **Barra superior**: identidade dourada/verde, recursos dinâmicos e
  navegação para Mapa, Missões, Cidade, Economia e Governo em telas largas.
  Em larguras intermediárias, a navegação reduzida dá acesso a Missões.
- **Painel lateral esquerdo**: nível urbano e progresso, prévia real de
  missão com objetivos, avisos reais da simulação e resumo da economia;
  botões funcionais para Diário do Prefeito, Governo e Mercado.
- **Inspetor contextual direito**: preserva as ferramentas atuais,
  autorizações de evolução, demolição, mercados e despacho de incidentes.
  Paleta e espaçamento aproximados do conceito.
- **Dock inferior**: controles de velocidade existentes, categorias e
  ferramentas reais, estado selecionado, acesso ao Governo em telas largas.
  Mantém Redes e Áreas para não perder funcionalidades já implementadas.
- **Minimapa esquemático 2D**: representa segmentos de via e centros dos
  lotes do mundo real. Não cria segunda câmera e não renderiza cenário 3D.
  Atualiza quando a quantidade de lotes ou vias muda e após carregar save.
- **Compatibilidade visual**: em telas abaixo de 1000px os painéis laterais
  ficam ocultos e os botões flutuantes existentes continuam disponíveis.
  Minimapa somente com largura >= 1330px e altura >= 720px.
  Navegação superior completa somente com largura >= 1600px.
- Os alertas deixaram de ser desenhados sobre o mapa e são agrupados na
  barra lateral, sem alterar a lógica de incidentes.

**Não foram adicionados** movimentos de casas, duplicação de lotes,
coleta de lixo, aeroportos funcionais ou qualquer outra funcionalidade
que o jogo ainda não implementa. O mockup continha elementos de visão de
produto e não pode ser copiado como se tudo já existisse.

## Arquivos alterados

- `godot/scripts/city_command_dashboard.gd` — componente de interface.
- `godot/scripts/hud.gd` — layout, cores e comunicação.
- `godot/scripts/main.gd` — navegação, prévia e minimapa por evento.
- `mission_panel.gd`, `government_panel.gd`,
  `industrial_market_panel.gd` — botões flutuantes apenas para telas
  pequenas, evitando conflito com o novo painel.
- `ui_layout_smoke_test.gd` — teste de navegação e invariantes da cidade.

## Teste local (Godot 4.7.2)

Com o Godot fechado e trabalho local preservado:

```bash
cd /mnt/ows-data/urbacity
git status --short
git pull --ff-only origin main
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/ui_layout_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/mission_smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

Conferir **três resoluções**, como 1152×720, 1366×768 e 1920×1080,
e comparar FPS antes e depois com o mesmo enquadramento. Em 1366px o
minimapa é mostrado, mas o topo e o dock permanecem compactos; em 1920px
a navegação completa fica ativa.

## Rollback

O commit imediatamente anterior à UI permanece preservado:
`b88b5f7691e09a1824b49927e2b91fd9ed3961db`.

Para comparar sem apagar arquivos locais:
`git switch --detach b88b5f7691e09a1824b49927e2b91fd9ed3961db`.

Depois retorne com `git switch main`. Nunca execute `reset --hard`
ou remova o save.
