# URBARYS — jogo nativo Godot (M01 + M02 + M03 vias)

Godot 4.7.2, uma única base para PC e Android. O projeto Web/Three.js
continua preservado na raiz do repositório.

## Rodar em Debian com GT 730 / Nouveau

```bash
cd /mnt/ows-data/urbacity
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

No editor, abra `godot/project.godot` e pressione **F5**. A renderização
Compatibility/OpenGL é obrigatória no hardware de desenvolvimento atual.
Não instale novos plugins ou gerenciadores de pacotes para executar.

## Controles

- PC: mouse esquerdo arrasta o mapa, direito/meio gira, roda aproxima;
  W/↑ avança, S/↓ recua, A/← move à esquerda, D/→ move à direita.
  Os comandos do teclado seguem a orientação atual da câmera;
  arrastar com o mouse mantém o sentido de 'puxar o mapa'.
- Android: um dedo move, pinça aproxima/afasta, botões laterais giram.
- **Construir rua:** dois cliques/toques delimitam o segmento.
- **Construir casa:** toque em terreno válido.
- **Explorar:** inspeciona coordenadas e altitude.

## M01 — Fundação

- Relevo procedural determinístico com colisão, lago, sol e céu.
- Vias simples com calçadas e faixas; 12 casas procedurais e vegetação
  com MultiMesh.
- HUD, câmera para PC/mobile e contador de FPS.
- Benchmark observado pelo proprietário em GT 730/Nouveau: cerca de
  **32 FPS no M01**, dependendo da cena e da resolução.

## M02 — Importação controlada e correção de vias

- Corrigidas as normais das faces do asfalto, que estavam invertidas e
  geravam manchas escuras; a geometria agora segue a malha triangulada
  do terreno com subdivisões de baixa resolução.
- Carregamento opcional de até três modelos de prédios do Downtown City
  MegaKit, em locais pré-determinados. O restante permanece procedural.
- Tamanho/pivô dos modelos calculados pelas malhas importadas: não se
  presume que todos os arquivos glTF tenham a mesma escala.
- **O projeto funciona sem o pacote externo**; os modelos procedurais
  são utilizados automaticamente enquanto os glTF não existirem.
- Rua, calçada, sinalização e props do pack são **apenas preparados
  para importação** nesta etapa. Não estão encaixados na cena ainda:
  exigem confirmar dimensão, pivô e topologia dos módulos.

### Importar os modelos do PC sem copiar tudo

Pacote original localizado em:

```text
/home/bryan/Downloads/assets/Downtown City MegaKit[Standard]
```

Prepare a prévia e importe (Python padrão do Debian, nenhum `pip`):

```bash
cd /mnt/ows-data/urbacity
python3 godot/tools/import_downtown.py --dry-run
python3 godot/tools/import_downtown.py
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

O importador mantém as pastas `Exports/glTF (Godot)` e `Textures`
exatamente como no pacote e lê URIs relativas nos arquivos glTF,
copiando apenas suas dependências. Faz pré-validação e **não
sobrescreve arquivos divergentes**. Se faltarem dependências, interrompe
com erro indicando o arquivo. O usuário deve verificar a licença do
pacote antes de redistribuir os assets.

Depois da homologação, os assets importados podem ser versionados em
um commit separado; até lá ficam apenas no computador local.

### Validação do M02

1. A tela abre sem erros de script/importação.
2. As vias são visíveis, sem faces completamente negras.
3. Com assets importados, três lotes substituem as casas procedurais por
   modelos glTF; sem assets, todos os lotes continuam procedurais.
4. Construir uma nova rua e uma casa funciona como no M01.
5. Medir FPS antes/depois, verificando estabilidade por alguns minutos.
6. O smoke test verifica os nós do M01, a direção das normais das vias e
   a presença de prédios importados quando os glTF estão disponíveis.

## M03 — Greide viário e corte/aterro (30/12/2026)

A versão M02 deformava as pistas porque atribuía a altura do terreno a
cada vértice do asfalto. As ruas agora têm um **perfil longitudinal de
projeto**, mantendo **a seção transversal constante**.

- As três vias iniciais usam uma cota comum, com cruzamentos no mesmo nível.
- Novas vias usam cota dos pontos de conexão ou terreno natural e aceitam
  no máximo 5% de declividade. Em cruzamentos, o segmento usa a cota da
  rua existente; conexões com níveis incompatíveis são recusadas.
- O terreno é remodelado num corredor de 12,5 m ao redor de cada via,
  com transição suave entre o leito compactado e o relevo natural.
- Malha de terreno e colisão 3D são regeneradas quando uma rua é criada.
- Asfalto e calçadas são geometria independente do solo; faixas, guias e
  juntas são agrupadas por material para reduzir draw calls.
- Lotes existentes são realinhados verticalmente após obras, mas
  **ainda não há terraplenagem de cada lote**.
- Normais, inclinação e planicidade transversal são verificadas no teste.
- A textura do asfalto é procedural e provisória.

**Limitações do M03:** a tampa dos cruzamentos é adequada apenas ao
traçado ortogonal inicial; cruzamentos oblíquos, retornos, sobreposições
colineares, pontes, túneis e conexões avançadas exigem um gerador de
malha topológica específico. Não há pavimentação realista final nem
sistema de tráfego. M03 estabelece a geometria necessária para importar
os módulos do Quaternius de forma dimensionalmente correta.

