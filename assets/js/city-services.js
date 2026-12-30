
    // ---- Cadeia de produção e serviços da cidade ----
    const Services = {
      DEFS: {
        fab_wood:     { name: 'Serraria',           icon: '🪵', cost: 2500, out: 'wood',     color: 0x9a6b3f },
        fab_concrete: { name: 'Fábrica de Concreto', icon: '🧱', cost: 3500, out: 'concrete', color: 0x9ca3af },
        fab_steel:    { name: 'Siderúrgica',        icon: '🔩', cost: 5000, out: 'steel',    color: 0x475569 },
        fab_glass:    { name: 'Vidraria',           icon: '🪟', cost: 4500, out: 'glass',    color: 0x38bdf8 },
        police:       { name: 'Polícia',            icon: '🚓', cost: 6000, radius: 6, color: 0x1d4ed8 },
        fire:         { name: 'Bombeiros',          icon: '🚒', cost: 6000, radius: 6, color: 0xdc2626 },
        school:       { name: 'Escola',             icon: '🏫', cost: 7000, radius: 7, color: 0xf59e0b }
      },
      events: [],
      base: {
        zone_r: { wood: 6, concrete: 4 }, zone_c: { concrete: 6, glass: 4 }, zone_i: { concrete: 8, steel: 4 },
        police: { concrete: 12, steel: 6 }, fire: { concrete: 12, steel: 6 }, school: { wood: 10, concrete: 12, glass: 6 }
      },
      cost(tool, level) { return level > 1 && tool.startsWith('zone_') ? Materials.getUpgradeCost(tool, level) : this.base[tool] || null; },
      tiles() { const out = []; for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) out.push([x, z, App.grid[x][z]]); return out; },
      covered(x, z, type) {
        return this.tiles().some(([a, b, c]) => c.building && c.building.type === type && c.roadAccess && Math.hypot(a - x, b - z) <= this.DEFS[type].radius);
      },
      mesh(g, type) {
        const d = this.DEFS[type], wall = Arch.std(d.color, 0.7), white = Arch.std(0xf1f5f9, 0.7), dark = Arch.std(0x334155, 0.5, 0.5);
        const win = (x, y, z) => Arch.window(g, x, y, z, 1.2, 1.1);
        if (d.out) {
          Arch.box(g, 7.6, 3.6, 5.4, white, 0, 1.98, -0.8);
          Arch.box(g, 7.8, 0.5, 5.6, wall, 0, 4.0, -0.8);
          [-2.4, 0].forEach(x => Arch.gable(g, 2.4, 1.3, 5.4, dark, 4.2));
          g.children.slice(-2).forEach((m, i) => { m.position.x = i ? 0 : -2.4; });
          Arch.add(g, new THREE.CylinderGeometry(0.5, 0.7, 8, 12), dark, 2.8, 4.2, -2.2);
          for (let i = 0; i < 4; i++) Arch.box(g, 1.3, 0.9 + (i % 2) * 0.6, 1.3, wall, -2.8 + i * 1.6, 0.7, 3.2);
          return;
        }
        Arch.box(g, 7.4, 4.6, 5.6, type === 'school' ? white : wall, 0, 2.48, -0.8);
        Arch.box(g, 7.8, 0.4, 6.0, type === 'school' ? wall : white, 0, 4.98, -0.8);
        [-2.4, 2.4].forEach(x => { win(x, 3.5, 2.03); win(x, 1.6, 2.03); });
        if (type === 'fire') {
          [-0.9, 0.9].forEach(x => Arch.box(g, 1.6, 2.4, 0.15, white, x, 1.4, 2.05));
          Arch.box(g, 1.8, 8.5, 1.8, wall, -2.6, 4.4, -2.4);
        } else {
          Arch.box(g, 1.6, 2.2, 0.15, dark, 0, 1.3, 2.05);
          Arch.gable(g, 2.6, 1.0, 1.2, white, 2.5);
          g.children[g.children.length - 1].position.z = 2.5;
        }
        if (type === 'police') [[-0.5, 0x2563eb], [0.5, 0xef4444]].forEach(([x, c]) => Arch.box(g, 0.8, 0.5, 0.8, new THREE.MeshBasicMaterial({ color: c, toneMapped: false }), x, 5.45, 0));
        if (type === 'school') {
          Arch.add(g, new THREE.CylinderGeometry(0.06, 0.06, 4, 6), dark, 3.4, 2.2, 3.4);
          Arch.box(g, 1.2, 0.7, 0.06, Arch.std(0x16a34a), 2.75, 3.8, 3.4);
        }
      },
      marker(x, z, kind) {
        const p = App.gridToWorld(x, z), m = new THREE.Group();
        const mat = new THREE.MeshBasicMaterial({ color: kind === 'fire' ? 0xff6a00 : 0xa855f7, toneMapped: false });
        [[0, 0, 1.3], [1.4, 0.8, 0.9], [-1.2, -0.9, 1]].forEach(([dx, dz, s]) => Arch.add(m, new THREE.ConeGeometry(s, s * 3, 8), mat, dx, s * 1.5, dz));
        m.position.set(p.x, Config.LAND_Y + (kind === 'fire' ? 3 : 12), p.z);
        App.groups.particles.add(m);
        return m;
      },
      clear(e) { App.groups.particles.remove(e.mesh); this.events.splice(this.events.indexOf(e), 1); },
      tick() {
        this.events.slice().forEach(e => {
          const c = App.grid[e.x][e.z];
          if (c.building !== e.building) return this.clear(e);
          e.age++;
          if (!e.sent) Fleet.send(e);
          if (e.sent) {
            return;
          } else if (e.kind === 'crime') {
            if (!App.state.sandbox) App.state.money = Math.max(0, App.state.money - Levels.cfg().drain);
            if (e.age >= 8) this.clear(e);
          } else if (e.age >= Levels.cfg().burn * (Gov.on('brigade') ? 2 : 1)) {
            this.clear(e);
            App.groups.buildings.remove(c.buildingMesh);
            c.buildingMesh = c.building = null;
            App.toast('🔥 Um prédio foi destruído. Construa Bombeiros por perto.');
          }
        });
        const all = this.tiles();
        if (!App.state.sandbox) App.state.money = Math.max(0, App.state.money - 60 * all.filter(([, , c]) => c.building && this.DEFS[c.building.type] && c.building.type !== 'airport_part').length);
        // garante um incêndio se passar muito tempo sem nenhum (~1,5 min em 1x)
        this.quiet = (this.quiet || 0) + 1;
        const due = Levels.cfg().chance > 0 && this.quiet >= 20;
        if (App.state.pop < 150 || this.events.length >= 3 || (!due && Math.random() > Levels.cfg().chance * (Gov.data.tax > 1 && Gov.find('cityhall') ? 2 : 1))) return;
        const zones = all.filter(([x, z, c]) => c.building && c.building.type.startsWith('zone_') && !this.events.some(e => e.x === x && e.z === z));
        if (!zones.length) return;
        const [x, z, c] = zones[Math.floor(Math.random() * zones.length)];
        const kind = due || Math.random() < 0.5 ? 'fire' : 'crime';
        if (kind === 'fire') this.quiet = 0;
        // cobertura também previne
        if (kind === 'crime' && this.covered(x, z, 'police') && Math.random() < 0.7) return;
        if (kind === 'crime' && Gov.on('police') && Math.random() < 0.5) return;
        this.events.push({ x, z, kind, age: 0, building: c.building, mesh: this.marker(x, z, kind) });
        App.toast(kind === 'fire' ? `🔥 Incêndio em (${x}, ${z})!` : `🚨 Crime em (${x}, ${z})!`);
        const e = this.events[this.events.length - 1];
        Fleet.send(e);
        if (!e.sent) App.toast(`Nenhuma viatura chega lá: ligue ${kind === 'fire' ? 'os Bombeiros' : 'a Polícia'} ao local por ruas.`);
      }
    };

    Config.CATS.fabs = Object.keys(Services.DEFS).filter(k => Services.DEFS[k].out);
    Config.CATS.services = ['cityhall', 'police', 'fire', 'school', 'airport'];

    // ---- Níveis de dificuldade e campanha ----
    const Levels = {
      list: [
        { name: 'Vila', chance: 0, burn: 7, drain: 100, goals: [
          ['roads', 6, 'Traçar 6 trechos de via', 4000], ['has:fab_wood', 1, 'Construir uma Serraria', 4000],
          ['has:fab_concrete', 1, 'Construir uma Fábrica de Concreto', 4000], ['pop', 150, 'Chegar a 150 habitantes', 10000]] },
        { name: 'Cidade', chance: 0.09, burn: 5, drain: 150, goals: [
          ['has:police', 1, 'Construir uma delegacia', 6000], ['has:fire', 1, 'Construir Bombeiros', 6000], ['has:school', 1, 'Construir uma Escola', 8000],
          ['fires', 2, 'Apagar 2 incêndios', 9000], ['pop', 600, 'Chegar a 600 habitantes', 20000]] },
        { name: 'Metrópole', chance: 0.16, burn: 4, drain: 300, goals: [
          ['stock:steel', 200, 'Estocar 200 de aço', 12000], ['fires', 4, 'Apagar 4 incêndios', 15000], ['crimes', 4, 'Resolver 4 crimes', 15000],
          ['pop', 1800, 'Chegar a 1.800 habitantes', 50000]] }
      ],
      // o nível é deduzido dos ids das missões, então vai junto no save
      current() { return Math.max(0, ...MissionSystem.missions.map(m => +((/^L(\d)_/.exec(m.id) || [])[1] || 0))); },
      cfg() { return this.list[(this.current() || 2) - 1]; },
      missions(n) {
        const lv = this.list[n - 1];
        return lv.goals.map(([type, target, title, reward], i) => ({ id: `L${n}_${i}`, title: `${lv.name}: ${title}`, desc: '', type, target, reward, count: 0, done: false, claimed: false }));
      },
      count(type) { MissionSystem.missions.forEach(m => { if (m.type === type && !m.done) m.count = (m.count || 0) + 1; }); },
      install() {
        const metric = MissionSystem.getMetric.bind(MissionSystem);
        MissionSystem.getMetric = m => {
          if (m.type === 'fires' || m.type === 'crimes') return m.count || 0;
          if (m.type.startsWith('has:')) return Services.tiles().filter(([, , c]) => c.building && c.building.type === m.type.slice(4)).length;
          if (m.type.startsWith('stock:')) return Math.floor(Materials.stock[m.type.slice(6)] || 0);
          return metric(m);
        };
        MissionSystem.seedStarterCampaign = () => { MissionSystem.missions = this.missions(1); MissionSystem.evaluate(); };
        const evaluate = MissionSystem.evaluate.bind(MissionSystem);
        MissionSystem.evaluate = () => {
          evaluate();
          const n = this.current();
          if (!App.state.started || !n || n >= this.list.length) return;
          if (!MissionSystem.missions.filter(m => m.id.startsWith(`L${n}_`)).every(m => m.done)) return;
          // mantém as recompensas ainda não resgatadas
          MissionSystem.missions = MissionSystem.missions.filter(m => !m.claimed).concat(this.missions(n + 1));
          App.toast(`🏙️ Sua cidade virou ${this.list[n].name}! Novas missões liberadas.`);
          evaluate();
        };
      }
    };
    Levels.install();

    // ---- Viaturas, ciclo do dia e correções ----
    const Fleet = {
      cars: [], clock: 0,
      roadsNear(x, z) { return [[1, 0], [-1, 0], [0, 1], [0, -1]].map(([a, b]) => [x + a, z + b]).filter(([a, b]) => App.grid[a] && App.grid[a][b] && App.grid[a][b].road); },
      // menor caminho pelas ruas (busca em largura)
      path(from, to) {
        const goal = new Set(this.roadsNear(...to).map(String)), queue = this.roadsNear(...from).map(p => [p]), seen = new Set(queue.map(q => String(q[0])));
        while (queue.length) {
          const route = queue.shift(), [x, z] = route[route.length - 1];
          if (goal.has(x + ',' + z)) return route;
          this.roadsNear(x, z).forEach(p => { if (!seen.has(String(p))) { seen.add(String(p)); queue.push([...route, p]); } });
        }
        return null;
      },
      truck(kind) {
        const g = new THREE.Group(), body = Arch.std(kind === 'fire' ? 0xdc2626 : 0x1d4ed8, 0.35, 0.3);
        Arch.box(g, 1.7, 1.2, 3.6, body, 0, 0.95, -0.3);
        Arch.box(g, 1.7, 1.5, 1.1, Arch.std(0xf8fafc, 0.3), 0, 1.1, 2.0);
        if (kind === 'fire') Arch.box(g, 0.7, 0.16, 3.8, Arch.std(0xcbd5e1, 0.3, 0.8), 0, 1.72, -0.3);
        [[-0.4, 0x2563eb], [0.4, 0xef4444]].forEach(([x, c]) => Arch.box(g, 0.5, 0.3, 0.4, new THREE.MeshBasicMaterial({ color: c, toneMapped: false }), x, 2.05, 2.0));
        [-0.85, 0.85].forEach(x => [-1.4, 1.6].forEach(z => Arch.box(g, 0.3, 0.7, 0.7, Arch.std(0x111827, 0.9), x, 0.35, z)));
        return g;
      },
      send(e) {
        const type = e.kind === 'fire' ? 'fire' : 'police';
        const stations = Services.tiles().filter(([x, z, c]) => c.building && c.building.type === type && Math.hypot(x - e.x, z - e.z) <= Services.DEFS[type].radius);
        for (const [x, z] of stations) {
          const route = this.path([x, z], [e.x, e.z]);
          if (!route) continue;
          const mesh = this.truck(type);
          App.groups.vehicles.add(mesh);
          this.cars.push({ e, mesh, pts: route.map(([a, b]) => App.gridToWorld(a, b)), d: 0, work: 0 });
          e.sent = true;
          return;
        }
      },
      update(dt) {
        this.cars.slice().forEach(car => {
          const { e, mesh, pts } = car;
          if (!Services.events.includes(e)) { App.groups.vehicles.remove(mesh); this.cars.splice(this.cars.indexOf(car), 1); return; }
          car.d = Math.min(pts.length - 1, car.d + dt * 1.6);
          const i = Math.min(Math.floor(car.d), Math.max(0, pts.length - 2)), a = pts[i], b = pts[i + 1] || a, t = car.d - i;
          mesh.position.set(a.x + (b.x - a.x) * t, Config.LAND_Y + 0.15, a.z + (b.z - a.z) * t);
          if (a !== b) mesh.rotation.y = Math.atan2(b.x - a.x, b.z - a.z);
          if (car.d < pts.length - 1) return;
          car.work += dt;
          if (car.work < 3) return;
          Services.clear(e);
          Levels.count(e.kind === 'fire' ? 'fires' : 'crimes');
          App.toast(e.kind === 'fire' ? '🚒 Incêndio apagado!' : '🚓 Ocorrência resolvida!');
          MissionSystem.evaluate();
        });
      },
      day(dt) {
        this.clock += dt;
        if (this.clock < 60 || !App.state.started) return;
        this.clock = 0;
        const next = { day: 'golden', golden: 'night', night: 'day', rain: 'day' }[App.state.weather] || 'day';
        WeatherAndSky.apply(next === 'day' && Math.random() < 0.2 ? 'rain' : next);
      }
    };
    (() => {
      const traffic = Traffic.update.bind(Traffic);
      Traffic.update = dt => {
        traffic(dt);
        Fleet.update(dt);
        Fleet.day(dt);
        // o metrô só aparece fora da vista de superfície
        (Traffic.metroTrains || []).forEach(m => { m.mesh.visible = App.state.view !== 'surface'; });
      };
    })();

    // ---- Itens especiais, Prefeitura (governo) e Aeroporto ----
    const Gov = {
      data: { blueprint: 0, crystal: 0, tax: 1, policy: {} }, clock: 0, a: 0, plane: null,
      items: { blueprint: '📜 Planta Nobre', crystal: '💎 Cristal' },
      need: { 4: 'blueprint', 5: 'crystal' },
      policies: {
        police: ['🚓 Reforço policial', 'Metade dos crimes. R$ 600 por ciclo', 600],
        brigade: ['🧯 Brigada preventiva', 'O fogo demora o dobro para destruir. R$ 600 por ciclo', 600],
        industry: ['🏭 Subsídio à indústria', 'Cada fábrica produz +4. R$ 900 por ciclo', 900],
        bus: ['🚌 Tarifa zero', 'Sem renda de ônibus, mas impostos +8%', 0]
      },
      save() { try { localStorage.setItem('urbarys_gov', JSON.stringify(this.data)); } catch (e) {} },
      load() { try { Object.assign(this.data, JSON.parse(localStorage.getItem('urbarys_gov')) || {}); } catch (e) {} },
      find(type) { return Services.tiles().find(([, , c]) => c.building && c.building.type === type); },
      on(k) { return !!this.data.policy[k] && !!this.find('cityhall'); },
      offer() {
        const item = Math.random() < 0.75 ? 'blueprint' : 'crystal', balloon = Math.random() < 0.6;
        const b = document.createElement('button');
        b.id = 'gift'; b.className = balloon ? 'balloon' : 'glass';
        b.textContent = balloon ? '🎈' : '🎁 Um cidadão tem um presente';
        b.onclick = () => { this.data[item]++; this.save(); b.remove(); App.toast(`Você ganhou: ${this.items[item]} (${this.data[item]})`); };
        document.body.appendChild(b);
        setTimeout(() => b.remove(), 20000);
      },
      open() {
        let el = document.getElementById('govPanel');
        if (!el) { el = document.createElement('div'); el.id = 'govPanel'; el.className = 'glass ui-layer'; document.body.appendChild(el); }
        const hall = this.find('cityhall'), d = this.data;
        const btn = (act, label, on) => `<button data-act="${act}" class="${on ? 'sel' : ''}">${label}</button>`;
        el.innerHTML = `<h3>🏛️ Governo de Urbarys</h3>${btn('close', 'Fechar')}
          <p>Itens: 📜 ${d.blueprint} (Nv.4) · 💎 ${d.crystal} (Nv.5)</p><p>Regiões</p>${Object.entries(Land.regions).map(([k, r]) => Land.owned(k) ? btn('none', `✅ ${r.name}`, true) : btn('land:' + k, `🔒 ${r.name}: R$ ${r.price.toLocaleString('pt-BR')}`)).join('')}` + (hall ? `${btn('go', `📍 Ir à sede (${hall[0]}, ${hall[1]})`)}
          <p>Impostos</p>${[[0.8, 'Baixos'], [1, 'Normais'], [1.25, 'Altos']].map(([v, n]) => btn('tax:' + v, n, d.tax === v)).join('')}
          <p>Altos rendem 25% a mais, mas dobram as ocorrências.</p>
          ${Object.entries(this.policies).map(([k, [n, desc]]) => btn('p:' + k, `${d.policy[k] ? '✅' : '⬜'} ${n}<small>${desc}</small>`, d.policy[k])).join('')}`
          : '<p>Ainda não há sede. Construa a Prefeitura em 🚨 Serviços para tomar decisões.</p>');
        el.onclick = ev => {
          const b = ev.target.closest('button'); if (!b) return;
          const [act, v] = b.dataset.act.split(':');
          if (act === 'close') return el.remove();
          if (act === 'none') return;
          if (act === 'land') { el.remove(); return Land.offer(v); }
          if (act === 'go') { App.focusGrid(hall[0], hall[1]); return el.remove(); }
          if (act === 'tax') d.tax = +v; else d.policy[v] = !d.policy[v];
          this.save(); this.open();
        };
      },
      budget() {
        if (App.state.sandbox || !App.state.started) return;
        const hall = this.find('cityhall');
        let net = 0, taxes = 0;
        Services.tiles().forEach(([, , c]) => {
          const b = c.building; if (!b) return;
          if (b.type.startsWith('zone_')) taxes += b.level * 110;
          if (b.type === 'airport' && c.roadAccess) net += 8000;
        });
        if (hall) {
          net += taxes * (this.data.tax - 1);
          Object.entries(this.policies).forEach(([k, p]) => { if (this.data.policy[k]) net -= p[2]; });
          if (this.data.policy.bus) net += taxes * 0.08 - Buses.income();
        }
        App.state.money = Math.max(0, Math.round(App.state.money + net));
      },
      animate(dt, rawStep) {
        if (!App.state.started) return;
        if (dt > 0) this.clock += rawStep;
        if (this.clock > 45) { this.clock = 0; this.offer(); }
        if (!this.scan || performance.now() > this.scan) { this.scan = performance.now() + 1000; this.ap = this.find('airport'); }
        const ap = this.ap;
        if (!ap) { if (this.plane) this.plane.visible = false; return; }
        if (!this.plane) {
          const g = this.plane = new THREE.Group(), white = Arch.std(0xf8fafc, 0.25, 0.4), red = Arch.std(0xdc2626, 0.4);
          Arch.add(g, new THREE.CylinderGeometry(0.7, 0.45, 7, 12), white, 0, 0, 0).rotation.x = Math.PI / 2;
          Arch.add(g, new THREE.SphereGeometry(0.7, 12, 10), white, 0, 0, 3.5);
          Arch.box(g, 9, 0.15, 1.5, white, 0, 0, 0.3);
          Arch.box(g, 3.2, 0.12, 0.8, white, 0, 0, -3);
          Arch.box(g, 0.15, 1.8, 1.0, red, 0, 0.9, -3.1);
          g.scale.setScalar(1.8);
          App.groups.vehicles.add(g);
        }
        const p = App.gridToWorld(ap[0], ap[1]), R = 55;
        this.a = (this.a + dt * 0.25) % (Math.PI * 2);
        this.plane.visible = true;
        this.plane.position.set(p.x - R + Math.cos(this.a) * R, Config.LAND_Y + 7 + 22 * (1 - Math.cos(this.a)), p.z + Math.sin(this.a) * R);
        this.plane.rotation.y = -this.a;
      },
      mesh(g, type) {
        const white = Arch.std(0xf1f5f9, 0.6), stone = Arch.std(0xe7dcc3, 0.8), dark = Arch.std(0x334155, 0.5, 0.4);
        if (type === 'cityhall') {
          Arch.box(g, 8.4, 0.8, 7, stone, 0, 0.58, -0.3);
          Arch.box(g, 7.2, 3.8, 4.6, white, 0, 2.9, -1);
          for (let i = -3; i <= 3; i++) Arch.add(g, new THREE.CylinderGeometry(0.25, 0.3, 3.6, 10), stone, i * 1.05, 2.8, 2.1);
          Arch.box(g, 7.6, 0.4, 2, stone, 0, 4.8, 1.7);
          Arch.gable(g, 7.6, 1.5, 1.8, white, 5.0); g.children[g.children.length - 1].position.z = 1.7;
          Arch.add(g, new THREE.CylinderGeometry(1.7, 1.7, 1.4, 20), white, 0, 5.5, -1);
          Arch.add(g, new THREE.SphereGeometry(1.8, 20, 10, 0, Math.PI * 2, 0, Math.PI / 2), Arch.std(0xd4a017, 0.25, 0.85), 0, 6.2, -1);
          Arch.box(g, 0.1, 2.4, 0.1, dark, 0, 9, -1); Arch.box(g, 1.3, 0.8, 0.06, Arch.std(0x16a34a), 0.7, 9.7, -1);
        } else {
          Arch.box(g, 9.4, 0.12, 3.2, Arch.std(0x1f2937, 0.95), 0, 0.26, 2.9);
          for (let i = -3; i <= 3; i++) Arch.box(g, 0.8, 0.03, 0.18, white, i * 1.25, 0.34, 2.9);
          Arch.box(g, 6.2, 2.4, 3, white, -1.2, 1.38, -1.6);
          Arch.box(g, 5.8, 1.1, 0.1, Arch.glass(), -1.2, 1.4, -0.05);
          const roof = Arch.add(g, new THREE.CylinderGeometry(1.6, 1.6, 6.4, 20, 1, false, 0, Math.PI), dark, -1.2, 2.55, -1.6);
          roof.rotation.z = Math.PI / 2; roof.scale.x = 0.45;
          Arch.add(g, new THREE.CylinderGeometry(0.45, 0.6, 7, 10), white, 3.2, 3.7, -2);
          Arch.add(g, new THREE.CylinderGeometry(1.2, 0.8, 1.2, 8), Arch.glass(), 3.2, 7.7, -2);
        }
      }
    };
    Gov.load();
    Services.DEFS.cityhall = { name: 'Prefeitura', icon: '🏛️', cost: 20000, color: 0xe7dcc3 };
    Services.DEFS.airport = { name: 'Aeroporto', icon: '✈️', cost: 500000, color: 0xf1f5f9 };
    Services.base.cityhall = { concrete: 40, steel: 20, glass: 20 };
    Services.base.airport = { concrete: 2000, steel: 2000, glass: 2000 };
    ['zone_r', 'zone_c', 'zone_i'].forEach(t => {
      Config.UPGRADE_COSTS[t][4] = { wood: 40, concrete: 120, steel: 90, glass: 70 };
      Config.UPGRADE_COSTS[t][5] = { wood: 60, concrete: 260, steel: 200, glass: 160 };
    });
    (() => {
      const mesh = Services.mesh.bind(Services);
      Services.mesh = (g, type) => (type === 'cityhall' || type === 'airport') ? Gov.mesh(g, type) : mesh(g, type);
      const seed = MissionSystem.seedStarterCampaign.bind(MissionSystem);
      MissionSystem.seedStarterCampaign = () => { Object.assign(Gov.data, { blueprint: 0, crystal: 0, tax: 1, policy: {}, regions: {} }); Gov.save(); seed(); };
      const click = App.handlePointerClick.bind(App);
      App.handlePointerClick = (cx, cy, brush) => {
        const t = App.state.tool;
        if ((t === 'cityhall' || t === 'airport') && Gov.find(t)) return App.toast('Só é permitido um por cidade.');
        if (t === 'airport' && !App.state.sandbox && Levels.current() !== 3) return App.toast('✈️ O aeroporto é liberado na Metrópole.');
        click(cx, cy, brush);
      };
      const production = Materials.computeProduction.bind(Materials);
      Materials.computeProduction = () => {
        const prod = production();
        if (Gov.on('industry')) Services.tiles().forEach(([, , c]) => { const d = c.building && Services.DEFS[c.building.type]; if (d && d.out && c.roadAccess) prod[d.out] += 4; });
        return prod;
      };
      const tick = InfraSim.tickEconomyAndGrowth.bind(InfraSim);
      InfraSim.tickEconomyAndGrowth = () => { Gov.budget(); tick(); };
      const traffic = Traffic.update.bind(Traffic);
      let last = performance.now();
      Traffic.update = dt => {
        traffic(dt);
        const now = performance.now();
        Gov.animate(dt, Math.min(0.1, (now - last) / 1000));
        last = now;
      };
    })();

    // ---- Mapa ampliado: regiões à venda, rios e montanhas ----
    const Land = {
      regions: {
        leste:   { name: 'Vale do Leste',     price: 100000, x: [20, 33], z: [0, 19] },
        sul:     { name: 'Planície do Sul',   price: 250000, x: [0, 19],  z: [20, 33] },
        sudeste: { name: 'Serra do Sudeste',  price: 500000, x: [20, 33], z: [20, 33] }
      },
      overlays: {}, sunBase: null, sunSet: null,
      at(x, z) { return Object.keys(this.regions).find(k => { const r = this.regions[k]; return x >= r.x[0] && x <= r.x[1] && z >= r.z[0] && z <= r.z[1]; }); },
      owned(k) {
        const r = this.regions[k];
        // também vale se o save carregado já tem obra lá
        return !!(Gov.data.regions || {})[k] || Services.tiles().some(([x, z, c]) => (c.road || c.building) && this.at(x, z) === k && r);
      },
      mountain(x, z) {
        if (x >= 13 && x <= 14) return false;
        return x >= 32 || z >= 32 || Math.hypot(x - 29, z - 29) < 3.5 || Math.hypot(x - 4, z - 30) < 2.5;
      },
      addMountains() {
        const cells = [];
        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) if (this.mountain(x, z)) cells.push([x, z]);
        const geo = new THREE.ConeGeometry(8, 18, 7, 4).toNonIndexed(), p = geo.attributes.position, colors = [];
        const c = new THREE.Color();
        for (let i = 0; i < p.count; i++) {
          const y = p.getY(i), j = Math.sin(y * 3.1 + Math.atan2(p.getZ(i), p.getX(i)) * 5) * 0.9;
          if (y > -8.9 && y < 8.9) { p.setX(i, p.getX(i) + j); p.setZ(i, p.getZ(i) - j); }
          c.setHex(y > 4 ? 0xf1f5f9 : (y > -4 ? 0x7c746a : 0x55724a)); colors.push(c.r, c.g, c.b);
        }
        geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3));
        geo.computeVertexNormals();
        const mesh = new THREE.InstancedMesh(geo, new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.95, flatShading: true }), cells.length);
        const o = new THREE.Object3D();
        cells.forEach(([x, z], i) => {
          const w = App.gridToWorld(x, z), s = 0.7 + ((x * 7 + z * 13) % 10) / 12;
          o.position.set(w.x, 9 * s - 0.2, w.z); o.scale.set(1, s, 1); o.rotation.y = x + z; o.updateMatrix();
          mesh.setMatrixAt(i, o.matrix);
        });
        mesh.castShadow = mesh.receiveShadow = true;
        mesh.frustumCulled = false;
        App.groups.terrain.add(mesh);
      },
      refresh() {
        Object.entries(this.regions).forEach(([k, r]) => {
          if (!this.overlays[k]) {
            const w = (r.x[1] - r.x[0] + 1) * Config.CELL, d = (r.z[1] - r.z[0] + 1) * Config.CELL;
            const g = new THREE.Group();
            const veil = new THREE.Mesh(new THREE.PlaneGeometry(w - 1, d - 1), new THREE.MeshBasicMaterial({ color: 0x0f172a, transparent: true, opacity: 0.38, depthWrite: false }));
            veil.rotation.x = -Math.PI / 2; veil.position.y = 0.3;
            const cv = document.createElement('canvas'); cv.width = 512; cv.height = 128;
            const t = cv.getContext('2d');
            t.fillStyle = '#fff'; t.textAlign = 'center'; t.font = 'bold 42px sans-serif';
            t.fillText('🔒 ' + r.name, 256, 52); t.fillText('R$ ' + r.price.toLocaleString('pt-BR'), 256, 106);
            const label = new THREE.Sprite(new THREE.SpriteMaterial({ map: new THREE.CanvasTexture(cv), transparent: true }));
            label.scale.set(72, 18, 1); label.position.y = 30;
            g.add(veil, label);
            g.position.set((r.x[0] + r.x[1] + 1) * 5 - 100, 0, (r.z[0] + r.z[1] + 1) * 5 - 100);
            App.scene.add(g);
            this.overlays[k] = g;
          }
          this.overlays[k].visible = !this.owned(k);
        });
      },
      offer(k) {
        const r = this.regions[k];
        document.getElementById('landPanel')?.remove();
        const el = document.createElement('div');
        el.id = 'landPanel'; el.className = 'glass ui-layer';
        el.innerHTML = `<b>🗺️ ${r.name}</b><p>Liberar por R$ ${r.price.toLocaleString('pt-BR')}?</p><button class="buy">Comprar</button><button>Agora não</button>`;
        el.onclick = ev => {
          const b = ev.target.closest('button'); if (!b) return;
          el.remove();
          if (b.className !== 'buy') return;
          if (!App.state.sandbox) {
            if (App.state.money < r.price) return App.toast('Dinheiro insuficiente para essa região.');
            App.state.money -= r.price;
          }
          (Gov.data.regions = Gov.data.regions || {})[k] = true;
          Gov.save(); this.refresh();
          App.toast(`🎉 ${r.name} liberado!`);
        };
        document.body.appendChild(el);
      },
      frame() {
        if (Hdri.sky) Hdri.sky.position.copy(App.camera.position);
        // as sombras acompanham a parte do mapa que está na tela
        const l = App.sunLight;
        if (!this.sunSet || !l.position.equals(this.sunSet)) this.sunBase = l.position.clone();
        l.position.copy(this.sunBase).add(App.camTarget);
        this.sunSet = l.position.clone();
        if (!l.target.parent) App.scene.add(l.target);
        l.target.position.copy(App.camTarget);
      }
    };
    (() => {
      const click = App.handlePointerClick.bind(App);
      App.handlePointerClick = (cx, cy, brush) => {
        const tool = App.state.tool, h = tool !== 'inspect' && App.pickGrid(cx, cy);
        if (h) {
          if (Land.mountain(h.gx, h.gz)) { if (!brush) App.toast('⛰️ Não dá para construir na montanha.'); return; }
          const k = Land.at(h.gx, h.gz);
          if (k && !Land.owned(k)) { Land.offer(k); return; }
        }
        click(cx, cy, brush);
      };
      const traffic = Traffic.update.bind(Traffic);
      let t = 0;
      Traffic.update = dt => {
        traffic(dt);
        Land.frame();
        if (++t % 90 === 1) Land.refresh();
      };
    })();

    // ---- Depósito de itens, lote ocupado e mover construções ----
    const Depot = {
      from: null,
      open() {
        document.getElementById('depotPanel')?.remove();
        const el = document.createElement('div'), d = Gov.data;
        el.id = 'depotPanel'; el.className = 'glass ui-layer';
        const card = (icon, name, qty, use) => `<div class="item"><span>${icon}</span><b>${name}: ${qty}</b><small>${use}</small></div>`;
        const s = Materials.stock;
        el.innerHTML = `<h3>🎒 Depósito</h3>
          ${card('📜', 'Planta Nobre', d.blueprint, 'Evolui uma zona para o nível 4')}
          ${card('💎', 'Cristal', d.crystal, 'Evolui uma zona para o nível 5')}
          <p>🪵 ${Math.floor(s.wood)} · 🧱 ${Math.floor(s.concrete)} · 🔩 ${Math.floor(s.steel)} · 🪟 ${Math.floor(s.glass)}</p>
          <p><small>Itens especiais vêm dos balões e dos presentes dos cidadãos.</small></p><button>Fechar</button>`;
        el.querySelector('button').onclick = () => el.remove();
        document.body.appendChild(el);
      },
      move(h) {
        const c = App.grid[h.gx][h.gz];
        if (!this.from || c.building) {
          if (!c.building) return App.toast('✋ Toque primeiro na construção que quer mover.');
          if (Construction.getAt(h.gx, h.gz)) return App.toast('Aguarde a obra terminar.');
          if (c.building.type.startsWith('airport')) return App.toast('O aeroporto não pode ser movido. Demola e construa de novo.');
          this.from = h;
          return App.toast(`✋ ${Config.TOOLS[c.building.type].name} selecionado. Toque no lote de destino.`);
        }
        const old = App.grid[this.from.gx][this.from.gz], k = Land.at(h.gx, h.gz);
        if (!old.building) { this.from = null; return; }
        if (c.road || c.water || Land.mountain(h.gx, h.gz) || (k && !Land.owned(k))) return App.toast('🚫 Destino indisponível. Escolha um lote livre.');
        if (!App.state.sandbox) {
          if (App.state.money < 500) return App.toast('Mover custa R$ 500.');
          App.state.money -= 500;
        }
        const { type, level } = old.building;
        App.groups.buildings.remove(old.buildingMesh);
        old.building = old.buildingMesh = null;
        Buildings.place(h.gx, h.gz, type, level);
        this.from = null;
        InfraSim.recompute();
        App.scheduleAutosave();
        App.toast('✅ Construção movida!');
      }
    };
    Config.TOOLS.move = { name: 'Mover', icon: '✋', cost: 500 };
    Config.CATS.bulldoze.push('move');
    (() => {
      const click = App.handlePointerClick.bind(App);
      const cats = ['roads', 'zones', 'fabs', 'services', 'energy', 'water', 'transit', 'terrain'];
      App.handlePointerClick = (cx, cy, brush) => {
        const tool = App.state.tool;
        if (tool !== 'move') Depot.from = null;
        const h = App.pickGrid(cx, cy);
        if (h && tool === 'move') { if (!brush) Depot.move(h); return; }
        const b = h && App.grid[h.gx][h.gz].building;
        // lote ocupado só aceita a própria zona (evolução)
        if (b && !(tool.startsWith('zone_') && tool === b.type) && cats.some(k => (Config.CATS[k] || []).includes(tool))) {
          if (!brush) App.toast('🚫 Lote ocupado. Use ✋ Mover ou Demolir.');
          return;
        }
        click(cx, cy, brush);
      };
    })();

    // ---- Desempenho e estabilidade no celular ----
    const Optimize = {
      types: ['zone_r', 'zone_c', 'police', 'fire', 'school', 'cityhall', 'airport', 'fab_wood', 'fab_concrete', 'fab_steel', 'fab_glass'],
      // junta as peças de mesmo material: menos objetos para a placa de vídeo desenhar
      merge(root) {
        const utils = THREE.BufferGeometryUtils;
        if (!utils) return;
        root.updateMatrixWorld(true);
        const inverse = root.matrixWorld.clone().invert(), buckets = new Map(), meshes = [];
        root.traverse(o => { if (o.isMesh && !o.isInstancedMesh && !Array.isArray(o.material)) meshes.push(o); });
        meshes.forEach(m => {
          const geo = m.geometry.index ? m.geometry.toNonIndexed() : m.geometry.clone();
          Object.keys(geo.attributes).forEach(a => { if (!['position', 'normal', 'uv'].includes(a)) geo.deleteAttribute(a); });
          if (!geo.attributes.uv) geo.setAttribute('uv', new THREE.Float32BufferAttribute(geo.attributes.position.count * 2, 2));
          if (!geo.attributes.normal) geo.computeVertexNormals();
          geo.morphAttributes = {};
          geo.applyMatrix4(inverse.clone().multiply(m.matrixWorld));
          const key = m.material.uuid;
          if (!buckets.has(key)) buckets.set(key, { material: m.material, data: m.userData, list: [] });
          buckets.get(key).list.push(geo);
        });
        const merged = [];
        for (const b of buckets.values()) {
          const geo = utils.mergeBufferGeometries(b.list);
          if (!geo) return;
          const mesh = new THREE.Mesh(geo, b.material);
          mesh.userData = Object.assign({}, b.data);
          mesh.castShadow = mesh.receiveShadow = true;
          merged.push(mesh);
        }
        meshes.forEach(m => { m.parent.remove(m); m.geometry.dispose(); });
        merged.forEach(m => root.add(m));
      },
      install() {
        const place = Buildings.place.bind(Buildings);
        Buildings.place = (gx, gz, type, ...rest) => {
          const out = place(gx, gz, type, ...rest);
          const mesh = App.grid[gx][gz].buildingMesh;
          if (mesh && this.types.includes(type)) this.merge(mesh);
          return out;
        };
        const init = App.initPostFX.bind(App);
        App.initPostFX = () => {
          const mobile = matchMedia('(pointer: coarse)').matches;
          if (mobile) App.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 1.25));
          init();
          if (mobile && App.bloomPass) App.bloomPass.enabled = false;
          const l = App.renderer.domElement;
          // se o aparelho ficar sem memória gráfica, recupera em vez de mostrar tela quebrada
          l.addEventListener('webglcontextlost', e => { e.preventDefault(); App.toast('⚠️ Memória gráfica cheia. Recarregando…'); ProjectIO.autosave?.(); setTimeout(() => location.reload(), 1500); });
        };
        const post = App.initSSAO.bind(App);
        App.initSSAO = () => {
          // luz já criada aqui: evita listras de sombra no chão
          App.sunLight?.shadow && Object.assign(App.sunLight.shadow, { normalBias: 0.8, bias: -0.0002 });
          post();
        };
        const start = App.animate.bind(App);
        let ready = false;
        App.animate = t => {
          if (!ready) {
            ready = true;
            Object.assign(App.sunLight.shadow, { normalBias: 0.8, bias: -0.0002 });
            // libera a memória das construções demolidas, movidas ou evoluídas
            const group = App.groups.buildings, remove = group.remove.bind(group);
            group.remove = (...objs) => {
              objs.forEach(o => o && o.traverse(n => {
                if (n.geometry) n.geometry.dispose();
                [].concat(n.material || []).forEach(m => m.dispose());
              }));
              return remove(...objs);
            };
          }
          start(t);
        };
      }
    };
    Optimize.install();

    // ---- Reciclagem, aeroporto 3x2, trânsito sem colisão e ponto de ônibus ----
    Services.DEFS.recycle = { name: 'Reciclagem', icon: '♻️', cost: 4000, color: 0x16a34a };
    Services.DEFS.airport_part = { name: 'Pista do Aeroporto', icon: '🛫', cost: 0, color: 0x1f2937 };
    Services.base.recycle = { concrete: 10, steel: 6 };
    Config.CATS.fabs.push('recycle');
    Optimize.types.push('recycle');
    (() => {
      const mesh = Services.mesh.bind(Services);
      Services.mesh = (g, type) => {
        const white = Arch.std(0xf1f5f9, 0.6), dark = Arch.std(0x1f2937, 0.95), green = Arch.std(0x16a34a, 0.6);
        if (type === 'airport_part') return;
        if (type === 'recycle') {
          Arch.box(g, 6, 3.4, 4.4, white, -0.8, 1.9, -1.4);
          Arch.gable(g, 6.4, 1.4, 4.6, green, 3.6); g.children[g.children.length - 1].position.set(-0.8, 3.6, -1.4);
          [0x2563eb, 0xdc2626, 0xfacc15, 0x16a34a].forEach((c, i) => Arch.box(g, 1.3, 1.5, 1.3, Arch.std(c, 0.5), -3 + i * 2, 0.95, 2.9));
          Arch.box(g, 0.8, 0.3, 4.6, dark, 3.2, 1.8, -0.4).rotation.x = -0.35;
          return;
        }
        if (type !== 'airport') return mesh(g, type);
        // ocupa 3x2 lotes a partir do lote tocado
        Arch.box(g, 29.4, 0.3, 19.4, Arch.std(0x9ca3af, 0.9), 10, 0.35, 5);
        Arch.box(g, 28.4, 0.1, 6, dark, 10, 0.55, 10.5);
        for (let i = 0; i < 12; i++) Arch.box(g, 1.3, 0.04, 0.25, white, -2 + i * 2.2, 0.63, 10.5);
        [8, 13].forEach(z => Arch.box(g, 28, 0.05, 0.15, Arch.std(0xfacc15), 10, 0.62, z));
        Arch.box(g, 17, 4, 5.5, white, 6, 2.5, -0.8);
        Arch.box(g, 16.4, 2.2, 0.12, Arch.glass(), 6, 2.4, 2.0);
        Arch.box(g, 18, 0.5, 6.6, Arch.std(0x0284c7, 0.4, 0.4), 6, 4.75, -0.6);
        [1, 7, 13].forEach(x => Arch.box(g, 0.9, 0.9, 3, Arch.std(0xcbd5e1, 0.4, 0.6), x, 2.0, 3.4));
        Arch.add(g, new THREE.CylinderGeometry(0.7, 1, 12, 12), white, 20, 6.4, -1);
        Arch.add(g, new THREE.CylinderGeometry(2.2, 1.4, 2, 8), Arch.glass(), 20, 13.3, -1);
        Arch.add(g, new THREE.CylinderGeometry(2.4, 2.4, 0.3, 8), dark, 20, 14.45, -1);
        [3, 14].forEach(x => {
          Arch.add(g, new THREE.CylinderGeometry(0.5, 0.35, 4.6, 10), white, x, 1.5, 6).rotation.z = Math.PI / 2;
          Arch.box(g, 1, 0.12, 5, white, x, 1.45, 6);
          Arch.box(g, 0.12, 1.3, 0.8, Arch.std(0xdc2626), x - 2.1, 2.2, 6);
        });
      };
      const production = Materials.computeProduction.bind(Materials);
      Materials.computeProduction = () => {
        const prod = production();
        Services.tiles().forEach(([, , c]) => { if (c.building && c.building.type === 'recycle' && c.roadAccess) Object.keys(prod).forEach(k => { prod[k] += 3; }); });
        return prod;
      };
      const anchorOf = (x, z) => {
        for (let dx = 0; dx < 3; dx++) for (let dz = 0; dz < 2; dz++) {
          const c = App.grid[x - dx] && App.grid[x - dx][z - dz];
          if (c && c.building && c.building.type === 'airport') return c;
        }
        return null;
      };
      const drop = c => { App.groups.buildings.remove(c.buildingMesh); c.building = c.buildingMesh = null; };
      const click = App.handlePointerClick.bind(App);
      App.handlePointerClick = (cx, cy, brush) => {
        const h = App.pickGrid(cx, cy), tool = App.state.tool;
        const b = h && App.grid[h.gx][h.gz].building;
        if (tool === 'bulldoze' && b && b.type === 'airport_part') {
          const a = anchorOf(h.gx, h.gz);
          if (a) { drop(a); InfraSim.recompute(); return; }
        }
        if (tool !== 'airport' || !h) return click(cx, cy, brush);
        const lots = [];
        for (let dx = 0; dx < 3; dx++) for (let dz = 0; dz < 2; dz++) lots.push([h.gx + dx, h.gz + dz]);
        const free = lots.every(([x, z]) => {
          const c = App.grid[x] && App.grid[x][z], k = c && Land.at(x, z);
          return c && !c.road && !c.water && !c.building && !Land.mountain(x, z) && (!k || Land.owned(k));
        });
        if (!free) return App.toast('✈️ O aeroporto precisa de 3x2 lotes livres (para a direita e para baixo).');
        click(cx, cy, brush);
        const a = App.grid[h.gx][h.gz].building;
        if (a && a.type === 'airport') lots.slice(1).forEach(([x, z]) => Buildings.place(x, z, 'airport_part', 1));
      };
      // carros mantêm distância e fazem as curvas suavemente
      const traffic = Traffic.update.bind(Traffic);
      let frame = 0;
      Traffic.update = dt => {
        const cars = Traffic.vehicles;
        cars.forEach((v, i) => {
          const p = v.mesh.position, ry = v.mesh.rotation.y, fx = Math.sin(ry), fz = Math.cos(ry);
          const blocked = cars.some((o, j) => {
            const dx = o.mesh.position.x - p.x, dz = o.mesh.position.z - p.z, ahead = dx * fx + dz * fz;
            return i !== j && ahead > 0.1 && ahead < 4.6 && Math.abs(dx * fz - dz * fx) < 1.2 && Math.cos(o.mesh.rotation.y - ry) > -0.5;
          });
          v.wait = blocked ? (v.wait || 0) + dt : 0;
          v.base = v.speed;
          if (blocked && v.wait < 2.5) v.speed = 0;
          v.prev = v.prev || p.clone(); v.prevRy = ry;
        });
        traffic(dt);
        cars.forEach(v => {
          if (v.base === undefined) return;
          v.speed = v.base;
          if (!dt) return;
          const k = Math.min(1, dt * 9);
          if (v.prev.distanceTo(v.mesh.position) < 8) v.mesh.position.lerpVectors(v.prev, v.mesh.position, k);
          v.prev.copy(v.mesh.position);
          const turn = Math.atan2(Math.sin(v.mesh.rotation.y - v.prevRy), Math.cos(v.mesh.rotation.y - v.prevRy));
          v.mesh.rotation.y = v.prevRy + turn * k;
        });
        // o bonde corre no canteiro central
        Traffic.trams.forEach(tr => {
          const w = tr.axis === 'z' ? App.gridToWorld(tr.fixed, tr.cur) : App.gridToWorld(tr.cur, tr.fixed);
          if (tr.axis === 'z') tr.mesh.position.x = w.x; else tr.mesh.position.z = w.z;
        });
        // pista sem terminal é removida
        if (++frame % 30 === 0) Services.tiles().forEach(([x, z, c]) => { if (c.building && c.building.type === 'airport_part' && !anchorOf(x, z)) drop(c); });
      };
      // ponto de ônibus: abrigo com banco e placa, na calçada
      const spawn = PointsSystem.spawnVisual.bind(PointsSystem);
      PointsSystem.spawnVisual = pt => {
        spawn(pt);
        if (pt.type !== 'busstop') return;
        const g = PointsSystem.meshes[pt.id];
        g.clear();
        g.userData.pin = new THREE.Object3D();
        const stop = new THREE.Group(), frame = Arch.std(0x334155, 0.4, 0.7), yellow = Arch.std(0xf59e0b, 0.5);
        Arch.box(stop, 4.2, 0.2, 1.9, yellow, 0, 2.9, 0);
        [-1.9, 1.9].forEach(x => Arch.box(stop, 0.12, 2.8, 0.12, frame, x, 1.4, -0.75));
        Arch.box(stop, 3.8, 1.8, 0.08, Arch.glass(), 0, 1.6, -0.8);
        Arch.box(stop, 2.8, 0.18, 0.6, Arch.std(0x92400e), 0, 0.7, -0.35);
        Arch.box(stop, 0.12, 3.4, 0.12, frame, 2.7, 1.7, 0.4);
        Arch.box(stop, 0.9, 0.9, 0.12, Arch.std(0x2563eb), 2.7, 3.5, 0.4);
        const has = (dx, dz) => Roads.hasRoad(pt.gx + dx, pt.gz + dz);
        if (has(0, 0)) {
          if (has(1, 0) || has(-1, 0)) stop.position.z = -4;
          else { stop.rotation.y = Math.PI / 2; stop.position.x = -4; }
        }
        g.add(stop);
      };
    })();

    // ---- Transição suave entre os períodos do dia ----
    (() => {
      const apply = WeatherAndSky.apply.bind(WeatherAndSky);
      WeatherAndSky.apply = name => {
        const src = App.renderer && App.renderer.domElement;
        if (src && App.state.started && name !== App.state.weather) {
          // fotografa a cena atual e a dissolve sobre a nova
          if (App.composer) App.composer.render(); else App.renderer.render(App.scene, App.camera);
          document.getElementById('skyFade')?.remove();
          const c = document.createElement('canvas');
          c.id = 'skyFade'; c.width = src.width; c.height = src.height;
          c.getContext('2d').drawImage(src, 0, 0);
          src.after(c);
          c.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 4000, easing: 'ease-in-out', fill: 'forwards' }).onfinish = () => c.remove();
        }
        apply(name);
      };
    })();

    Object.assign(Config.TOOLS, Services.DEFS);
    // ---- Linhas de ônibus: os pontos (salvos com o projeto) formam um circuito ----
    const Buses = {
      list: [], route: [], sig: '', timer: 0,
      stops() { return PointsSystem.points.filter(p => p.type === 'busstop'); },
      rebuild() {
        const st = this.stops();
        let route = [];
        if (st.length >= 2) {
          for (let i = 0; i < st.length; i++) {
            const a = st[i], b = st[(i + 1) % st.length], leg = Fleet.path([a.gx, a.gz], [b.gx, b.gz]);
            if (!leg) { route = []; break; }
            route.push(...leg);
          }
          route = route.filter((p, i) => !i || String(p) !== String(route[i - 1]));
        }
        const sig = route.join(';');
        if (sig === this.sig) return;
        const hadStops = st.length >= 2;
        this.sig = sig; this.route = route;
        this.list.forEach(bus => App.groups.vehicles.remove(bus.mesh));
        this.list = [];
        if (route.length < 2) {
          if (hadStops) App.toast('🚏 Linha interrompida: ligue todos os pontos por ruas.');
          return;
        }
        const n = Math.min(4, 1 + Math.floor(st.length / 3));
        for (let i = 0; i < n; i++) {
          const mesh = Traffic.createCarMesh(true);
          App.groups.vehicles.add(mesh);
          this.list.push({ mesh, d: i * route.length / n });
        }
        App.toast('🚌 Linha de ônibus em operação!');
      },
      update(dt, rawStep) {
        this.timer -= rawStep;
        if (this.timer <= 0) { this.timer = 1; this.rebuild(); }
        const r = this.route;
        this.list.forEach(bus => {
          bus.d = (bus.d + dt * 0.9) % r.length;
          const i = Math.floor(bus.d), a = App.gridToWorld(...r[i]), b = App.gridToWorld(...r[(i + 1) % r.length]), t = bus.d - i;
          bus.mesh.position.set(a.x + (b.x - a.x) * t, Config.LAND_Y + 0.15, a.z + (b.z - a.z) * t);
          if (a.x !== b.x || a.z !== b.z) bus.mesh.rotation.y = Math.atan2(b.x - a.x, b.z - a.z);
        });
      },
      // cada moradia a até 3 lotes de um ponto ativo paga passagem
      income() {
        if (!this.list.length) return 0;
        const st = this.stops();
        return 30 * Services.tiles().filter(([x, z, c]) => c.building && c.building.type === 'zone_r' && st.some(p => Math.hypot(p.gx - x, p.gz - z) <= 3)).length;
      }
    };
    Config.POINT_TYPES.busstop = { label: 'Ponto de ônibus', icon: '🚏', color: 0xf59e0b, css: 'rgba(217,119,6,0.9)' };
    Config.TOOLS.pt_busstop = { name: 'Ponto de Ônibus', icon: '🚏', cost: 0 };
    Config.CATS.transit.push('pt_busstop');
    (() => {
      const traffic = Traffic.update.bind(Traffic);
      let last = performance.now();
      Traffic.update = dt => {
        traffic(dt);
        const now = performance.now();
        Buses.update(dt, Math.min(0.1, (now - last) / 1000));
        last = now;
      };
      const tick = InfraSim.tickEconomyAndGrowth.bind(InfraSim);
      InfraSim.tickEconomyAndGrowth = () => { if (!App.state.sandbox) App.state.money += Buses.income(); tick(); };
      // demolir também remove o ponto
      const click = App.handlePointerClick.bind(App);
      App.handlePointerClick = (cx, cy, brush) => {
        if (App.state.tool === 'bulldoze') {
          const h = App.pickGrid(cx, cy), p = h && Buses.stops().find(s => s.gx === h.gx && s.gz === h.gz);
          if (p) { PointsSystem.removePoint(p.id); return; }
        }
        click(cx, cy, brush);
      };
    })();

    (() => {
      const ref = document.querySelector('[data-cat="zones"]');
      [['services', '🚨 Serviços'], ['fabs', '🏭 Fábricas']].forEach(([cat, label]) => {
        const b = ref.cloneNode(false); b.dataset.cat = cat; b.textContent = label; b.classList.remove('active'); ref.after(b);
      });
      const production = Materials.computeProduction.bind(Materials);
      Materials.computeProduction = () => {
        const prod = production();
        Services.tiles().forEach(([, , c]) => { const d = c.building && Services.DEFS[c.building.type]; if (d && d.out && c.roadAccess) prod[d.out] += 8; });
        return prod;
      };
      const tick = InfraSim.tickEconomyAndGrowth.bind(InfraSim);
      InfraSim.tickEconomyAndGrowth = () => { Services.tick(); tick(); };
    })();
  