# URBARYS — Progressão urbana, saúde e demolição de vias

Implementação incremental para o Godot 4 (OpenGL Compatibility). O foco
desta entrega é tornar a economia menos permissiva e liberar construção
de serviços por nível, sem fingir que o motor de missões ou o metrô
já estão implementados.

## Entregue

- **Demolição viária real**: modo Demolir [6] remove um segmento completo
  selecionado por distância. A estrada desaparece da rede, o terreno é
  regenerado pelo `set_road_profiles`; cruzamentos, calçadas, props,
  veículos, sobreposições e subsolo (se ativo) são atualizados.
  Ação custa R$ 6.000 e NÃO devolve materiais ou dinheiro.
  **Limitação**: não divide uma estrada longa em trechos menores nem
  valida conectividade mínima com os lotes; o segmento completo some.
- **Custos de construção e manutenção**: Rua R$ 15.000;
  Residencial R$ 25.000; Comercial R$ 40.000; Industrial R$ 45.000;
  Fábrica R$ 75.000; Depósito R$ 35.000; Energia R$ 110.000;
  Bombeiros R$ 115.000; Escola R$ 100.000; Saúde R$ 150.000.
  Receitas passivas ×0,34, despesas operacionais ×1,8,
  manutenção viária R$ 1.400/via/mês e lotes R$ 650/mês.
  Saldo inicial para uma nova cidade permanece R$ 350 mil.
  Ritmo normal de um mês: 12 segundos (antes: 4).
  Os valores são parâmetros de *game balance*, não orçamento de
  obras reais brasileiras. Ajustar após testes de progressão.
- **Progressão urbana**: Nv1 (inicial), Nv2 (200 habitantes),
  Nv3 (500), Nv4 (1.000), Nv5 (1.800), Nv6 (3.000).
  Polícia e escola no Nv2; bombeiros e saúde no Nv3; 
  governo e 5G no Nv4. Reforma para Tier2 exige Nv3 e
  para Tier3 exige Nv5. A restrição fica em `city_sim.gd`,
  verificada pelo `main.gd` antes de cobrar recursos.
  Prédios legados não são removidos e saves antigos não são reescritos.
- **Saúde pública funcional**: o prédio `health_center` possui
  modelos geométricos distintos de Posto (Tier1), Clínica (Tier2)
  e Hospital (Tier3), cobertura espacial, custos, empregos,
  consumo de água/energia, manutenção e influencia felicidade.
  Disponível na página Serviços, em Camadas e no painel.
  Não simula pacientes, epidemias ou ambulâncias.
- **Smoke test** dedicado: valida preço/velocidade, níveis, 
  desbloqueios, saúde e demolição de via sem alterar saves reais.

## Verificar no seu Debian

Feche o Godot e confirme que não há modificações locais no Git:

```bash
cd /mnt/ows-data/urbacity
git status --short
git pull --ff-only origin main
~/.local/bin/godot --headless --editor --path godot --import --rendering-method gl_compatibility
~/.local/bin/godot --headless --path godot --script res://scripts/smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/integrity_smoke_test.gd
~/.local/bin/godot --headless --path godot --script res://scripts/progression_smoke_test.gd
~/.local/bin/godot --path godot --rendering-method gl_compatibility
```

Antes de fazer qualquer teste destrutivo de demolição, **preserve seu
save local** e não pressione F5 após demolir até validar a mecânica.

## Próximas entregas, NÃO inclusas neste commit

1. Save v3 com obras, ocorrências, backup e múltiplos slots;
   ações de demolição testadas por reconexão.
2. Áreas/circulação e acesso a serviços por malha viária, não só raio.
3. Tipos de ruas (avenida, expressa) e geometria própria/upgrade,
   com segregação de custos por comprimento e faixa.
4. Metrô com estação, túneis conectados, trajeto físico,
   validação de conflito com as redes subterrâneas, demanda e save.
5. Missões com objetivos mensuráveis, períodos, restrições,
   integração posterior com o backend e proteção contra recompensas duplas.
6. Arquitetura modular adicional dos edifícios por lotes e estilos.

## Reversão sem destruir a cidade

Com árvore local limpa, é possível testar o commit anterior em
`git switch --detach 4a8636a293aebce45d0a76faa8fdfef9e1134ced`
e voltar para a versão atual com `git switch main`.
Não execute `reset --hard`; a reversão do código não reverte um save
já modificado.