### Teste

```bash
cd /mnt/ows-data/urbacity
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

Confirme visualmente que a pista não ondula e compare o FPS com
a medição anterior de 30–32 FPS. O smoke test não substitui homologação
visual e nem valida performance ou colisões de tráfego.

## M04 — Cruzamentos e loteamento residencial

Esta etapa adiciona sinais de urbanizacao sem alterar os sistemas de
economia ou camera:

- **Faixas de pedestres e linhas de parada:** oito travessias no traçado
  inicial, geradas com o mesmo greide da via e agrupadas na malha de tinta.
- **Lotes nivelados:** as 12 casas iniciais possuem plataformas de 10 x 11 m,
  com transicao gradual de 4,5 m ate o relevo natural. Regeneracao inicial
  em lote para evitar 12 atualizacoes desnecessarias da colisao.
- **Construcoes futuras:** rejeita casa dentro de lote ja ocupado ou junto
  de pista/calcada. Rejeita ruas atravessando lotes existentes.
- **Acabamento:** adiciona mobiliario nos quatro cantos de cada cruzamento,
  em ate oito posicoes. Quando disponiveis, usa os modelos
  `Prop_Bollard.gltf` e `Prop_Planter_Single.gltf` do Quaternius, com
  escala baseada nos limites das malhas; caso contrario, usa primitivas
  leves. Nao ha importacao automatica do pacote completo.
- **Testes:** verifica 12 lotes nivelados, 8 travessias iniciais,
  rejeicao de sobreposicoes e mobiliario renderizavel.

### Atualizar e homologar

```bash
cd /mnt/ows-data/urbacity
git status --short
git pull --ff-only origin main
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

O importador seletivo do M02 ja inclui esses dois props; se os modelos
ainda nao estiverem no projeto local, execute
`python3 godot/tools/import_downtown.py --dry-run` e depois
`python3 godot/tools/import_downtown.py`.

**Limites atuais:** as travessias consideram cruzamentos em nivel,
principalmente ortogonais. O sistema ainda nao possui topologia viaria
completa, semaforos funcionais, estacionamento, caminhos de pedestres,
malha viaria Quaternius validada, lotes com acesso viario formal,
colisoes de veiculos ou sistema de save. Nao ha garantia de 40 FPS
ate homologacao na GT 730.

## M05 — Acabamento e proporcoes de bairro (30/12/2026)

Escopo deliberadamente limitado para preservar a GT 730 e os controles PC/Android:

- Predios Quaternius: preserva proporcoes do glTF, restringindo altura dos
  edificios demonstrativos em vez de normalizar apenas pelo comprimento.
  Todos os glTF continuam opcionais, com fallback procedural.
- Fachadas orientadas para a rua mais proxima: funciona com as vias
  iniciais e em ruas novas; para quarteiroes reais sera necessario
  vinculo topologico explicito entre lote e acesso.
- Lotes: calaminhos de acesso, bordas laterais/fundo e arbustos leves
  usando tres MultiMeshes, nao centenas de MeshInstance3D.
  As 12 casas existentes permanecem nas mesmas coordenadas.
- Vegetacao: duas silhuetas (copa arredondada e conifera), sem aumentar
  os 350 sorteios de individuos ja usados. Sao quatro MultiMeshes.
- HUD de diagnostico: FPS, draw calls e numero de primitivas do frame.
  Os contadores de renderizacao podem mostrar zero em exportacoes
  release; usar debug para comparar.

### Homologacao local obrigatoria

```bash
cd /mnt/ows-data/urbacity
git status --short
git pull --ff-only origin main
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

O teste verifica as estruturas, mas nao valida visualmente glTF externos
nem FPS. Compare pelo menos 60 segundos no mesmo enquadramento do M04:
referencia observada ~33 FPS. Se o FPS cair abaixo de 30 de modo
sustentado, nao aumente a densidade; registre FPS/draws/primitivas.

### Rollback local

Antes de alterar o Git, garanta `git status --short` limpo.
Para voltar temporariamente ao M04 sem sobrescrever arquivos:

```bash
cd /mnt/ows-data/urbacity
git switch --detach a6fd68d1a2b8c5d2898fff0f1a83995f0b3579db
```

Para retornar ao codigo atual:

```bash
git switch main
```

O M05 **nao** instala assets nem altera a versao Web ou dados salvos.
Ainda nao possui edifcios LOD, navegacao, save, trafego ou acabado PBR final.

## Limitações ainda existentes

A implementação é uma fundação jogável, não uma cidade realista com
qualidade final. Faltam conversão das vias modulares, cruzamentos
topologicamente corretos, LOD, streaming, save nativo, simulação
socioeconômica, tráfego, zoneamento, otimização mobile e exportação APK.

Recomendação: medir FPS, draw calls e triângulos antes de aumentar
a densidade visual, especialmente na GPU GT 730.

## Segurança do repositório

- Não alterar a versão Web nem os dados salvos.
- Não criar repositórios aninhados ou automatizar CI/CD para este marco.
- Não versionar `.godot/`, binários exportados ou caches.
- O pacote de terceiros é opcional e importado de forma seletiva.
