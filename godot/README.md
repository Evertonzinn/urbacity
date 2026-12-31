# URBARYS — jogo nativo Godot (M01 + M02 parcial)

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

- PC: mouse esquerdo arrasta o mapa, direito/meio gira, roda aproxima,
  WASD e setas movem.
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
