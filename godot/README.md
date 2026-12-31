# URBARYS — protótipo nativo Godot (M01)

Este diretório contém a migração **inicial** para Godot 4.7.x, em uma única base para PC e Android. A versão Web/Three.js na raiz não foi modificada.

## Executar no Debian / Linux

1. Abra `godot/project.godot` no Godot 4.7.2.
2. Use o renderizador **Compatibilidade / OpenGL**, necessário para a NVIDIA GT 730 GF108 com Nouveau.
3. Pressione **F6** na cena principal aberta ou **F5** para executar o projeto.
4. Alternativa no terminal: `godot --path /mnt/ows-data/urbacity/godot --editor --rendering-method gl_compatibility`.

## Controles

- Arrastar com botão esquerdo: mover câmera.
- Arrastar com botão direito/meio: girar câmera.
- Roda: zoom; WASD/setas: deslocar.
- Android: 1 dedo move, 2 dedos fazem pinça (zoom); botões **<** e **>** giram a câmera.
- **Construir rua:** selecione ferramenta, clique no início e no final.
- **Construir casa:** selecione ferramenta e toque no terreno.
- **Explorar:** inspeciona as coordenadas e altitude do terreno.

## Conteúdo do marco M01

- Terreno procedural com seed fixa, malha, normais e colisão para raycast.
- Lago estilizado, iluminação solar e céu procedural.
- 3 vias de demonstração e criação de novos segmentos; calçadas e eixo tracejado.
- 12 casas procedurais com paredes, portas, janelas, telhados e fundações.
- Floresta otimizada com MultiMesh para troncos e copas.
- Postes decorativos, HUD para mouse e toque, contador de FPS.

### Limitações assumidas

Isto é uma **fundação jogável**, não ainda uma cidade realista pronta para distribuição. As casas e ruas ainda são geometria provisória. Faltam LOD, conexão automática de cruzamentos, navegação/tráfego, persistência nativa, zoneamento, economia, simulação, geração de malha por setores e pipeline definitivo de assets. A renderização com GT 730/Nouveau precisa ser testada no equipamento antes de elevar o detalhamento.

## Modelos 3D: não baixe pacotes da Unity Asset Store sem verificar a licença

Pacotes independentes em glTF/GLB são preferíveis. Para prototipagem comercial sem custos de licenciamento:

- Kenney — City Kit (Suburban), CC0, arquivos glTF: https://kenney-assets.itch.io/city-kit-suburban
- Quaternius — Downtown City MegaKit, CC0, pacote com versão Godot: https://quaternius.itch.io/downtown-city-megakit

Nenhum asset externo foi adicionado ao repositório neste marco. Converter e otimizar modelos GLB, materiais e texturas será uma etapa independente.

## Segurança operacional

- Não modificar `index.html` ou os saves locais do projeto Web.
- Não criar novos repositórios Git dentro de `godot/`.
- Não versionar `.godot/` ou binários exportados.
- Não instalar extensões, plugins ou engines extras para executar o M01.
