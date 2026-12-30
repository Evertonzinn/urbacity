
    'use strict';

    // Set your Google Form / Tally / Discord / backend endpoint URL here later:
    const EXTERNAL_FEEDBACK_URL = '';

    function escapeHtml(str) {
      return String(str == null ? '' : str)
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;')
        .replace(/'/g, '&#39;');
    }

    const SoundFX = {
      ctx: null,
      muted: false,
      ensure() {
        if (this.muted) return null;
        try {
          if (!this.ctx) {
            const AC = window.AudioContext || window.webkitAudioContext;
            if (!AC) return null;
            this.ctx = new AC();
          }
          if (this.ctx.state === 'suspended') this.ctx.resume();
          return this.ctx;
        } catch (err) { return null; }
      },
      tone(freq, dur, type = 'triangle', gainPeak = 0.08, endFreq = null) {
        const ctx = this.ensure();
        if (!ctx) return;
        try {
          const t = ctx.currentTime;
          const osc = ctx.createOscillator();
          const gain = ctx.createGain();
          osc.type = type;
          osc.frequency.setValueAtTime(freq, t);
          if (endFreq) osc.frequency.exponentialRampToValueAtTime(endFreq, t + dur);
          gain.gain.setValueAtTime(0.0001, t);
          gain.gain.exponentialRampToValueAtTime(gainPeak, t + 0.015);
          gain.gain.exponentialRampToValueAtTime(0.0001, t + dur);
          osc.connect(gain); gain.connect(ctx.destination);
          osc.start(t); osc.stop(t + dur + 0.02);
        } catch (err) {}
      },
      build()      { this.tone(185, 0.11, 'triangle', 0.09, 105); },
      bulldoze()   { this.tone(125, 0.16, 'sawtooth', 0.055, 58); },
      error()      { this.tone(160, 0.09, 'square', 0.04, 130); },
      repair()     { this.tone(440, 0.1, 'sine', 0.07, 660); },
      upgrade()    { this.tone(392, 0.12, 'triangle', 0.07, 587); },
      chime() {
        this.tone(523.25, 0.18, 'triangle', 0.07);
        setTimeout(() => this.tone(659.25, 0.2, 'triangle', 0.07), 90);
        setTimeout(() => this.tone(783.99, 0.28, 'triangle', 0.08), 180);
      },
      toggleXray() { this.tone(300, 0.16, 'sine', 0.05, 520); }
    };

    const I18N = {
      en: {
        views: { surface: '🗺️ Surface', xray: '🚇 X-Ray Sub', power: '⚡ Power', water: '💧 Water & Sewer', traffic: '🚦 Traffic', fiber: '📡 Fiber & 5G' },
        cats: { inspect: '🔍 Inspect', roads: '🛣️ Roads', zones: '🏗️ Zones', power: '⚡ Power', water: '💧 Water', transit: '🚇 Transit', terrain: '🌳 Terrain', points: '📍 Points', bulldoze: '🧨 Bulldoze' },
        tools: {
          inspect: 'Inspect', local: 'Local Street', avenue: 'Avenue', highway: 'Highway / Bridge', vlt: 'Tram Blvd',
          zone_r: 'Residential', zone_c: 'Commercial', zone_i: 'Industrial', park: 'Park / Plaza',
          wind: 'Wind Turbine', substation: 'Substation', watertower: 'Water Tower', treatment: 'Water Plant',
          metrostation: 'Metro Station', tower5g: '5G / Fiber Tower',
          terr_land: 'Raise Land', terr_water: 'Dig Water', terr_tree: 'Plant Tree',
          pt_mission: 'Mission Pt.', pt_spawn: 'Spawn Pt.', pt_zone: 'Build Zone', pt_alert: 'Alert Pt.', pt_poi: 'POI',
          bulldoze: 'Bulldoze'
        },
        startSubtitle: 'Build your city from scratch — surface & 3D underground',
        lblCityName: 'City Name',
        txtPlayCareer: 'Start From Scratch (Career — $85,000)',
        txtPlaySandbox: 'Start From Scratch (Free Sandbox)',
        txtPlayContinue: 'Continue Saved City',
        startHint: 'Starter tip: Draw roads first, add 1 Wind Turbine + 1 Water Tower, then zone R/C/I. Press U to inspect the 6-layer underground X-Ray!',
        sandboxBtn: '∞ Free', missionsBtn: '🎯 Missions', projectBtn: '💾 Project', testBtn: '▶️ Playtest',
        trackerTitle: '🎯 ACTIVE MISSIONS', brush: '🖌️ Brush', emptyOpt: 'New City (Scratch)', villageOpt: 'Starter Village', demoOpt: 'Demo Metropolis'
      },
      pt: {
        views: { surface: '🗺️ Superfície', xray: '🚇 Raio-X Subsolo', power: '⚡ Energia', water: '💧 Água & Esgoto', traffic: '🚦 Tráfego', fiber: '📡 Fibra & 5G' },
        cats: { inspect: '🔍 Inspecionar', roads: '🛣️ Vias', zones: '🏗️ Zonas', power: '⚡ Energia', water: '💧 Água', transit: '🚇 Mobilidade', terrain: '🌳 Terreno', points: '📍 Pontos', bulldoze: '🧨 Demolir' },
        tools: null,
        startSubtitle: 'Construa sua cidade do zero — superfície e subsolo 3D',
        lblCityName: 'Nome da Cidade',
        txtPlayCareer: 'Começar do Zero (Carreira — R$ 85.000)',
        txtPlaySandbox: 'Começar do Zero (Modo Livre / Sandbox)',
        txtPlayContinue: 'Continuar Cidade Salva',
        startHint: 'Dica inicial: Trace ruas primeiro, adicione 1 Turbina Eólica + 1 Caixa d\'Água e zoneie áreas R/C/I. Aperte U para ver o subsolo em Raio-X!',
        sandboxBtn: '∞ Livre', missionsBtn: '🎯 Missões', projectBtn: '💾 Projeto', testBtn: '▶️ Testar',
        trackerTitle: '🎯 MISSÕES ATIVAS', brush: '🖌️ Pincel', emptyOpt: 'Nova Cidade (Zero)', villageOpt: 'Vila Inicial', demoOpt: 'Metrópole Demo'
      },
      toolName(key) {
        if (typeof App !== 'undefined' && App.state.lang === 'en' && this.en.tools[key]) return this.en.tools[key];
        return (Config.TOOLS[key] && Config.TOOLS[key].name) || key;
      },
      apply(lang) {
        App.state.lang = lang;
        const d = this[lang] || this.pt;
        document.getElementById('btnLang').textContent = lang === 'en' ? 'EN' : 'PT';
        document.getElementById('startSubtitle').textContent = d.startSubtitle;
        document.getElementById('lblCityName').textContent = d.lblCityName;
        document.getElementById('txtPlayCareer').textContent = d.txtPlayCareer;
        document.getElementById('txtPlaySandbox').textContent = d.txtPlaySandbox;
        document.getElementById('txtPlayContinue').textContent = d.txtPlayContinue;
        document.getElementById('startHint').textContent = d.startHint;
        document.getElementById('btnSandbox').textContent = d.sandboxBtn;
        document.getElementById('btnMissionsModal').textContent = d.missionsBtn;
        document.getElementById('btnProjectModal').textContent = d.projectBtn;
        document.getElementById('btnStartPlaytest').textContent = d.testBtn;
        const tt = document.querySelector('#missionTracker span');
        if (tt) tt.textContent = d.trackerTitle;
        document.querySelectorAll('.view-btn').forEach(b => {
          const v = b.dataset.view;
          if (d.views[v]) b.innerHTML = v === 'xray' ? `${d.views[v]} <span class="ml-auto text-[8px] opacity-70">U</span>` : d.views[v];
        });
        document.querySelectorAll('.cat-btn').forEach(b => {
          if (d.cats[b.dataset.cat]) b.textContent = d.cats[b.dataset.cat];
        });
        const ps = document.getElementById('presetSelect');
        if (ps && ps.options.length >= 3) {
          ps.options[0].textContent = d.emptyOpt;
          ps.options[1].textContent = d.villageOpt;
          ps.options[2].textContent = d.demoOpt;
        }
        App.syncSandboxBtn();
        InfraSim.recompute();
        App.renderSubBar(App.state.cat);
      }
    };

    // =========================================================================
    // 1. CONFIGURATION, TOOLS, MATERIALS & CONSTANTS
    // =========================================================================
    const Config = {
      GRID: 34,
      CELL: 10,
      LAND_Y: 0,
      WATER_Y: -1.15,
      STRATA_DEPTH: 11.5,
      CAREER_START_MONEY: 85000,
      CAREER_START_MATS: { wood: 60, concrete: 70, steel: 35, glass: 25 },
      TAX_RATES: [
        { rate: 6,  label: 'Baixo (6%)',  demandMod: 14 },
        { rate: 9,  label: 'Normal (9%)', demandMod: 0  },
        { rate: 13, label: 'Alto (13%)',  demandMod: -16 }
      ],
      CATS: {
        inspect: [],
        roads: ['local', 'avenue', 'highway', 'vlt'],
        zones: ['zone_r', 'zone_c', 'zone_i', 'park'],
        power: ['wind', 'substation'],
        water: ['watertower', 'treatment'],
        transit: ['metrostation', 'tower5g'],
        terrain: ['terr_land', 'terr_water', 'terr_tree'],
        points: ['pt_mission', 'pt_spawn', 'pt_zone', 'pt_alert', 'pt_poi'],
        bulldoze: ['bulldoze']
      },
      TOOLS: {
        inspect:      { name: 'Inspecionar',      icon: '🔍', cost: 0 },
        local:        { name: 'Rua Local',        icon: '🛣️', cost: 80,    maint: 4,   lanes: 2, desc: 'Postes, fiação, hidrantes' },
        avenue:       { name: 'Avenida Urbana',   icon: '🛤️', cost: 180,   maint: 8,   lanes: 4, desc: 'Ciclovia vermelha, ônibus, semáforo' },
        highway:      { name: 'Via Expressa',     icon: '🌉', cost: 340,   maint: 15,  lanes: 6, desc: 'Barreira Jersey / Ponte estaiada' },
        vlt:          { name: 'Boulevard VLT',    icon: '🚊', cost: 280,   maint: 12,  lanes: 2, desc: 'Trilhos, catenária e bonde' },
        zone_r:       { name: 'Residencial',      icon: '🏠', cost: 250,   maint: 2,   pop: 45 },
        zone_c:       { name: 'Comercial',        icon: '🏢', cost: 380,   maint: 4,   pop: 22 },
        zone_i:       { name: 'Industrial',       icon: '🏭', cost: 420,   maint: 6,   pop: 18 },
        park:         { name: 'Praça / Parque',   icon: '🌳', cost: 160,   maint: 3 },
        wind:         { name: 'Turbina Eólica',   icon: '🌬️', cost: 1800,  maint: 24,  mw: 85 },
        substation:   { name: 'Subestação',       icon: '⚡', cost: 950,   maint: 12,  mw: 35 },
        watertower:   { name: 'Caixa d\'Água',    icon: '🗼', cost: 1400,  maint: 18,  wCap: 120 },
        treatment:    { name: 'ETA / ETE',        icon: '💧', cost: 2200,  maint: 30,  wCap: 180 },
        metrostation: { name: 'Estação Metrô',    icon: '🚇', cost: 2600,  maint: 35 },
        tower5g:      { name: 'Torre 5G / Fibra', icon: '📡', cost: 1100,  maint: 14 },
        terr_land:    { name: 'Aterrar',          icon: '🟫', cost: 60 },
        terr_water:   { name: 'Escavar Água',     icon: '🌊', cost: 80 },
        terr_tree:    { name: 'Plantar Árvore',   icon: '🌲', cost: 25 },
        pt_mission:   { name: 'Pt. Missão',       icon: '🎯', cost: 0 },
        pt_spawn:     { name: 'Pt. Início',       icon: '🚩', cost: 0 },
        pt_zone:      { name: 'Área de Obra',     icon: '📐', cost: 0 },
        pt_alert:     { name: 'Alerta / Teste',   icon: '⚠️', cost: 0 },
        pt_poi:       { name: 'Interesse',        icon: '⭐', cost: 0 },
        bulldoze:     { name: 'Demolir',          icon: '🧨', cost: 20 }
      },
      ROAD_ORDER: ['local', 'avenue', 'highway', 'vlt'],
      POINT_TYPES: {
        mission: { label: 'Missão',    icon: '🎯', color: 0x6366f1, css: 'rgba(79,70,229,0.9)' },
        spawn:   { label: 'Início',    icon: '🚩', color: 0x10b981, css: 'rgba(5,150,105,0.9)' },
        zone:    { label: 'Obra',      icon: '📐', color: 0xf59e0b, css: 'rgba(217,119,6,0.9)' },
        alert:   { label: 'Alerta',    icon: '⚠️', color: 0xef4444, css: 'rgba(220,38,38,0.9)' },
        poi:     { label: 'Interesse', icon: '⭐', color: 0x0ea5e9, css: 'rgba(2,132,199,0.9)' }
      },
      MATERIALS: {
        wood:     { name: 'Madeira',  icon: '🪵', unitCost: 55,  color: 'text-amber-300' },
        concrete: { name: 'Concreto', icon: '🧱', unitCost: 85,  color: 'text-slate-200' },
        steel:    { name: 'Aço',      icon: '🔩', unitCost: 135, color: 'text-sky-300' },
        glass:    { name: 'Vidro',    icon: '🪟', unitCost: 155, color: 'text-cyan-200' }
      },
      UPGRADE_COSTS: {
        zone_r: {
          2: { wood: 14, concrete: 18, steel: 6,  glass: 4  },
          3: { wood: 10, concrete: 34, steel: 22, glass: 18 }
        },
        zone_c: {
          2: { wood: 8,  concrete: 24, steel: 16, glass: 14 },
          3: { wood: 6,  concrete: 42, steel: 34, glass: 32 }
        },
        zone_i: {
          2: { wood: 12, concrete: 28, steel: 22, glass: 6  },
          3: { wood: 8,  concrete: 40, steel: 36, glass: 10 }
        }
      }
    };

    // =========================================================================
    // 2. PROCEDURAL MULTI-CHANNEL PBR TEXTURES
    // =========================================================================
    const Textures = {
      cache: {},

      make(size, drawFn, repeat = 1, isColor = true) {
        const cv = document.createElement('canvas');
        cv.width = cv.height = size;
        const ctx = cv.getContext('2d');
        drawFn(ctx, size);
        const tex = new THREE.CanvasTexture(cv);
        tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
        if (repeat !== 1) tex.repeat.set(repeat, repeat);
        tex.anisotropy = 4;
        if (isColor) tex.encoding = THREE.sRGBEncoding;
        tex.needsUpdate = true;
        return tex;
      },

      init() {
        // Grass albedo & micro-relief bump
        this.cache.grassAlbedo = this.make(256, (ctx, s) => {
          ctx.fillStyle = '#4e7c44';
          ctx.fillRect(0, 0, s, s);
          for (let i = 0; i < 3200; i++) {
            const v = Math.floor(Math.random() * 28);
            ctx.fillStyle = `rgb(${64 + v},${112 + v},${52 + Math.floor(v * 0.7)})`;
            ctx.fillRect(Math.random() * s, Math.random() * s, 2 + Math.random() * 3, 2 + Math.random() * 3);
          }
          ctx.fillStyle = 'rgba(130,175,92,0.16)';
          for (let i = 0; i < 20; i++) {
            ctx.beginPath();
            ctx.arc(Math.random() * s, Math.random() * s, 10 + Math.random() * 24, 0, Math.PI * 2);
            ctx.fill();
          }
        }, 1);

        this.cache.grassBump = this.make(128, (ctx, s) => {
          ctx.fillStyle = '#808080'; ctx.fillRect(0, 0, s, s);
          for (let i = 0; i < 1600; i++) {
            const v = 90 + Math.floor(Math.random() * 85);
            ctx.fillStyle = `rgb(${v},${v},${v})`;
            ctx.fillRect(Math.random() * s, Math.random() * s, 2, 2);
          }
        }, 1, false);

        // Sidewalk concrete pavers & bump
        this.cache.sidewalk = this.make(128, (ctx, s) => {
          ctx.fillStyle = '#b4bcc8'; ctx.fillRect(0, 0, s, s);
          for (let i = 0; i < 700; i++) {
            const v = 165 + Math.floor(Math.random() * 32);
            ctx.fillStyle = `rgba(${v},${v + 2},${v + 5},0.35)`;
            ctx.fillRect(Math.random() * s, Math.random() * s, 2, 2);
          }
          ctx.strokeStyle = 'rgba(71,85,105,0.45)'; ctx.lineWidth = 2;
          for (let p = 0; p <= s; p += 32) {
            ctx.beginPath(); ctx.moveTo(p, 0); ctx.lineTo(p, s); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(0, p); ctx.lineTo(s, p); ctx.stroke();
          }
        }, 2);

        this.cache.sidewalkBump = this.make(128, (ctx, s) => {
          ctx.fillStyle = '#b0b0b0'; ctx.fillRect(0, 0, s, s);
          ctx.strokeStyle = '#383838'; ctx.lineWidth = 2;
          for (let p = 0; p <= s; p += 32) {
            ctx.beginPath(); ctx.moveTo(p, 0); ctx.lineTo(p, s); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(0, p); ctx.lineTo(s, p); ctx.stroke();
          }
        }, 2, false);

        // Asphalt aggregate bump
        this.cache.asphaltBump = this.make(128, (ctx, s) => {
          ctx.fillStyle = '#7c7c7c'; ctx.fillRect(0, 0, s, s);
          for (let i = 0; i < 2400; i++) {
            const v = 88 + Math.floor(Math.random() * 90);
            ctx.fillStyle = `rgb(${v},${v},${v})`;
            ctx.fillRect(Math.random() * s, Math.random() * s, 1.5, 1.5);
          }
        }, 1, false);

        // Multi-tier road textures (straight & intersection)
        this.cache.roads = {};
        ['local', 'avenue', 'highway', 'vlt'].forEach(t => {
          this.cache.roads[t] = this.makeRoadTex(t, false);
          this.cache.roads[t + '_int'] = this.makeRoadTex(t, true);
        });

        // Multi-channel PBR Facades
        this.cache.facRes = this.makeFacade('#dce3ec', '#6b7b90', 4, 6, 0.58, true);
        this.cache.facCom = this.makeFacade('#2b5282', '#60a5fa', 6, 10, 0.70, false);
        this.cache.facInd = this.makeFacade('#5b6a7d', '#3e4c5e', 4, 3, 0.38, true);

        // Exposed Brick Masonry (townhouses & factories)
        this.cache.brick = this.make(256, (ctx, s) => {
          ctx.fillStyle = '#9ca3af'; ctx.fillRect(0, 0, s, s);
          const bh = 16, bw = 32;
          for (let y = 0; y < s; y += bh) {
            const off = (y / bh) % 2 === 0 ? 0 : bw / 2;
            for (let x = -bw; x < s + bw; x += bw) {
              const r = 132 + Math.floor(Math.random() * 28);
              const g = 64 + Math.floor(Math.random() * 20);
              const b = 50 + Math.floor(Math.random() * 14);
              ctx.fillStyle = `rgb(${r},${g},${b})`;
              ctx.fillRect(x + off + 1.5, y + 1.5, bw - 3, bh - 3);
            }
          }
        }, 2);

        // Terracotta Shingle Roof (residential houses)
        this.cache.roofTile = this.make(256, (ctx, s) => {
          ctx.fillStyle = '#7c2d12'; ctx.fillRect(0, 0, s, s);
          for (let y = 0; y < s; y += 16) {
            const off = (y / 16) % 2 === 0 ? 0 : 10;
            for (let x = -10; x < s + 10; x += 20) {
              const v = Math.floor(Math.random() * 24);
              ctx.fillStyle = `rgb(${148 + v},${54 + Math.floor(v * 0.4)},${24 + Math.floor(v * 0.25)})`;
              ctx.fillRect(x + off + 1, y + 1, 18, 13);
              ctx.fillStyle = 'rgba(0,0,0,0.22)';
              ctx.fillRect(x + off + 1, y + 13, 18, 3);
            }
          }
        }, 2);

        // Architectural Poured Concrete Panels & Rooftop Gravel
        this.cache.concreteSlab = this.make(256, (ctx, s) => {
          ctx.fillStyle = '#9aa3af'; ctx.fillRect(0, 0, s, s);
          for (let i = 0; i < 2400; i++) {
            const v = 135 + Math.floor(Math.random() * 34);
            ctx.fillStyle = `rgba(${v},${v + 2},${v + 6},0.35)`;
            ctx.fillRect(Math.random() * s, Math.random() * s, 3, 3);
          }
          ctx.strokeStyle = 'rgba(51,65,85,0.45)'; ctx.lineWidth = 2;
          for (let p = 0; p <= s; p += 64) {
            ctx.beginPath(); ctx.moveTo(p, 0); ctx.lineTo(p, s); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(0, p); ctx.lineTo(s, p); ctx.stroke();
          }
          ctx.fillStyle = 'rgba(30,41,59,0.5)';
          for (let y = 16; y < s; y += 64) for (let x = 16; x < s; x += 64) {
            ctx.beginPath(); ctx.arc(x, y, 2, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(x + 32, y, 2, 0, Math.PI * 2); ctx.fill();
          }
        });

        this.cache.rooftopGravel = this.make(256, (ctx, s) => {
          ctx.fillStyle = '#3e4652'; ctx.fillRect(0, 0, s, s);
          for (let i = 0; i < 3800; i++) {
            const v = 45 + Math.floor(Math.random() * 52);
            ctx.fillStyle = `rgb(${v},${v + 3},${v + 8})`;
            ctx.fillRect(Math.random() * s, Math.random() * s, 2, 2);
          }
        }, 2);

        this.cache.corrugatedBump = this.make(128, (ctx, s) => {
          for (let x = 0; x < s; x += 8) {
            const g = ctx.createLinearGradient(x, 0, x + 8, 0);
            g.addColorStop(0, '#505050'); g.addColorStop(0.5, '#d8d8d8'); g.addColorStop(1, '#505050');
            ctx.fillStyle = g; ctx.fillRect(x, 0, 8, s);
          }
        }, 2, false);
      },

      makeRoadTex(type, isInt) {
        return this.make(256, (ctx, s) => {
          ctx.fillStyle = type === 'highway' ? '#3d4554' : (type === 'vlt' ? '#4f5766' : '#454e5d');
          ctx.fillRect(0, 0, s, s);
          for (let i = 0; i < 2000; i++) {
            const v = 56 + Math.floor(Math.random() * 36);
            ctx.fillStyle = `rgba(${v},${v + 4},${v + 12},0.34)`;
            ctx.fillRect(Math.random() * s, Math.random() * s, 2, 2);
          }

          if (type === 'local') {
            ctx.fillStyle = '#b4bcc8';
            ctx.fillRect(0, 0, 32, s); ctx.fillRect(s - 32, 0, 32, s);
            ctx.fillStyle = '#cbd5e1';
            ctx.fillRect(30, 0, 4, s); ctx.fillRect(s - 34, 0, 4, s);
            if (!isInt) {
              ctx.fillStyle = '#facc15';
              for (let y = 14; y < s; y += 44) ctx.fillRect(s / 2 - 3, y, 6, 24);
              ctx.fillStyle = '#2a3342';
              ctx.beginPath(); ctx.arc(s * 0.65, s * 0.5, 9, 0, Math.PI * 2); ctx.fill();
              ctx.strokeStyle = '#64748b'; ctx.lineWidth = 2; ctx.stroke();
            }
          } else if (type === 'avenue') {
            ctx.fillStyle = '#b8c1ce';
            ctx.fillRect(0, 0, 24, s); ctx.fillRect(s - 24, 0, 24, s);
            ctx.fillStyle = '#b9384a';
            ctx.fillRect(24, 0, 22, s); ctx.fillRect(s - 46, 0, 22, s);
            ctx.fillStyle = '#f8fafc';
            ctx.fillRect(46, 0, 3, s); ctx.fillRect(s - 49, 0, 3, s);
            if (!isInt) {
              ctx.fillStyle = '#facc15';
              ctx.fillRect(s / 2 - 5, 0, 3.5, s); ctx.fillRect(s / 2 + 1.5, 0, 3.5, s);
              ctx.fillStyle = '#e2e8f0';
              for (let y = 12; y < s; y += 48) {
                ctx.fillRect(88, y, 4, 24); ctx.fillRect(s - 92, y, 4, 24);
              }
              ctx.fillStyle = '#1e293b';
              ctx.fillRect(49, 60, 8, 18); ctx.fillRect(s - 57, 178, 8, 18);
            }
          } else if (type === 'highway') {
            ctx.fillStyle = '#facc15';
            ctx.fillRect(10, 0, 4, s); ctx.fillRect(s - 14, 0, 4, s);
            ctx.fillStyle = '#94a3b8';
            ctx.fillRect(s / 2 - 7, 0, 14, s);
            ctx.fillStyle = '#e2e8f0';
            if (!isInt) {
              for (let y = 10; y < s; y += 42) {
                ctx.fillRect(58, y, 4, 22);
                ctx.fillRect(s - 62, y, 4, 22);
              }
            }
          } else if (type === 'vlt') {
            ctx.fillStyle = '#c2cbd6';
            ctx.fillRect(0, 0, 36, s); ctx.fillRect(s - 36, 0, 36, s);
            ctx.fillStyle = '#626c7d';
            ctx.fillRect(36, 0, s - 72, s);
            ctx.fillStyle = '#334155';
            for (let y = 0; y < s; y += 16) ctx.fillRect(36, y, s - 72, 2);
            [86, 114, 142, 170].forEach(rx => {
              ctx.fillStyle = '#cbd5e1'; ctx.fillRect(rx - 2, 0, 4, s);
              ctx.fillStyle = '#1e293b'; ctx.fillRect(rx - 4, 0, 2, s);
            });
          }

          if (isInt) {
            ctx.fillStyle = 'rgba(248,250,252,0.88)';
            for (let x = 52; x < s - 52; x += 22) {
              ctx.fillRect(x, 12, 12, 26);
              ctx.fillRect(x, s - 38, 12, 26);
            }
            for (let y = 52; y < s - 52; y += 22) {
              ctx.fillRect(12, y, 26, 12);
              ctx.fillRect(s - 38, y, 26, 12);
            }
          }
        });
      },

      makeFacade(wallHex, winHex, cols, rows, litChance, warmBias) {
        const w = 256, h = 256;
        const cA = document.createElement('canvas'); cA.width = cA.height = w;
        const cB = document.createElement('canvas'); cB.width = cB.height = w;
        const cR = document.createElement('canvas'); cR.width = cR.height = w;
        const cE = document.createElement('canvas'); cE.width = cE.height = w;

        const a = cA.getContext('2d');
        const b = cB.getContext('2d');
        const r = cR.getContext('2d');
        const e = cE.getContext('2d');

        a.fillStyle = wallHex; a.fillRect(0, 0, w, h);
        b.fillStyle = '#d0d0d0'; b.fillRect(0, 0, w, h);
        r.fillStyle = '#d8d8d8'; r.fillRect(0, 0, w, h);
        e.fillStyle = '#000000'; e.fillRect(0, 0, w, h);

        const cw = w / cols, ch = h / rows;
        for (let row = 0; row < rows; row++) {
          const y = row * ch;
          a.fillStyle = 'rgba(15,23,42,0.12)';
          a.fillRect(0, y, w, 3);
          for (let col = 0; col < cols; col++) {
            const x = col * cw;
            const padX = cw * 0.16, padY = ch * 0.18;
            const ww = cw - padX * 2, wh = ch - padY * 2;
            const lit = Math.random() < litChance;
            a.fillStyle = winHex;
            a.fillRect(x + padX, y + padY, ww, wh);
            a.fillStyle = 'rgba(255,255,255,0.28)';
            a.fillRect(x + padX, y + padY, ww * 0.45, wh);
            b.fillStyle = '#383838';
            b.fillRect(x + padX, y + padY, ww, wh);
            r.fillStyle = '#222222';
            r.fillRect(x + padX, y + padY, ww, wh);
            if (lit) {
              e.fillStyle = warmBias
                ? (Math.random() < 0.78 ? '#ffd38a' : '#fef08a')
                : (Math.random() < 0.55 ? '#93c5fd' : '#ffe4b5');
              e.fillRect(x + padX + 1, y + padY + 1, ww - 2, wh - 2);
            }
          }
        }

        const makeT = (cv, srgb) => {
          const t = new THREE.CanvasTexture(cv);
          t.wrapS = t.wrapT = THREE.RepeatWrapping;
          t.anisotropy = 4;
          if (srgb) t.encoding = THREE.sRGBEncoding;
          return t;
        };
        return {
          albedo: makeT(cA, true),
          bump: makeT(cB, false),
          rough: makeT(cR, false),
          emissive: makeT(cE, true)
        };
      }
    };

    // =========================================================================
    // 3. SAFE ATMOSPHERIC SKY & OCEAN SHADERS (NaN-GUARDED)
    // =========================================================================
    const Shaders = {
      uLinear: { value: 0 },
      skyUniforms: {
        uSunDir: { value: new THREE.Vector3(0.55, 0.32, -0.75).normalize() },
        uZenith: { value: new THREE.Color(0x2a5c9a) },
        uHorizon: { value: new THREE.Color(0xf4b27d) },
        uGround: { value: new THREE.Color(0x475569) },
        uSunColor: { value: new THREE.Color(0xffdca0) }
      },
      waterUniforms: {
        uTime: { value: 0 },
        uSunDir: { value: new THREE.Vector3(0.55, 0.32, -0.75).normalize() },
        uDeep: { value: new THREE.Color(0x0b4f7a) },
        uShallow: { value: new THREE.Color(0x22a6b3) },
        uSky: { value: new THREE.Color(0xcde6f5) }
      },

      createSkyMat() {
        return new THREE.ShaderMaterial({
          side: THREE.BackSide,
          depthWrite: false,
          uniforms: Object.assign(this.skyUniforms, { uLinear: this.uLinear }),
          vertexShader: `
            varying vec3 vDir;
            void main() {
              vec4 wp = modelMatrix * vec4(position, 1.0);
              vDir = normalize(position);
              gl_Position = projectionMatrix * viewMatrix * wp;
            }
          `,
          fragmentShader: `
            uniform vec3 uSunDir, uZenith, uHorizon, uGround, uSunColor;
            varying vec3 vDir;
            uniform float uLinear;
            void main() {
              vec3 d = normalize(vDir);
              float h = clamp(d.y, 0.0, 1.0);
              float t = pow(max(1.0 - h, 0.0001), 2.35);
              vec3 sky = mix(uZenith, uHorizon, t);
              if (d.y < 0.0) {
                sky = mix(uHorizon, uGround, clamp(-d.y * 4.0, 0.0, 1.0));
              }
              float sDot = max(dot(d, normalize(uSunDir)), 0.0);
              float halo = pow(max(sDot, 0.0001), 16.0) * 0.38;
              float disk = smoothstep(0.9965, 0.9992, sDot) * 1.45;
              vec3 col = sky + uSunColor * (halo + disk);
              gl_FragColor = vec4(mix(col, pow(max(col, 0.0), vec3(2.2)), uLinear), 1.0);
            }
          `
        });
      },

      createWaterMat() {
        return new THREE.ShaderMaterial({
          transparent: true,
          uniforms: Object.assign(this.waterUniforms, { uLinear: this.uLinear }),
          vertexShader: `
            uniform float uTime;
            varying vec3 vWp;
            void main() {
              vec4 wp = modelMatrix * vec4(position, 1.0);
              wp.y += sin(wp.x * 0.16 + uTime * 1.45) * 0.08 + cos(wp.z * 0.18 + uTime * 1.15) * 0.08;
              vWp = wp.xyz;
              gl_Position = projectionMatrix * viewMatrix * wp;
            }
          `,
          fragmentShader: `
            uniform float uTime, uLinear;
            uniform vec3 uSunDir, uDeep, uShallow, uSky;
            varying vec3 vWp;
            void main() {
              float nx = cos(vWp.x * 0.35 + uTime * 1.6) * 0.06 + sin(vWp.z * 0.55 - uTime * 1.2) * 0.04;
              float nz = sin(vWp.z * 0.38 + uTime * 1.4) * 0.06 + cos(vWp.x * 0.52 + uTime * 1.1) * 0.04;
              vec3 N = normalize(vec3(nx, 1.0, nz));
              vec3 V = normalize(cameraPosition - vWp);
              float fr = pow(max(1.0 - max(dot(N, V), 0.0), 0.0001), 2.8);

              float riverProx = clamp(1.0 - abs(vWp.x - 40.0) * 0.055, 0.0, 1.0);
              float coastProx = smoothstep(55.0, 72.0, vWp.z);
              vec3 baseCol = mix(uDeep, uShallow, clamp(0.28 + riverProx * 0.52 + (1.0 - coastProx) * 0.15, 0.0, 1.0));
              vec3 col = mix(baseCol, uSky, clamp(fr * 0.58, 0.0, 0.72));

              vec3 H = normalize(normalize(uSunDir) + V);
              float spec = pow(max(dot(N, H), 0.0001), 96.0) * 1.5;
              col += vec3(1.0, 0.90, 0.72) * spec;

              float w1 = sin(vWp.x * 0.19 + vWp.z * 0.11 + uTime * 1.35);
              float w2 = cos(vWp.x * 0.09 - vWp.z * 0.24 + uTime * 1.05);
              float crest = smoothstep(1.25, 1.85, w1 + w2) * 0.22;
              float shoreBand = smoothstep(56.0, 62.0, vWp.z) * (1.0 - smoothstep(63.0, 69.0, vWp.z));
              float shoreWave = smoothstep(0.35, 0.85, sin(vWp.z * 0.85 - uTime * 2.2 + sin(vWp.x * 0.18) * 1.6));
              col = mix(col, vec3(0.92, 0.97, 1.0), clamp(crest + shoreBand * shoreWave * 0.42, 0.0, 0.65));

              gl_FragColor = vec4(mix(col, pow(max(col, 0.0), vec3(2.2)), uLinear), 0.88);
            }
          `
        });
      }
    };

    // =========================================================================
    // 4. LIGHTING, SAFE PMREM ENVIRONMENT & WEATHER SYSTEM
    // =========================================================================
    const Glow = {
      hl: new THREE.MeshBasicMaterial({ color: 0xfef9c3, toneMapped: false }),
      tl: new THREE.MeshBasicMaterial({ color: 0xef4444, toneMapped: false }),
      beacon: new THREE.MeshBasicMaterial({ color: 0xfef08a, toneMapped: false }),
      // força e limiar do bloom por clima
      bloom: { day: [0.03, 1.4], golden: [0.04, 1.4], night: [0.18, 1.1], rain: [0.08, 1.25] },
      apply(name, lampInt) {
        this.hl.color.setHex(0xfef9c3).multiplyScalar(1 + lampInt * 1.4);
        this.tl.color.setHex(0xef4444).multiplyScalar(1 + lampInt * 1.2);
        this.beacon.color.setHex(0xfef08a).multiplyScalar(1 + lampInt * 1.8);
        if (App.bloomPass) {
          const [strength, threshold] = this.bloom[name] || this.bloom.golden;
          App.bloomPass.strength = strength;
          App.bloomPass.threshold = threshold;
        }
      }
    };

    // Céu HDRI (Poly Haven, CC0): tenta a pasta assets/ e depois o site; se falhar, fica o céu procedural
    const Hdri = {
      files: { day: 'kloofendal_48d_partly_cloudy_puresky', golden: 'kloppenheim_06_puresky', night: 'kloppenheim_02_puresky', rain: 'kloofendal_overcast_puresky' },
      level: { day: 0.6, golden: 0.5, night: 1.0, rain: 0.7 },
      cache: {}, sky: null, fallback: null, current: 'golden',
      apply(name) {
        this.current = name;
        if (!this.sky || !THREE.RGBELoader) return;
        const hit = this.cache[name];
        if (hit && hit.tex) return this.use(name, hit);
        this.sky.material = this.fallback;
        if (hit) return;
        this.cache[name] = {};
        const file = this.files[name] + '_1k.hdr';
        const urls = ['https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/1k/' + file];
        if (location.protocol !== 'file:') urls.unshift('assets/' + file);
        const load = i => {
          if (i >= urls.length) return console.warn('HDRI indisponível:', file);
          new THREE.RGBELoader().load(urls[i], tex => {
            tex.mapping = THREE.EquirectangularReflectionMapping;
            const c = this.cache[name];
            c.env = WeatherAndSky.pmrem.fromEquirectangular(tex).texture;
            c.tex = tex;
            c.mat = new THREE.MeshBasicMaterial({ map: tex, side: THREE.BackSide, fog: false, depthWrite: false });
            c.mat.color.setScalar(this.level[name]);
            if (this.current === name) this.use(name, c);
          }, undefined, () => load(i + 1));
        };
        load(0);
      },
      use(name, c) {
        this.sky.material = c.mat;
        App.scene.environment = c.env;
        // o HDRI passa a iluminar; reduz as luzes artificiais de preenchimento
        const p = WeatherAndSky.presets[name];
        App.ambLight.intensity = p.ambInt * (name === 'night' ? 0.5 : 0.1);
        App.hemiLight.intensity = p.hemiInt * (name === 'night' ? 0.5 : 0.15);
        App.sunLight.intensity = p.sunInt * (name === 'golden' ? 0.45 : 0.6);
        App.renderer.toneMappingExposure = ({ night: 0.85, golden: 0.52, day: 0.65, rain: 0.65 })[name];
      }
    };

    const WeatherAndSky = {
      presets: {
        day: {
          zenith: 0x2563eb, horizon: 0xbae6fd, ground: 0x64748b, sunColor: 0xfffbeb,
          sunDir: [0.45, 0.72, 0.52], sunInt: 1.45, fillInt: 0.65, hemiSky: 0xdbeafe, hemiGnd: 0x5c7c4e, hemiInt: 0.85,
          ambColor: 0xffffff, ambInt: 0.42, fog: 0xc2e2f9, fogNear: 190, fogFar: 620,
          waterDeep: 0x0b5d8f, waterShallow: 0x22b8cf, skyRefl: 0xbae6fd,
          emissiveInt: 0.18, lampInt: 0.0, rainOpacity: 0.0, envTop: '#5fa4f5', envMid: '#d5eefc', envBot: '#60785a'
        },
        golden: {
          zenith: 0x2a528a, horizon: 0xf4b27d, ground: 0x475569, sunColor: 0xffd194,
          sunDir: [0.62, 0.34, 0.70], sunInt: 1.55, fillInt: 0.62, hemiSky: 0xfed7aa, hemiGnd: 0x54684a, hemiInt: 0.78,
          ambColor: 0xffe8cc, ambInt: 0.38, fog: 0xe6be9e, fogNear: 175, fogFar: 580,
          waterDeep: 0x0b4b75, waterShallow: 0x259fb0, skyRefl: 0xf7c59f,
          emissiveInt: 0.62, lampInt: 0.45, rainOpacity: 0.0, envTop: '#4f7bb5', envMid: '#f6c298', envBot: '#4c5749'
        },
        night: {
          zenith: 0x0f1b38, horizon: 0x273f6e, ground: 0x1e293b, sunColor: 0xa5c4ff,
          sunDir: [-0.45, 0.60, -0.55], sunInt: 0.82, fillInt: 0.58, hemiSky: 0x6b8fd4, hemiGnd: 0x2d3f5e, hemiInt: 0.82,
          ambColor: 0x5a74a8, ambInt: 0.52, fog: 0x1b2d52, fogNear: 185, fogFar: 600,
          waterDeep: 0x0d2b52, waterShallow: 0x18557d, skyRefl: 0x3b5c99,
          emissiveInt: 1.35, lampInt: 1.0, rainOpacity: 0.0, envTop: '#1f3668', envMid: '#48689e', envBot: '#24304a'
        },
        rain: {
          zenith: 0x334155, horizon: 0x64748b, ground: 0x334155, sunColor: 0xcbd5e1,
          sunDir: [0.35, 0.62, 0.45], sunInt: 0.92, fillInt: 0.58, hemiSky: 0x94a3b8, hemiGnd: 0x475569, hemiInt: 0.86,
          ambColor: 0x94a3b8, ambInt: 0.45, fog: 0x6b7c93, fogNear: 145, fogFar: 460,
          waterDeep: 0x1a3e57, waterShallow: 0x2d6a7a, skyRefl: 0x94a3b8,
          emissiveInt: 0.85, lampInt: 0.72, rainOpacity: 0.62, envTop: '#4e5d70', envMid: '#8a99ad', envBot: '#414c59'
        }
      },
      pmrem: null,
      envTarget: null,
      rainSystem: null,

      initRain() {
        const count = 1100;
        const pos = new Float32Array(count * 3);
        for (let i = 0; i < count; i++) {
          pos[i * 3] = (Math.random() - 0.5) * 240;
          pos[i * 3 + 1] = Math.random() * 110;
          pos[i * 3 + 2] = (Math.random() - 0.5) * 240;
        }
        const geo = new THREE.BufferGeometry();
        geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
        const mat = new THREE.PointsMaterial({ color: 0xcbe4ff, size: 0.9, transparent: true, opacity: 0, depthWrite: false });
        this.rainSystem = new THREE.Points(geo, mat);
        App.groups.rain.add(this.rainSystem);
      },

      updateSafeEnvironment(p) {
        try {
          if (!this.pmrem) {
            this.pmrem = new THREE.PMREMGenerator(App.renderer);
            this.pmrem.compileEquirectangularShader();
          }
          const cv = document.createElement('canvas');
          cv.width = 128; cv.height = 64;
          const ctx = cv.getContext('2d');
          const grad = ctx.createLinearGradient(0, 0, 0, 64);
          grad.addColorStop(0.0, p.envTop);
          grad.addColorStop(0.48, p.envMid);
          grad.addColorStop(0.54, p.envMid);
          grad.addColorStop(1.0, p.envBot);
          ctx.fillStyle = grad;
          ctx.fillRect(0, 0, 128, 64);

          const eqTex = new THREE.CanvasTexture(cv);
          eqTex.mapping = THREE.EquirectangularReflectionMapping;
          eqTex.encoding = THREE.sRGBEncoding;
          const nextTarget = this.pmrem.fromEquirectangular(eqTex);
          eqTex.dispose();

          const gl = App.renderer.getContext();
          if (gl && gl.getError() !== gl.NO_ERROR) {
            App.scene.environment = null;
          } else {
            if (this.envTarget) this.envTarget.dispose();
            this.envTarget = nextTarget;
            App.scene.environment = nextTarget.texture;
          }
        } catch (err) {
          console.warn('Environment fallback:', err);
          App.scene.environment = null;
        }
      },

      apply(name) {
        const p = this.presets[name] || this.presets.golden;
        App.state.weather = name;
        document.querySelectorAll('.weather-btn').forEach(b => b.classList.toggle('active', b.dataset.weather === name));

        Shaders.skyUniforms.uZenith.value.setHex(p.zenith);
        Shaders.skyUniforms.uHorizon.value.setHex(p.horizon);
        Shaders.skyUniforms.uGround.value.setHex(p.ground);
        Shaders.skyUniforms.uSunColor.value.setHex(p.sunColor);
        const sd = new THREE.Vector3(...p.sunDir).normalize();
        Shaders.skyUniforms.uSunDir.value.copy(sd);

        Shaders.waterUniforms.uSunDir.value.copy(sd);
        Shaders.waterUniforms.uDeep.value.setHex(p.waterDeep);
        Shaders.waterUniforms.uShallow.value.setHex(p.waterShallow);
        Shaders.waterUniforms.uSky.value.setHex(p.skyRefl);

        App.sunLight.color.setHex(p.sunColor);
        App.sunLight.intensity = p.sunInt;
        App.sunLight.position.set(sd.x * 180, sd.y * 180, sd.z * 180);
        App.fillLight.intensity = p.fillInt;
        App.hemiLight.color.setHex(p.hemiSky);
        App.hemiLight.groundColor.setHex(p.hemiGnd);
        App.hemiLight.intensity = p.hemiInt;
        App.ambLight.color.setHex(p.ambColor);
        App.ambLight.intensity = p.ambInt;
        App.scene.fog = new THREE.Fog(p.fog, p.fogNear * 1.8, p.fogFar * 1.8);
        if (App.composer) App.scene.fog.color.convertSRGBToLinear();
        Glow.apply(name, p.lampInt);
        App.renderer.toneMappingExposure = ({ golden: 0.8, day: 0.88 })[name] || 1.08;
        Hdri.apply(name);

        this.updateSafeEnvironment(p);

        App.groups.buildings.traverse(obj => {
          if (obj.isMesh && obj.material && obj.material.emissiveMap) {
            const sc = obj.userData.emissiveScale || 1.0;
            obj.material.emissiveIntensity = p.emissiveInt * sc;
          }
        });
        App.groups.roads.traverse(obj => {
          if (obj.userData && obj.userData.isLampPool) {
            obj.material.opacity = p.lampInt * 0.36;
          }
          if (obj.userData && obj.userData.isLampHead) {
            obj.material.color.setHex(p.lampInt > 0.2 ? 0xffe4a1 : 0xe2e8f0).multiplyScalar(1 + p.lampInt * 1.5);
          }
        });
        if (this.rainSystem) this.rainSystem.material.opacity = p.rainOpacity;
      },

      update(dt) {
        if (!this.rainSystem || this.rainSystem.material.opacity <= 0.01) return;
        const arr = this.rainSystem.geometry.attributes.position.array;
        for (let i = 0; i < arr.length; i += 3) {
          arr[i + 1] -= dt * 88;
          if (arr[i + 1] < 0) arr[i + 1] = 105;
        }
        this.rainSystem.geometry.attributes.position.needsUpdate = true;
      }
    };

    // =========================================================================
    // 5. MULTI-TIER ROADS, BRIDGES, CABLE-STAYED BRIDGE & TRAFFIC LIGHTS
    // =========================================================================
    const Roads = {
      lightHeads: [],

      hasRoad(x, z) {
        return x >= 0 && z >= 0 && x < Config.GRID && z < Config.GRID && !!App.grid[x][z].road;
      },

      neighborMask(x, z) {
        const n = this.hasRoad(x, z - 1);
        const s = this.hasRoad(x, z + 1);
        const e = this.hasRoad(x + 1, z);
        const w = this.hasRoad(x - 1, z);
        return { n, s, e, w, count: (n ? 1 : 0) + (s ? 1 : 0) + (e ? 1 : 0) + (w ? 1 : 0) };
      },

      rebuildAll() {
        const grp = App.groups.roads;
        while (grp.children.length) grp.remove(grp.children[0]);
        this.lightHeads = [];
        const lampInt = WeatherAndSky.presets[App.state.weather].lampInt;

        const poleMat = new THREE.MeshStandardMaterial({ color: 0x334155, roughness: 0.45, metalness: 0.65 });
        const wireMat = new THREE.LineBasicMaterial({ color: 0x1e293b, transparent: true, opacity: 0.65 });
        const hydrantMat = new THREE.MeshStandardMaterial({ color: 0xdc2626, roughness: 0.4 });
        const bridgeConcMat = new THREE.MeshStandardMaterial({ map: Textures.cache.concreteSlab, roughness: 0.78 });

        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const c = App.grid[x][z];
          if (!c.road) continue;
          const m = this.neighborMask(x, z);
          const isInt = m.count >= 3 || ((m.n || m.s) && (m.e || m.w));
          const isEW = (m.e || m.w) && !(m.n || m.s);
          const wp = App.gridToWorld(x, z);
          const g = new THREE.Group();
          const deckY = c.water ? Config.LAND_Y + 0.55 : Config.LAND_Y + 0.08;
          g.position.set(wp.x, deckY, wp.z);

          const texKey = c.road + (isInt ? '_int' : '');
          const roadMat = new THREE.MeshStandardMaterial({
            map: Textures.cache.roads[texKey] || Textures.cache.roads.local,
            bumpMap: Textures.cache.asphaltBump, bumpScale: 0.07,
            roughness: 0.80, metalness: 0.08
          });
          const slab = new THREE.Mesh(new THREE.BoxGeometry(Config.CELL, c.water ? 0.65 : 0.16, Config.CELL), roadMat);
          slab.receiveShadow = true;
          if (!isInt && isEW) slab.rotation.y = Math.PI / 2;
          g.add(slab);

          if (c.water) {
            const pier = new THREE.Mesh(new THREE.BoxGeometry(1.4, 5.2, 1.4), bridgeConcMat);
            pier.position.set(0, -2.8, 0); g.add(pier);

            const railGeo = isEW ? new THREE.BoxGeometry(Config.CELL, 0.55, 0.35) : new THREE.BoxGeometry(0.35, 0.55, Config.CELL);
            const r1 = new THREE.Mesh(railGeo, bridgeConcMat);
            const r2 = new THREE.Mesh(railGeo, bridgeConcMat);
            if (isEW) { r1.position.set(0, 0.48, 4.75); r2.position.set(0, 0.48, -4.75); }
            else { r1.position.set(4.75, 0.48, 0); r2.position.set(-4.75, 0.48, 0); }
            g.add(r1, r2);

            if (c.road === 'highway') {
              const pMat = new THREE.MeshStandardMaterial({ color: 0xe2e8f0, roughness: 0.35, metalness: 0.25 });
              const cMat = new THREE.LineBasicMaterial({ color: 0xf8fafc, transparent: true, opacity: 0.88 });
              const leftX = isEW ? 0 : -4.4, leftZ = isEW ? -4.4 : 0;
              const rightX = isEW ? 0 : 4.4, rightZ = isEW ? 4.4 : 0;
              const leg1 = new THREE.Mesh(new THREE.BoxGeometry(0.75, 19, 0.75), pMat);
              leg1.position.set(leftX, 9.5, leftZ); leg1.castShadow = true; g.add(leg1);
              const leg2 = leg1.clone();
              leg2.position.set(rightX, 9.5, rightZ); g.add(leg2);
              const cross = new THREE.Mesh(isEW ? new THREE.BoxGeometry(0.6, 0.8, 9.4) : new THREE.BoxGeometry(9.4, 0.8, 0.6), pMat);
              cross.position.set(0, 14.5, 0); g.add(cross);
              [-4.8, -2.6, 2.6, 4.8].forEach(off => {
                [[leftX, leftZ], [rightX, rightZ]].forEach(([px, pz]) => {
                  const pts = [
                    new THREE.Vector3(px, 17.8, pz),
                    new THREE.Vector3(isEW ? off : px, 0.65, isEW ? pz : off)
                  ];
                  const geo = new THREE.BufferGeometry().setFromPoints(pts);
                  g.add(new THREE.Line(geo, cMat));
                });
              });
            }
          }

          const addLamp = (lx, lz) => {
            const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.07, 0.1, 4.2, 6), poleMat);
            pole.position.set(lx, 2.1, lz); g.add(pole);
            const head = new THREE.Mesh(new THREE.SphereGeometry(0.2, 8, 8), new THREE.MeshBasicMaterial({ color: new THREE.Color(lampInt > 0.2 ? 0xffe4a1 : 0xe2e8f0).multiplyScalar(1 + lampInt * 1.5), toneMapped: false }));
            head.position.set(lx, 4.25, lz);
            head.userData.isLampHead = true;
            g.add(head);
            const pool = new THREE.Mesh(
              new THREE.CircleGeometry(3.2, 16),
              new THREE.MeshBasicMaterial({ color: 0xffd580, transparent: true, opacity: lampInt * 0.36, depthWrite: false })
            );
            pool.rotation.x = -Math.PI / 2;
            pool.position.set(lx, 0.11, lz);
            pool.userData.isLampPool = true;
            g.add(pool);
          };

          if (!c.water && !isInt) {
            if (isEW) { addLamp(-3.2, -4.4); addLamp(3.2, 4.4); }
            else { addLamp(-4.4, -3.2); addLamp(4.4, 3.2); }

            if (c.road === 'local') {
              const hyd = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.16, 0.55, 6), hydrantMat);
              hyd.position.set(isEW ? 1.5 : 4.35, 0.35, isEW ? 4.35 : 1.5);
              g.add(hyd);
              const pts = [];
              for (let i = 0; i <= 6; i++) {
                const t = i / 6;
                const sag = Math.sin(t * Math.PI) * 0.55;
                pts.push(new THREE.Vector3(isEW ? -5 + t * 10 : -4.4, 4.2 - sag, isEW ? -4.4 : -5 + t * 10));
              }
              g.add(new THREE.Line(new THREE.BufferGeometry().setFromPoints(pts), wireMat));
            } else if (c.road === 'avenue' && (x + z) % 3 === 0) {
              const back = new THREE.Mesh(new THREE.BoxGeometry(isEW ? 2.4 : 0.12, 1.8, isEW ? 0.12 : 2.4), new THREE.MeshStandardMaterial({ color: 0x7dd3fc, transparent: true, opacity: 0.45, roughness: 0.1 }));
              back.position.set(isEW ? 0 : 4.45, 0.98, isEW ? 4.45 : 0); g.add(back);
              const roof = new THREE.Mesh(new THREE.BoxGeometry(isEW ? 2.7 : 1.1, 0.12, isEW ? 1.1 : 2.7), poleMat);
              roof.position.set(isEW ? 0 : 4.25, 1.92, isEW ? 4.25 : 0); g.add(roof);
            } else if (c.road === 'vlt') {
              const mastL = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.1, 4.6, 6), poleMat);
              mastL.position.set(isEW ? 0 : -4.2, 2.3, isEW ? -4.2 : 0); g.add(mastL);
              const mastR = mastL.clone();
              mastR.position.set(isEW ? 0 : 4.2, 2.3, isEW ? 4.2 : 0); g.add(mastR);
              const arm = new THREE.Mesh(new THREE.BoxGeometry(isEW ? 0.12 : 8.6, 0.12, isEW ? 8.6 : 0.12), poleMat);
              arm.position.set(0, 4.5, 0); g.add(arm);
            }
          }

          if (isInt && !c.water) {
            [[-4.2, -4.2, 'ns'], [4.2, 4.2, 'ew']].forEach(([lx, lz, axis]) => {
              const p = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.1, 3.6, 6), poleMat);
              p.position.set(lx, 1.8, lz); g.add(p);
              const head = new THREE.Mesh(new THREE.SphereGeometry(0.24, 8, 8), new THREE.MeshBasicMaterial({ color: 0x22c55e, toneMapped: false }));
              head.position.set(lx, 3.65, lz); g.add(head);
              this.lightHeads.push({ mesh: head, axis });
            });
          }

          grp.add(g);
        }
      },

      updateTrafficLights(phase, nsGreen) {
        const isYellow = phase === 1;
        this.lightHeads.forEach(h => {
          const green = (h.axis === 'ns') ? nsGreen : !nsGreen;
          h.mesh.material.color.setHex(isYellow ? 0xfacc15 : (green ? 0x22c55e : 0xef4444)).multiplyScalar(isYellow ? 1.5 : (green ? 1.6 : 2.0));
        });
      }
    };

    // =========================================================================
    // 6. 6-LAYER SUBTERRANEAN INFRASTRUCTURE SYSTEM
    // =========================================================================
    const UndergroundSystem = {
      metroLines: [],

      buildAll() {
        const grp = App.groups.underground;
        while (grp.children.length) grp.remove(grp.children[0]);

        const matFiber = new THREE.MeshStandardMaterial({ color: 0x22d3ee, emissive: 0x06b6d4, emissiveIntensity: 0.45, roughness: 0.3 });
        const matPower = new THREE.MeshStandardMaterial({ color: 0xf59e0b, emissive: 0xd97706, emissiveIntensity: 0.35, roughness: 0.4 });
        const matWater = new THREE.MeshStandardMaterial({ color: 0x0ea5e9, roughness: 0.25, metalness: 0.45 });
        const matGas   = new THREE.MeshStandardMaterial({ color: 0xfde047, roughness: 0.4 });
        const matSewer = new THREE.MeshStandardMaterial({ color: 0x78716c, roughness: 0.85 });
        const matLeak  = new THREE.MeshBasicMaterial({ color: 0x38bdf8, transparent: true, opacity: 0.72 });

        const layers = [
          { y: -0.9,  r: 0.14, ox: -2.4, mat: matFiber },
          { y: -1.4,  r: 0.20, ox: -1.2, mat: matPower },
          { y: -2.1,  r: 0.28, ox:  0.0, mat: matWater },
          { y: -2.9,  r: 0.22, ox:  1.2, mat: matGas },
          { y: -3.8,  r: 0.44, ox:  2.4, mat: matSewer }
        ];

        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const c = App.grid[x][z];
          if (!c.road) continue;
          const wp = App.gridToWorld(x, z);
          const m = Roads.neighborMask(x, z);
          const isEW = (m.e || m.w) && !(m.n || m.s);

          layers.forEach(ly => {
            const pipe = new THREE.Mesh(new THREE.CylinderGeometry(ly.r, ly.r, Config.CELL, 8), ly.mat);
            if (isEW) {
              pipe.rotation.z = Math.PI / 2;
              pipe.position.set(wp.x, ly.y, wp.z + ly.ox * 0.65);
            } else {
              pipe.rotation.x = Math.PI / 2;
              pipe.position.set(wp.x + ly.ox * 0.65, ly.y, wp.z);
            }
            grp.add(pipe);
          });

          if ((x + z) % 2 === 0) {
            const shaft = new THREE.Mesh(new THREE.CylinderGeometry(0.32, 0.32, 3.8, 8), matSewer);
            shaft.position.set(wp.x + (isEW ? 0 : 1.5), -1.9, wp.z + (isEW ? 1.5 : 0));
            grp.add(shaft);
          }

          if (c.leaking) {
            const burst = new THREE.Mesh(new THREE.SphereGeometry(1.15, 10, 10), matLeak);
            burst.position.set(wp.x, -1.6, wp.z);
            grp.add(burst);
            const ring = new THREE.Mesh(new THREE.RingGeometry(1.4, 2.3, 20), new THREE.MeshBasicMaterial({ color: 0xf43f5e, side: THREE.DoubleSide }));
            ring.rotation.x = -Math.PI / 2;
            ring.position.set(wp.x, Config.LAND_Y + 0.22, wp.z);
            grp.add(ring);
          }
        }

        this.metroLines.forEach(pts => this.renderMetroPolyline(pts));
        Traffic.syncMetroTrains();
      },

      syncMetroFromStations() {
        const stations = [];
        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          if (App.grid[x][z].building && App.grid[x][z].building.type === 'metrostation') {
            stations.push({ gx: x, gz: z });
          }
        }
        this.metroLines = [];
        if (stations.length === 1) {
          const s = stations[0];
          const z1 = Math.max(0, s.gz - 1);
          const z2 = Math.min(Config.GRID - 1, s.gz + 1);
          this.metroLines.push([{ gx: s.gx, gz: z1 }, { gx: s.gx, gz: z2 }]);
        } else if (stations.length >= 2) {
          const ordered = [stations.shift()];
          while (stations.length) {
            const last = ordered[ordered.length - 1];
            let bestIdx = 0, bestD = Infinity;
            stations.forEach((st, i) => {
              const d = Math.abs(st.gx - last.gx) + Math.abs(st.gz - last.gz);
              if (d < bestD) { bestD = d; bestIdx = i; }
            });
            ordered.push(stations.splice(bestIdx, 1)[0]);
          }
          const path = [ordered[0]];
          for (let i = 1; i < ordered.length; i++) {
            const a = ordered[i - 1], b = ordered[i];
            if (a.gx !== b.gx && a.gz !== b.gz) path.push({ gx: b.gx, gz: a.gz });
            path.push(b);
          }
          this.metroLines.push(path);
        }
        this.buildAll();
      },

      buildMetroLine(gx, gzStart, gzEnd) {
        this.metroLines = [[{ gx, gz: gzStart }, { gx, gz: gzEnd }]];
        this.buildAll();
      },

      renderMetroPolyline(pts) {
        if (!pts || pts.length < 2) return;
        const grp = App.groups.underground;
        const tunMat = new THREE.MeshStandardMaterial({ color: 0x6d28d9, transparent: true, opacity: 0.44, side: THREE.DoubleSide, roughness: 0.65 });
        const bedMat = new THREE.MeshStandardMaterial({ color: 0x334155, roughness: 0.85 });

        for (let i = 0; i < pts.length; i++) {
          const wp = App.gridToWorld(pts[i].gx, pts[i].gz);
          const node = new THREE.Mesh(new THREE.SphereGeometry(1.78, 12, 10), tunMat);
          node.position.set(wp.x, -6.2, wp.z);
          grp.add(node);
          if (i === 0) continue;
          const pA = App.gridToWorld(pts[i - 1].gx, pts[i - 1].gz);
          const pB = wp;
          const dx = pB.x - pA.x, dz = pB.z - pA.z;
          const len = Math.hypot(dx, dz);
          if (len < 0.1) continue;
          const midX = (pA.x + pB.x) / 2, midZ = (pA.z + pB.z) / 2;
          const ang = Math.atan2(dx, dz);

          const cyl = new THREE.Mesh(new THREE.CylinderGeometry(1.65, 1.65, len, 12, 1, true), tunMat);
          cyl.rotation.x = Math.PI / 2;
          const holder = new THREE.Group();
          holder.position.set(midX, -6.2, midZ);
          holder.rotation.y = ang;
          holder.add(cyl);

          const bed = new THREE.Mesh(new THREE.BoxGeometry(2.1, 0.25, len), bedMat);
          bed.position.y = -1.25;
          holder.add(bed);
          grp.add(holder);
        }
      }
    };

    // =========================================================================
    // 7. MATERIALS SUPPLY, CONSTRUCTION ANIMATIONS & PBR BUILDINGS
    // =========================================================================
    const Materials = {
      stock: { wood: 60, concrete: 70, steel: 35, glass: 25 },

      resetDemo() {
        this.stock = { wood: 240, concrete: 310, steel: 185, glass: 150 };
        this.updateHUD();
      },

      updateHUD() {
        const set = (id, v) => { const el = document.getElementById(id); if (el) el.textContent = Math.floor(v); };
        set('matWood', this.stock.wood);
        set('matConcrete', this.stock.concrete);
        set('matSteel', this.stock.steel);
        set('matGlass', this.stock.glass);
      },

      getUpgradeCost(type, targetLvl) {
        const map = Config.UPGRADE_COSTS[type];
        return (map && map[targetLvl]) ? map[targetLvl] : null;
      },

      canAfford(cost) {
        if (!cost || App.state.sandbox) return true;
        return Object.keys(cost).every(k => (this.stock[k] || 0) >= cost[k]);
      },

      spend(cost) {
        if (!cost || App.state.sandbox) return;
        Object.keys(cost).forEach(k => { this.stock[k] = Math.max(0, (this.stock[k] || 0) - cost[k]); });
        this.updateHUD();
      },

      formatCost(cost) {
        if (!cost) return '';
        return Object.keys(cost).map(k => `${Config.MATERIALS[k].icon}${cost[k]}`).join(' ');
      },

      recycleFrom(building) {
        if (!building || !building.type) return;
        const lv = building.level || 1;
        if (building.type === 'zone_r') { this.stock.wood += 4 * lv; this.stock.concrete += 4 * lv; }
        else if (building.type === 'zone_c') { this.stock.concrete += 5 * lv; this.stock.steel += 4 * lv; this.stock.glass += 3 * lv; }
        else if (building.type === 'zone_i') { this.stock.concrete += 5 * lv; this.stock.steel += 5 * lv; }
        else if (building.type === 'park') { this.stock.wood += 3; }
        this.updateHUD();
      },

      computeProduction() {
        const prod = { wood: 1, concrete: 1, steel: 0, glass: 0 };
        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const b = App.grid[x][z].building;
          if (!b) continue;
          const lv = b.level || 1;
          if (b.type === 'zone_i') {
            prod.wood += 2 * lv;
            prod.concrete += 3 * lv;
            prod.steel += 2 * lv;
            prod.glass += 1 * lv;
          } else if (b.type === 'park') {
            prod.wood += 1;
          } else if (b.type === 'zone_c') {
            prod.glass += 1;
          }
        }
        return prod;
      },

      tickProduction() {
        const p = this.computeProduction();
        Object.keys(p).forEach(k => {
          this.stock[k] = Math.min(9999, (this.stock[k] || 0) + p[k]);
        });
        this.updateHUD();
      },

      openModal() {
        document.getElementById('materialsModal').classList.remove('hidden');
        this.renderModal();
      },

      renderModal() {
        const prod = this.computeProduction();
        const body = document.getElementById('materialsModalBody');
        const sym = App.state.lang === 'en' ? '$' : 'R$ ';
        body.innerHTML = `
          <div class="grid grid-cols-2 sm:grid-cols-4 gap-2">
            ${Object.keys(Config.MATERIALS).map(k => {
              const m = Config.MATERIALS[k];
              return `
                <div class="rounded-2xl bg-slate-900/80 border border-slate-700/70 p-2.5 flex flex-col items-center gap-1 text-center">
                  <div class="text-lg">${m.icon}</div>
                  <div class="text-[10px] font-bold text-slate-300">${m.name}</div>
                  <div class="text-sm font-black ${m.color}">${Math.floor(this.stock[k] || 0)}</div>
                  <div class="text-[9px] text-emerald-300 font-semibold">+${prod[k]}/ciclo</div>
                </div>
              `;
            }).join('')}
          </div>
          <div class="rounded-2xl bg-slate-900/75 border border-slate-700/60 p-3 flex flex-col gap-2 text-xs">
            <div class="text-[10.5px] font-extrabold text-sky-300 uppercase tracking-wide">Comprar Lotes de Suprimento</div>
            <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
              ${Object.keys(Config.MATERIALS).map(k => {
                const m = Config.MATERIALS[k];
                const cost20 = m.unitCost * 20;
                return `
                  <button data-buy-mat="${k}" class="flex items-center justify-between px-3 py-2 rounded-xl bg-slate-800 hover:bg-slate-700 border border-slate-600/60 text-[10.5px] font-bold text-slate-100 transition">
                    <span>${m.icon} +20 ${m.name}</span>
                    <span class="text-emerald-300">${App.state.sandbox ? 'Grátis' : `${sym}${cost20.toLocaleString('pt-BR')}`}</span>
                  </button>
                `;
              }).join('')}
            </div>
          </div>
          <div class="rounded-2xl bg-slate-900/65 border border-slate-700/60 p-3 text-[10px] text-slate-300 leading-relaxed">
            <div class="font-extrabold text-slate-200 mb-1">Custos de Evolução (por zona):</div>
            <div><b>Residencial:</b> Nv.2 (${this.formatCost(Config.UPGRADE_COSTS.zone_r[2])}) · Nv.3 (${this.formatCost(Config.UPGRADE_COSTS.zone_r[3])})</div>
            <div><b>Comercial:</b> Nv.2 (${this.formatCost(Config.UPGRADE_COSTS.zone_c[2])}) · Nv.3 (${this.formatCost(Config.UPGRADE_COSTS.zone_c[3])})</div>
            <div><b>Industrial:</b> Nv.2 (${this.formatCost(Config.UPGRADE_COSTS.zone_i[2])}) · Nv.3 (${this.formatCost(Config.UPGRADE_COSTS.zone_i[3])})</div>
          </div>
        `;
        body.querySelectorAll('[data-buy-mat]').forEach(btn => {
          btn.onclick = () => {
            const k = btn.dataset.buyMat;
            const m = Config.MATERIALS[k];
            const cost = m.unitCost * 20;
            if (!App.state.sandbox && App.state.money < cost) {
              SoundFX.error();
              App.toast(`Saldo insuficiente! Precisa de ${sym}${cost}.`);
              return;
            }
            if (!App.state.sandbox) App.state.money -= cost;
            this.stock[k] = Math.min(9999, (this.stock[k] || 0) + 20);
            this.updateHUD();
            SoundFX.repair();
            InfraSim.recompute();
            this.renderModal();
            App.scheduleAutosave();
            App.toast(`📦 +20 ${m.name} entregues no estoque!`);
          };
        });
      }
    };

    const Construction = {
      sites: [],

      getAt(gx, gz) {
        return this.sites.find(s => s.gx === gx && s.gz === gz) || null;
      },

      clearAt(gx, gz) {
        const idx = this.sites.findIndex(s => s.gx === gx && s.gz === gz);
        if (idx === -1) return;
        const s = this.sites[idx];
        App.groups.buildings.remove(s.siteMesh);
        if (s.targetGroup) s.targetGroup.position.y = Config.LAND_Y;
        this.sites.splice(idx, 1);
      },

      clearAll() {
        this.sites.forEach(s => {
          App.groups.buildings.remove(s.siteMesh);
          if (s.targetGroup) s.targetGroup.position.y = Config.LAND_Y;
        });
        this.sites = [];
      },

      start(gx, gz, targetGroup, isUpgrade = false) {
        this.clearAt(gx, gz);
        const wp = App.gridToWorld(gx, gz);
        const siteMesh = new THREE.Group();
        siteMesh.position.set(wp.x, Config.LAND_Y, wp.z);

        // Safety barrier base
        const barrierMat = new THREE.MeshStandardMaterial({ color: 0xf59e0b, roughness: 0.65 });
        const bN = new THREE.Mesh(new THREE.BoxGeometry(9.4, 0.42, 0.25), barrierMat); bN.position.set(0, 0.28, -4.6);
        const bS = bN.clone(); bS.position.z = 4.6;
        const bE = new THREE.Mesh(new THREE.BoxGeometry(0.25, 0.42, 9.4), barrierMat); bE.position.set(4.6, 0.28, 0);
        const bW = bE.clone(); bW.position.x = -4.6;
        siteMesh.add(bN, bS, bE, bW);

        // Steel scaffolding frame
        const scafMat = new THREE.MeshStandardMaterial({ color: 0x94a3b8, roughness: 0.5, metalness: 0.65 });
        const scafH = isUpgrade ? 11.5 : 6.8;
        [[-3.9, -3.9], [3.9, -3.9], [-3.9, 3.9], [3.9, 3.9]].forEach(([px, pz]) => {
          const pole = new THREE.Mesh(new THREE.CylinderGeometry(0.11, 0.11, scafH, 6), scafMat);
          pole.position.set(px, scafH / 2, pz);
          siteMesh.add(pole);
        });
        for (let y = 2.6; y <= scafH; y += 2.6) {
          const rail = new THREE.Mesh(new THREE.BoxGeometry(8.0, 0.12, 0.12), scafMat);
          rail.position.set(0, y, 3.9); siteMesh.add(rail);
          const railB = rail.clone(); railB.position.z = -3.9; siteMesh.add(railB);
        }

        // Animated yellow tower crane
        const craneMat = new THREE.MeshStandardMaterial({ color: 0xfacc15, roughness: 0.38, metalness: 0.42 });
        const mastH = scafH + 5.5;
        const mast = new THREE.Mesh(new THREE.BoxGeometry(0.65, mastH, 0.65), craneMat);
        mast.position.set(4.0, mastH / 2, -4.0); mast.castShadow = true; siteMesh.add(mast);

        const armGroup = new THREE.Group();
        armGroup.position.set(4.0, mastH, -4.0);
        const boom = new THREE.Mesh(new THREE.BoxGeometry(7.2, 0.45, 0.5), craneMat);
        boom.position.set(-2.0, 0.25, 0); armGroup.add(boom);
        const counter = new THREE.Mesh(new THREE.BoxGeometry(1.1, 0.75, 0.8), new THREE.MeshStandardMaterial({ color: 0x334155, roughness: 0.7 }));
        counter.position.set(1.6, 0.25, 0); armGroup.add(counter);
        const cable = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 3.8, 4), new THREE.MeshBasicMaterial({ color: 0x1e293b }));
        cable.position.set(-4.2, -1.9, 0); armGroup.add(cable);
        const hook = new THREE.Mesh(new THREE.BoxGeometry(0.45, 0.35, 0.45), barrierMat);
        hook.position.set(-4.2, -3.8, 0); armGroup.add(hook);
        siteMesh.add(armGroup);

        App.groups.buildings.add(siteMesh);
        targetGroup.scale.y = 0.08;
        this.sites.push({
          isUpgrade,
          gx, gz, siteMesh, armGroup, targetGroup,
          progress: 0, duration: isUpgrade ? 7.5 : 5.0, dustTimer: 0
        });
      },

      finishNow(gx, gz) {
        const idx = this.sites.findIndex(s => s.gx === gx && s.gz === gz);
        if (idx === -1) return;
        const s = this.sites[idx];
        s.targetGroup.scale.y = 1;
        s.targetGroup.position.y = Config.LAND_Y;
        App.groups.buildings.remove(s.siteMesh);
        this.sites.splice(idx, 1);
      },

      update(dt) {
        for (let i = this.sites.length - 1; i >= 0; i--) {
          const s = this.sites[i];
          s.progress += dt / s.duration;
          s.armGroup.rotation.y += dt * 0.95;
          const eased = 1 - Math.pow(1 - Math.min(1, s.progress), 2);
          s.targetGroup.scale.y = Math.max(s.isUpgrade ? 0.65 : 0.08, eased);
          s.dustTimer += dt;
          if (s.dustTimer > 0.42) {
            s.dustTimer = 0;
            const wp = App.gridToWorld(s.gx, s.gz);
            const puff = new THREE.Mesh(
              new THREE.SphereGeometry(0.55 + Math.random() * 0.45, 6, 6),
              new THREE.MeshBasicMaterial({ color: 0xe2e8f0, transparent: true, opacity: 0.48, depthWrite: false })
            );
            puff.position.set(wp.x + (Math.random() - 0.5) * 6, Config.LAND_Y + 0.6, wp.z + (Math.random() - 0.5) * 6);
            App.groups.particles.add(puff);
            Buildings.steamPuffs.push({ mesh: puff, age: 0, maxAge: 1.35, vy: 2.2 });
          }
          if (s.progress >= 1) {
            s.targetGroup.scale.y = 1;
            s.targetGroup.position.y = Config.LAND_Y;
            App.groups.buildings.remove(s.siteMesh);
            this.sites.splice(i, 1);
            if (App.state.selected && App.state.selected.gx === s.gx && App.state.selected.gz === s.gz) {
              App.openInspector(s.gx, s.gz);
            }
          }
        }
      }
    };

    // ---- Arquitetura procedural: cada lote gera uma variação fixa (semente = posição) ----
    const Arch = {
      mats: {},
      rng(x, z) {
        let a = (x * 73856093) ^ (z * 19349663) ^ 0x5bd1e995;
        return () => { a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t ^= t + Math.imul(t ^ t >>> 7, 61 | t); return ((t ^ t >>> 14) >>> 0) / 4294967296; };
      },
      pick(r, list) { return list[Math.floor(r() * list.length)]; },
      std(color, roughness = 0.75, metalness = 0.05) {
        const k = color + '_' + roughness + '_' + metalness;
        return this.mats[k] || (this.mats[k] = new THREE.MeshStandardMaterial({ color, roughness, metalness }));
      },
      glass() {
        if (this.win) return this.win;
        const c = document.createElement('canvas'); c.width = c.height = 2;
        const x = c.getContext('2d'); x.fillStyle = '#fff'; x.fillRect(0, 0, 2, 2);
        return this.win = new THREE.MeshPhysicalMaterial({ color: 0x35546e, roughness: 0.08, metalness: 0.3, clearcoat: 1, emissive: 0xffc978, emissiveMap: new THREE.CanvasTexture(c) });
      },
      add(g, geo, mat, x, y, z) {
        const m = new THREE.Mesh(geo, mat);
        m.position.set(x, y, z); m.castShadow = m.receiveShadow = true; g.add(m); return m;
      },
      box(g, w, h, d, mat, x, y, z) { return this.add(g, new THREE.BoxGeometry(w, h, d), mat, x, y, z); },
      window(g, x, y, z, w = 1.1, h = 1.1) {
        this.box(g, w + 0.24, h + 0.24, 0.1, this.std(0xf8fafc, 0.6), x, y, z);
        const p = this.box(g, w, h, 0.14, this.glass(), x, y, z + 0.02); p.userData.emissiveScale = 0.8;
        this.box(g, 0.08, h, 0.17, this.std(0xf8fafc, 0.6), x, y, z + 0.02);
        this.box(g, w + 0.4, 0.1, 0.3, this.std(0xcbd5e1), x, y - h / 2 - 0.15, z + 0.08);
      },
      // contornos de planta: retângulo arredondado, círculo, octógono
      outline(kind, w, d) {
        const pts = [], hw = w / 2, hd = d / 2;
        if (kind === 'round' || kind === 'oct') {
          const n = kind === 'oct' ? 8 : 32;
          for (let i = 0; i < n; i++) { const a = (i + 0.5) / n * Math.PI * 2; pts.push([Math.cos(a) * hw, Math.sin(a) * hd]); }
        } else {
          const r = Math.min(w, d) * (kind === 'soft' ? 0.28 : 0.07);
          [[1, 1, 0], [-1, 1, 1], [-1, -1, 2], [1, -1, 3]].forEach(([sx, sz, q]) => {
            for (let i = 0; i <= 5; i++) { const a = (q + i / 5) * Math.PI / 2; pts.push([sx * (hw - r) + Math.cos(a) * r, sz * (hd - r) + Math.sin(a) * r]); }
          });
        }
        return pts;
      },
      // prisma com afunilamento e torção; UV contínuo para a textura de fachada
      tower(g, pts, h, mat, y, taper = 0, twist = 0) {
        const rows = twist ? 24 : 1, n = pts.length, pos = [], uv = [], idx = [];
        const at = (i, t) => {
          const [x, z] = pts[i % n], s = 1 - taper * t, a = twist * t;
          return [(x * Math.cos(a) - z * Math.sin(a)) * s, t * h, (x * Math.sin(a) + z * Math.cos(a)) * s];
        };
        let u = 0;
        for (let i = 0; i < n; i++) {
          const len = Math.hypot(pts[(i + 1) % n][0] - pts[i][0], pts[(i + 1) % n][1] - pts[i][1]) / 7;
          const b = pos.length / 3;
          for (let j = 0; j <= rows; j++) {
            const t = j / rows;
            pos.push(...at(i, t), ...at(i + 1, t)); uv.push(u, t * h / 10, u + len, t * h / 10);
            if (j < rows) { const k = b + j * 2; idx.push(k, k + 2, k + 1, k + 1, k + 2, k + 3); }
          }
          u += len;
        }
        const geo = new THREE.BufferGeometry();
        geo.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
        geo.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
        geo.setIndex(idx); geo.computeVertexNormals();
        this.add(g, geo, mat, 0, y, 0);
        const cap = (t, color, grow, th) => {
          const sh = new THREE.Shape(pts.map((p, i) => { const v = at(i, t); return new THREE.Vector2(v[0] * grow, -v[2] * grow); }));
          const c = new THREE.ExtrudeGeometry(sh, { depth: th, bevelEnabled: false }); c.rotateX(-Math.PI / 2);
          this.add(g, c, this.std(color, 0.6, 0.2), 0, y + t * h, 0);
        };
        cap(1, 0xd8dee6, 1.04, 0.35);
        return cap;
      },
      gable(g, w, h, d, mat, y) {
        const s = new THREE.Shape([new THREE.Vector2(-w / 2, 0), new THREE.Vector2(w / 2, 0), new THREE.Vector2(0, h)]);
        const geo = new THREE.ExtrudeGeometry(s, { depth: d, bevelEnabled: false }); geo.translate(0, 0, -d / 2);
        this.add(g, geo, mat, 0, y, 0);
      },
      house(g, r, tree) {
        const wall = this.std(this.pick(r, [0xf4e1c1, 0xe9b7a1, 0xbcd4c6, 0xc7d7ee, 0xf6f1e7, 0xd9946c, 0xf2cf66]), 0.85);
        const roof = this.std(this.pick(r, [0x9a3b2c, 0x3f4a5a, 0x6b4a3a, 0x2f6b5f, 0xc2603f]), 0.7);
        const style = Math.floor(r() * 3), floors = r() < 0.4 ? 2 : 1;
        const w = 4.4 + r() * 1.6, d = 4.0 + r(), h = 2.7 * floors, front = d / 2 + 0.03;
        this.box(g, w, h, d, wall, 0, h / 2 + 0.18, 0);
        if (style === 0) this.gable(g, w + 0.7, 1.7 + r(), d + 0.6, roof, h + 0.18);
        else if (style === 1) {
          const c = this.add(g, new THREE.ConeGeometry(0.75, 2, 4), roof, 0, h + 1.18, 0);
          c.geometry.rotateY(Math.PI / 4); c.scale.set(w + 0.5, 1, d + 0.5);
        } else {
          this.box(g, w + 0.5, 0.3, d + 0.5, roof, 0, h + 0.3, 0);
          this.box(g, w * 0.55, 1.8, d * 0.7, this.std(0xf8fafc), -w * 0.18, h + 1.3, -0.3);
          this.window(g, -w * 0.18, h + 1.3, d * 0.35 - 0.27, 1.6, 0.9);
        }
        const side = r() < 0.5 ? -1 : 1;
        this.box(g, 1.0, 1.9, 0.14, this.std(this.pick(r, [0x7c4a2d, 0x1e4e79, 0x9f1239]), 0.5), side * w * 0.24, 1.13, front);
        this.box(g, 1.7, 0.14, 0.8, roof, side * w * 0.24, 2.3, front + 0.4);
        this.window(g, -side * w * 0.22, 1.65, front);
        if (floors === 2) [-1, 1].forEach(s => this.window(g, s * w * 0.23, 4.3, front));
        if (style < 2) this.box(g, 0.55, 2.0, 0.55, this.std(0x8d5a4a, 0.9), w * 0.28, h + 1.3, -d * 0.2);
        for (let i = -4; i <= 4; i++) if (Math.abs(i * 0.95 - side * w * 0.24) > 0.9) this.box(g, 0.14, 0.7, 0.14, this.std(0xffffff), i * 0.95, 0.53, 4.35);
        const t = tree(0.35 + r() * 0.3); t.position.set(-side * 3.6, 0.18, 2.6 - r() * 5); g.add(t);
      },
      highrise(g, r, level, commercial, makeFac) {
        const tex = commercial ? Textures.cache.facCom : Textures.cache.facRes;
        const mat = makeFac(tex, commercial ? 0.45 : 0.2, commercial ? 0.25 : 0.5, 1.1);
        mat.color.setHex(this.pick(r, commercial ? [0xffffff, 0x9fd8ff, 0x9df0d8, 0xf5d6a8, 0xc4c9ff] : [0xffffff, 0xffd9c2, 0xd8ecd0, 0xf7e7b4, 0xd9dcff]));
        const kind = this.pick(r, commercial ? ['soft', 'round', 'oct', 'sharp'] : ['soft', 'sharp', 'sharp', 'oct']);
        const h = level >= 3 ? (commercial ? 26 : 17) + r() * 12 + (level - 3) * 8 : 9 + r() * 6;
        if (level >= 4) {
          const gold = this.std(level === 5 ? 0x7dd3fc : 0xd4a017, 0.2, 0.9);
          this.box(g, 8.5, 0.35, 8.5, gold, 0, 2.6, 0);
          this.add(g, new THREE.CylinderGeometry(0.08, 0.5, level === 5 ? 9 : 5, 8), gold, 0, h + (level === 5 ? 7.5 : 5.5), 0);
          if (level === 5) this.add(g, new THREE.OctahedronGeometry(1.1), new THREE.MeshBasicMaterial({ color: 0x67e8f9, toneMapped: false }), 0, h + 13, 0);
        }
        const w = 5.6 + r() * 1.6, d = 5.2 + r() * 2;
        // embasamento com vitrine
        this.box(g, 8.2, 2.4, 8.2, this.std(this.pick(r, [0xe7e2d8, 0x4b5563, 0xb8735a]), 0.8), 0, 1.38, 0);
        const shop = this.box(g, 6.8, 1.5, 0.1, this.glass(), 0, 1.2, 4.12); shop.userData.emissiveScale = 0.9;
        this.box(g, 7.4, 0.18, 0.9, this.std(this.pick(r, [0xc2410c, 0x0f766e, 0x1d4ed8, 0xbe123c])), 0, 2.2, 4.4);
        const style = Math.floor(r() * 3);
        if (style === 1 && level >= 3) {
          // recuos escalonados
          let y = 2.55;
          [1, 0.78, 0.55].forEach((s, i) => { const hh = h * [0.55, 0.3, 0.18][i]; this.tower(g, this.outline(kind, w * s, d * s), hh, mat, y); y += hh + 0.35; });
          this.add(g, new THREE.CylinderGeometry(0.05, 0.2, 6, 6), this.std(0xcbd5e1, 0.3, 0.8), 0, y + 3, 0);
        } else {
          const twist = commercial && level >= 3 && style === 2 ? 0.9 : 0;
          const cap = this.tower(g, this.outline(kind, w, d), h, mat, 2.55, commercial && style === 2 ? 0.18 : 0, twist);
          // lajes marcando os andares (sacadas no residencial)
          for (let y = 2.8; y < h - 1; y += commercial ? 5.6 : 2.8) cap(y / h, commercial ? 0x94a3b8 : 0xf1f5f9, commercial ? 1.03 : 1.14, 0.16);
          const top = h + 2.9;
          if (r() < 0.5) {
            this.add(g, new THREE.SphereGeometry(1.5, 20, 10, 0, Math.PI * 2, 0, Math.PI / 2), this.glass(), 0, top, 0).userData.emissiveScale = 0.5;
          } else {
            this.box(g, 2.2, 1.0, 1.6, this.std(0x64748b, 0.5, 0.5), -0.5, top + 0.5, -0.5);
            const t = this.add(g, new THREE.IcosahedronGeometry(0.7, 1), this.std(0x3f8f46, 0.9), 1.3, top + 0.55, 1.0); t.scale.y = 0.8;
          }
        }
      }
    };

    const Buildings = {
      spinners: [],
      clarifiers: [],
      steamPuffs: [],
      ferris: null,
      lighthouseBeam: null,
      _steamTimer: 0,

      createTreeMesh(scale = 1.0) {
        const g = new THREE.Group();
        const green = Arch.pick(Math.random, [0x2f7d3b, 0x4a9a45, 0x6aa83c, 0x256a4a]);
        Arch.add(g, new THREE.CylinderGeometry(0.18, 0.3, 2.0, 7), Arch.std(0x6b4a32, 0.95), 0, 1.0, 0);
        if (Math.random() < 0.3) {
          [[1.5, 2.2], [1.15, 3.2], [0.75, 4.1]].forEach(([rad, y]) => Arch.add(g, new THREE.ConeGeometry(rad, 1.7, 10), Arch.std(green, 0.9), 0, y, 0));
        } else {
          [[0, 2.9, 0, 1.35], [0.8, 2.5, 0.3, 0.9], [-0.7, 2.6, -0.4, 0.95], [0.1, 3.8, 0, 0.85]].forEach(([x, y, z, rad]) => Arch.add(g, new THREE.IcosahedronGeometry(rad, 1), Arch.std(green, 0.9), x, y, z));
        }
        g.scale.setScalar(scale);
        g.rotation.y = Math.random() * Math.PI * 2;
        return g;
      },

      populateWildTrees() {
        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const c = App.grid[x][z];
          if (c.water || c.road || c.building || c.hasTreeProp) continue;
          const n = Math.sin(x * 1.3 + z * 0.9) * Math.cos(x * 0.4 - z * 1.1);
          if (n > 0.34 && Math.random() < 0.7) {
            const tr = this.createTreeMesh(0.75 + Math.random() * 0.45);
            const wp = App.gridToWorld(x, z);
            tr.position.set(wp.x + (Math.random() - 0.5) * 3.0, Config.LAND_Y, wp.z + (Math.random() - 0.5) * 3.0);
            App.groups.buildings.add(tr);
            c.propMesh = tr;
            c.hasTreeProp = true;
          }
        }
      },

      addCoastalLandmarks() {
        const grp = App.groups.buildings;
        // Waterfront Ferris Wheel Pier (West bay shore)
        const wpF = App.gridToWorld(5, 16);
        const pier = new THREE.Group();
        pier.position.set(wpF.x, Config.LAND_Y + 0.15, wpF.z - 2.5);
        const deck = new THREE.Mesh(
          new THREE.BoxGeometry(14, 0.7, 10),
          new THREE.MeshStandardMaterial({ map: Textures.cache.sidewalk, roughness: 0.8 })
        );
        deck.receiveShadow = true; pier.add(deck);
        const supMat = new THREE.MeshStandardMaterial({ color: 0xe2e8f0, roughness: 0.35, metalness: 0.45 });
        [-1.8, 1.8].forEach(oz => {
          const legL = new THREE.Mesh(new THREE.BoxGeometry(0.45, 12.5, 0.45), supMat);
          legL.position.set(-3.2, 5.5, oz); legL.rotation.z = -0.25; pier.add(legL);
          const legR = new THREE.Mesh(new THREE.BoxGeometry(0.45, 12.5, 0.45), supMat);
          legR.position.set(3.2, 5.5, oz); legR.rotation.z = 0.25; pier.add(legR);
        });
        const wheel = new THREE.Group();
        wheel.position.set(0, 11.2, 0);
        const rim = new THREE.Mesh(
          new THREE.TorusGeometry(8.2, 0.28, 8, 28),
          new THREE.MeshBasicMaterial({ color: 0x38bdf8 })
        );
        wheel.add(rim);
        const colors = [0xf43f5e, 0xfacc15, 0x34d399, 0xa78bfa, 0x38bdf8, 0xfb923c];
        for (let i = 0; i < 12; i++) {
          const ang = (i / 12) * Math.PI * 2;
          const spoke = new THREE.Mesh(new THREE.BoxGeometry(0.12, 16.4, 0.12), supMat);
          spoke.rotation.z = ang; wheel.add(spoke);
          const pod = new THREE.Mesh(
            new THREE.BoxGeometry(1.15, 1.05, 1.15),
            new THREE.MeshBasicMaterial({ color: colors[i % colors.length] })
          );
          pod.position.set(Math.cos(ang) * 8.2, Math.sin(ang) * 8.2, 0);
          wheel.add(pod);
        }
        pier.add(wheel);
        grp.add(pier);
        this.ferris = wheel;

        // Coastal Lighthouse on East Headland (gx=18, gz=15)
        const wpL = App.gridToWorld(18, 15);
        const lh = new THREE.Group();
        lh.position.set(wpL.x, Config.LAND_Y, wpL.z);
        const rock = new THREE.Mesh(
          new THREE.CylinderGeometry(3.6, 4.4, 1.3, 8),
          new THREE.MeshStandardMaterial({ color: 0x64748b, roughness: 0.95 })
        );
        rock.position.y = 0.65; lh.add(rock);
        const body = new THREE.Mesh(
          new THREE.CylinderGeometry(1.1, 1.85, 10.5, 12),
          new THREE.MeshStandardMaterial({ color: 0xf8fafc, roughness: 0.55 })
        );
        body.position.y = 6.2; body.castShadow = true; lh.add(body);
        const stripe = new THREE.Mesh(
          new THREE.CylinderGeometry(1.36, 1.62, 3.2, 12),
          new THREE.MeshStandardMaterial({ color: 0xdc2626, roughness: 0.55 })
        );
        stripe.position.y = 6.0; lh.add(stripe);
        const bulb = new THREE.Mesh(new THREE.SphereGeometry(0.85, 10, 10), Glow.beacon);
        bulb.position.y = 11.9; lh.add(bulb);
        const cap = new THREE.Mesh(new THREE.ConeGeometry(1.4, 1.4, 12), new THREE.MeshStandardMaterial({ color: 0x991b1b, roughness: 0.45 }));
        cap.position.y = 13.0; lh.add(cap);

        const beamPivot = new THREE.Group();
        beamPivot.position.y = 11.9;
        const beam = new THREE.Mesh(
          new THREE.ConeGeometry(3.8, 28, 14, 1, true),
          new THREE.MeshBasicMaterial({ color: 0xfef9c3, transparent: true, opacity: 0.16, depthWrite: false, side: THREE.DoubleSide })
        );
        beam.rotation.z = -Math.PI / 2;
        beam.position.x = 14;
        beamPivot.add(beam);
        lh.add(beamPivot);
        grp.add(lh);
        this.lighthouseBeam = beamPivot;
      },

      place(gx, gz, type, level = 1, opts = {}) {
        const c = App.grid[gx][gz];
        if (!c) return;
        Construction.clearAt(gx, gz);
        if (c.buildingMesh) { App.groups.buildings.remove(c.buildingMesh); c.buildingMesh = null; }
        if (c.propMesh) { App.groups.buildings.remove(c.propMesh); c.propMesh = null; c.hasTreeProp = false; }

        c.building = { type, level };
        const g = new THREE.Group();
        const wp = App.gridToWorld(gx, gz);
        g.position.set(wp.x, Config.LAND_Y, wp.z);

        const emInt = WeatherAndSky.presets[App.state.weather].emissiveInt;

        const plinth = new THREE.Mesh(
          new THREE.BoxGeometry(9.4, 0.18, 9.4),
          new THREE.MeshStandardMaterial({
            map: type === 'zone_i' ? Textures.cache.concreteSlab : Textures.cache.sidewalk,
            bumpMap: Textures.cache.sidewalkBump, bumpScale: 0.06,
            color: type === 'zone_i' ? 0x64748b : (type === 'park' ? 0x4d7c3f : 0xcbd5e1),
            roughness: 0.88
          })
        );
        plinth.position.y = 0.09;
        plinth.receiveShadow = true;
        g.add(plinth);

        const concMat = new THREE.MeshStandardMaterial({ map: Textures.cache.concreteSlab, roughness: 0.78, metalness: 0.08 });
        const roofGravelMat = new THREE.MeshStandardMaterial({ map: Textures.cache.rooftopGravel, roughness: 0.94 });
        const trimMetalMat = new THREE.MeshStandardMaterial({ color: 0x334155, roughness: 0.42, metalness: 0.65 });
        const glassRailMat = new THREE.MeshPhysicalMaterial({ color: 0x7dd3fc, transparent: true, opacity: 0.5, roughness: 0.06, metalness: 0.2, clearcoat: 1, clearcoatRoughness: 0.05 });

        const makeFacMat = (fac, metalness, roughness, scale = 1.0) => {
          const glazed = fac !== Textures.cache.facInd && metalness >= 0.2;
          const Mat = glazed ? THREE.MeshPhysicalMaterial : THREE.MeshStandardMaterial;
          const mat = new Mat({
            map: fac.albedo,
            bumpMap: fac.bump, bumpScale: 0.16,
            roughnessMap: fac.rough, roughness,
            metalness,
            emissive: new THREE.Color(0xffffff),
            emissiveMap: fac.emissive,
            emissiveIntensity: emInt * scale
          });
          if (glazed) {
            mat.clearcoat = 0.85;
            mat.clearcoatRoughness = 0.08;
            mat.reflectivity = 0.65;
            mat.envMapIntensity = 0.6;
          }
          return mat;
        };

        if (type === 'zone_r' || type === 'zone_c') {
          const r = Arch.rng(gx, gz);
          const lot = new THREE.Group(); g.add(lot);
          // fachada voltada para a rua vizinha
          const side = [[0, 1], [1, 0], [0, -1], [-1, 0]].findIndex(([dx, dz]) => App.grid[gx + dx] && App.grid[gx + dx][gz + dz] && App.grid[gx + dx][gz + dz].road);
          if (side > 0) lot.rotation.y = side * Math.PI / 2;
          if (type === 'zone_r' && level === 1) Arch.house(lot, r, sc => this.createTreeMesh(sc));
          else Arch.highrise(lot, r, level, type === 'zone_c', makeFacMat);
        } else if (type === 'zone_i') {
          const indMat = makeFacMat(Textures.cache.facInd, 0.25, 0.65, 0.85);
          const corrMat = new THREE.MeshStandardMaterial({
            color: 0x64748b, bumpMap: Textures.cache.corrugatedBump, bumpScale: 0.18, roughness: 0.58, metalness: 0.5
          });
          const hallH = level === 1 ? 4.4 : (level === 2 ? 5.6 : 6.8);
          const hall = new THREE.Mesh(new THREE.BoxGeometry(8.2, hallH, 7.2), indMat);
          hall.position.y = hallH / 2 + 0.18; hall.castShadow = true; g.add(hall);
          const rr = Arch.rng(gx, gz);
          const barrel = rr() < 0.5;
          indMat.color.setHex(Arch.pick(rr, [0xffffff, 0xd6e4f0, 0xf0d9c0, 0xd5e8d4]));
          [-2.7, 0, 2.7].forEach(rx => {
            if (barrel) {
              const arc = Arch.add(g, new THREE.CylinderGeometry(1.35, 1.35, 7.2, 20, 1, false, Math.PI / 2, Math.PI), corrMat, rx, hallH + 0.18, 0);
              arc.rotation.x = Math.PI / 2;
            } else {
              const shed = new THREE.Group(); shed.position.x = rx; g.add(shed);
              Arch.gable(shed, 2.7, 1.3, 7.2, corrMat, hallH + 0.18);
            }
          });
          if (level >= 2) {
            const silo = new THREE.Mesh(new THREE.CylinderGeometry(1.1, 1.1, 7.8, 10), corrMat);
            silo.position.set(-2.9, 4.0, 2.7); silo.castShadow = true; g.add(silo);
            const cont = new THREE.Mesh(new THREE.BoxGeometry(2.6, 1.4, 1.3), new THREE.MeshStandardMaterial({ color: 0xc2410c, roughness: 0.6 }));
            cont.position.set(2.4, 0.88, 3.3); g.add(cont);
          }
          // Smokestacks with animated steam puffs
          const stackPositions = level >= 3 ? [-2.4, 2.2] : (level === 2 ? [2.2] : []);
          stackPositions.forEach(dx => {
            const stack = new THREE.Mesh(new THREE.CylinderGeometry(0.45, 0.68, 9.5 + level * 1.5, 10), concMat);
            stack.position.set(dx, (9.5 + level * 1.5) / 2 + 0.18, -2.4); stack.castShadow = true; g.add(stack);
            const band = new THREE.Mesh(new THREE.CylinderGeometry(0.50, 0.56, 1.1, 10), new THREE.MeshStandardMaterial({ color: 0xef4444, roughness: 0.5 }));
            band.position.set(dx, 9.5 + level * 1.5 - 1.2, -2.4); g.add(band);
          });
          if (stackPositions.length) g.userData.steamStacks = stackPositions.map(dx => ({ x: wp.x + dx, y: 9.8 + level * 1.5, z: wp.z - 2.4 }));
        } else if (Services.DEFS[type]) {
          Services.mesh(g, type);
        } else if (type === 'park') {
          const basin = new THREE.Mesh(new THREE.CylinderGeometry(2.2, 2.5, 0.45, 16), concMat);
          basin.position.y = 0.4; g.add(basin);
          const water = new THREE.Mesh(new THREE.CylinderGeometry(1.9, 1.9, 0.25, 16), new THREE.MeshBasicMaterial({ color: 0x38bdf8 }));
          water.position.y = 0.55; g.add(water);
          const jet = new THREE.Mesh(new THREE.ConeGeometry(0.28, 1.5, 8), new THREE.MeshBasicMaterial({ color: 0xe0f2fe, transparent: true, opacity: 0.78 }));
          jet.position.y = 1.2; g.add(jet);
          [[-3.2, -3.2], [3.2, -3.2], [-3.2, 3.2], [3.2, 3.2]].forEach(([tx, tz]) => {
            const tr = this.createTreeMesh(0.72); tr.position.set(tx, 0.18, tz); g.add(tr);
          });
        } else if (type === 'wind') {
          const tower = new THREE.Mesh(new THREE.CylinderGeometry(0.35, 0.78, 18.5, 10), new THREE.MeshStandardMaterial({ color: 0xf1f5f9, roughness: 0.38 }));
          tower.position.y = 9.4; tower.castShadow = true; g.add(tower);
          const hub = new THREE.Group();
          hub.position.set(0, 18.6, 0.85);
          const nacelle = new THREE.Mesh(new THREE.BoxGeometry(0.95, 0.95, 2.2), new THREE.MeshStandardMaterial({ color: 0xe2e8f0, roughness: 0.35 }));
          nacelle.position.z = -0.8; hub.add(nacelle);
          for (let i = 0; i < 3; i++) {
            const bHolder = new THREE.Group();
            bHolder.rotation.z = (i * Math.PI * 2) / 3;
            const blade = new THREE.Mesh(new THREE.BoxGeometry(0.36, 7.6, 0.14), new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.25 }));
            blade.position.y = 3.8; bHolder.add(blade);
            hub.add(bHolder);
          }
          g.add(hub);
          this.spinners.push(hub);
        } else if (type === 'substation') {
          const tx1 = new THREE.Mesh(new THREE.BoxGeometry(2.8, 2.6, 2.2), new THREE.MeshStandardMaterial({ color: 0x475569, roughness: 0.55, metalness: 0.6 }));
          tx1.position.set(-1.6, 1.48, 0); tx1.castShadow = true; g.add(tx1);
          const tx2 = tx1.clone(); tx2.position.x = 1.6; g.add(tx2);
          [-2.4, 0, 2.4].forEach(ix => {
            const ins = new THREE.Mesh(new THREE.CylinderGeometry(0.18, 0.24, 2.8, 6), new THREE.MeshStandardMaterial({ color: 0xfacc15, emissive: 0xd97706, emissiveIntensity: 0.45 }));
            ins.position.set(ix, 2.9, -2.0); g.add(ins);
          });
        } else if (type === 'watertower') {
          [[-1.8, -1.8], [1.8, -1.8], [-1.8, 1.8], [1.8, 1.8]].forEach(([lx, lz]) => {
            const leg = new THREE.Mesh(new THREE.CylinderGeometry(0.22, 0.28, 8.8, 6), trimMetalMat);
            leg.position.set(lx, 4.5, lz); leg.castShadow = true; g.add(leg);
          });
          const tank = new THREE.Mesh(new THREE.CylinderGeometry(2.9, 2.9, 4.6, 14), new THREE.MeshStandardMaterial({ color: 0x38bdf8, roughness: 0.35, metalness: 0.3 }));
          tank.position.y = 10.6; tank.castShadow = true; g.add(tank);
          const cap = new THREE.Mesh(new THREE.ConeGeometry(3.2, 1.8, 14), new THREE.MeshStandardMaterial({ color: 0x0284c7, roughness: 0.4 }));
          cap.position.y = 13.8; g.add(cap);
        } else if (type === 'treatment') {
          [-2.2, 2.2].forEach(bx => {
            const wall = new THREE.Mesh(new THREE.CylinderGeometry(2.05, 2.05, 1.4, 16), concMat);
            wall.position.set(bx, 0.85, -1.1); g.add(wall);
            const water = new THREE.Mesh(new THREE.CylinderGeometry(1.82, 1.82, 1.15, 16), new THREE.MeshBasicMaterial({ color: 0x0ea5e9 }));
            water.position.set(bx, 0.96, -1.1); g.add(water);
            const bridge = new THREE.Group();
            bridge.position.set(bx, 1.65, -1.1);
            const arm = new THREE.Mesh(new THREE.BoxGeometry(3.7, 0.22, 0.32), trimMetalMat);
            bridge.add(arm);
            g.add(bridge);
            this.clarifiers.push(bridge);
          });
          const house = new THREE.Mesh(new THREE.BoxGeometry(6.8, 2.6, 2.4), concMat);
          house.position.set(0, 1.48, 2.6); house.castShadow = true; g.add(house);
        } else if (type === 'metrostation') {
          const base = new THREE.Mesh(new THREE.BoxGeometry(7.8, 1.4, 6.4), concMat);
          base.position.y = 0.85; g.add(base);
          const canopy = new THREE.Mesh(
            new THREE.BoxGeometry(6.8, 0.32, 5.2),
            new THREE.MeshStandardMaterial({ color: 0x7c3aed, transparent: true, opacity: 0.72, roughness: 0.15, metalness: 0.4 })
          );
          canopy.position.y = 4.0; canopy.castShadow = true; g.add(canopy);
          [[-3.0, -2.2], [3.0, -2.2], [-3.0, 2.2], [3.0, 2.2]].forEach(([px, pz]) => {
            const p = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.14, 3.2, 6), trimMetalMat);
            p.position.set(px, 2.4, pz); g.add(p);
          });
          const sign = new THREE.Mesh(new THREE.CylinderGeometry(0.55, 0.55, 0.25, 12), new THREE.MeshBasicMaterial({ color: 0xa78bfa }));
          sign.rotation.x = Math.PI / 2; sign.position.set(0, 5.0, 2.7); g.add(sign);
        } else if (type === 'tower5g') {
          const mast = new THREE.Mesh(new THREE.CylinderGeometry(0.28, 0.88, 19.0, 4), new THREE.MeshStandardMaterial({ color: 0xcbd5e1, roughness: 0.4, metalness: 0.75 }));
          mast.position.y = 9.6; mast.castShadow = true; g.add(mast);
          [13.5, 16.5].forEach(hy => {
            const ring = new THREE.Mesh(new THREE.TorusGeometry(0.95, 0.12, 6, 12), trimMetalMat);
            ring.rotation.x = Math.PI / 2; ring.position.y = hy; g.add(ring);
            const glow = new THREE.Mesh(new THREE.SphereGeometry(0.32, 8, 8), new THREE.MeshBasicMaterial({ color: 0x22d3ee }));
            glow.position.set(1.0, hy, 0); g.add(glow);
          });
          const tip = new THREE.Mesh(new THREE.SphereGeometry(0.28, 8, 8), new THREE.MeshBasicMaterial({ color: 0xef4444 }));
          tip.position.y = 19.4; g.add(tip);
        }

        App.groups.buildings.add(g);
        c.buildingMesh = g;
        if (opts && opts.animate) Construction.start(gx, gz, g, !!opts.isUpgrade);
      },

      update(dt) {
        this.spinners.forEach(s => { s.rotation.z += dt * 1.45; });
        this.clarifiers.forEach(c => { c.rotation.y += dt * 0.45; });
        if (this.ferris) this.ferris.rotation.z += dt * 0.25;
        if (this.lighthouseBeam) this.lighthouseBeam.rotation.y += dt * 0.65;

        Construction.update(dt);

        // Emit steam from industrial smokestacks
        this._steamTimer += dt;
        if (this._steamTimer > 0.65) {
          this._steamTimer = 0;
          App.groups.buildings.children.forEach(g => {
            if (!g.userData || !g.userData.steamStacks) return;
            g.userData.steamStacks.forEach(st => {
              if (Math.random() > 0.6) return;
              const puff = new THREE.Mesh(
                new THREE.SphereGeometry(0.5 + Math.random() * 0.4, 6, 6),
                new THREE.MeshBasicMaterial({ color: 0xe2e8f0, transparent: true, opacity: 0.42, depthWrite: false })
              );
              puff.position.set(st.x, st.y, st.z);
              App.groups.particles.add(puff);
              this.steamPuffs.push({ mesh: puff, age: 0, maxAge: 2.2, vy: 3.1 });
            });
          });
        }

        for (let i = this.steamPuffs.length - 1; i >= 0; i--) {
          const p = this.steamPuffs[i];
          p.age += dt;
          p.mesh.position.y += dt * p.vy;
          p.mesh.position.x += dt * 0.85;
          const t = p.age / p.maxAge;
          p.mesh.scale.setScalar(1 + t * 1.6);
          p.mesh.material.opacity = Math.max(0, 0.45 * (1 - t));
          if (p.age >= p.maxAge) {
            App.groups.particles.remove(p.mesh);
            p.mesh.geometry.dispose();
            p.mesh.material.dispose();
            this.steamPuffs.splice(i, 1);
          }
        }
      }
    };

    // =========================================================================
    // 8. TRAFFIC (MULTI-PART CARS/BUSES, ARTICULATED VLT, METRO & SAILBOATS)
    // =========================================================================
    const Traffic = {
      vehicles: [],
      trams: [],
      metroTrains: [],
      boats: [],

      collectRoadTiles() {
        const list = [];
        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          if (App.grid[x][z].road) list.push({ x, z });
        }
        return list;
      },

      createCarMesh(isBus) {
        const g = new THREE.Group();
        const colors = [0xe11d48, 0x2563eb, 0xf8fafc, 0xf59e0b, 0x10b981, 0x475569];
        const col = isBus ? 0xfacc15 : colors[Math.floor(Math.random() * colors.length)];
        const body = new THREE.Mesh(
          new THREE.BoxGeometry(isBus ? 1.5 : 1.05, isBus ? 1.25 : 0.58, isBus ? 3.8 : 2.15),
          new THREE.MeshStandardMaterial({ color: col, roughness: 0.35, metalness: 0.45 })
        );
        body.position.y = isBus ? 0.82 : 0.45; g.add(body);
        if (!isBus) {
          const cab = new THREE.Mesh(new THREE.BoxGeometry(0.92, 0.46, 1.15), new THREE.MeshStandardMaterial({ color: 0x0f172a, roughness: 0.12, metalness: 0.8 }));
          cab.position.set(0, 0.9, -0.1); g.add(cab);
        }
        const hlMat = Glow.hl;
        const tlMat = Glow.tl;
        const zOff = isBus ? 1.92 : 1.09;
        [-0.36, 0.36].forEach(lx => {
          const hl = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.14, 0.08), hlMat); hl.position.set(lx, 0.48, zOff); g.add(hl);
          const tl = new THREE.Mesh(new THREE.BoxGeometry(0.18, 0.14, 0.08), tlMat); tl.position.set(lx, 0.48, -zOff); g.add(tl);
        });
        return g;
      },

      spawnOneVehicle(roads) {
        if (!roads.length) return;
        const tile = roads[Math.floor(Math.random() * roads.length)];
        const dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(([dx, dz]) => Roads.hasRoad(tile.x + dx, tile.z + dz));
        if (!dirs.length) return;
        const [dx, dz] = dirs[Math.floor(Math.random() * dirs.length)];
        const mesh = this.createCarMesh(Math.random() < 0.18);
        App.groups.vehicles.add(mesh);
        this.vehicles.push({ gx: tile.x, gz: tile.z, dx, dz, t: Math.random(), speed: 0.65 + Math.random() * 0.45, mesh });
      },

      spawnInitial(count = 24) {
        const roads = this.collectRoadTiles();
        for (let i = 0; i < count; i++) this.spawnOneVehicle(roads);
      },

      syncRoadVehicles() {
        for (let i = this.vehicles.length - 1; i >= 0; i--) {
          const v = this.vehicles[i];
          if (!Roads.hasRoad(v.gx, v.gz)) {
            App.groups.vehicles.remove(v.mesh);
            this.vehicles.splice(i, 1);
          }
        }
        const roads = this.collectRoadTiles();
        const target = roads.length < 2 ? 0 : Math.min(34, Math.max(2, Math.floor(roads.length * 0.45)));
        let tries = 0;
        while (this.vehicles.length < target && tries < target * 3) {
          this.spawnOneVehicle(roads);
          tries++;
        }
        while (this.vehicles.length > target) {
          const v = this.vehicles.pop();
          App.groups.vehicles.remove(v.mesh);
        }
      },

      createTramMesh() {
        const g = new THREE.Group();
        const bodyMat = new THREE.MeshStandardMaterial({ color: 0x0ea5e9, roughness: 0.28, metalness: 0.35 });
        [-4.2, 0, 4.2].forEach(oz => {
          const car = new THREE.Mesh(new THREE.BoxGeometry(1.55, 1.55, 3.8), bodyMat);
          car.position.set(0, 0.95, oz); g.add(car);
          const win = new THREE.Mesh(new THREE.BoxGeometry(1.6, 0.65, 3.1), new THREE.MeshBasicMaterial({ color: 0xfef3c7 }));
          win.position.set(0, 1.1, oz); g.add(win);
        });
        return g;
      },

      syncTrams() {
        this.trams.forEach(tr => App.groups.vehicles.remove(tr.mesh));
        this.trams = [];
        for (let x = 0; x < Config.GRID; x++) {
          let start = -1;
          for (let z = 0; z <= Config.GRID; z++) {
            const isVlt = z < Config.GRID && App.grid[x][z].road === 'vlt';
            if (isVlt && start === -1) start = z;
            else if (!isVlt && start !== -1) {
              if (z - start >= 2) {
                const mesh = this.createTramMesh();
                App.groups.vehicles.add(mesh);
                this.trams.push({ axis: 'z', fixed: x, start, end: z - 1, cur: start, dir: 1, mesh });
              }
              start = -1;
            }
          }
        }
        for (let z = 0; z < Config.GRID; z++) {
          let start = -1;
          for (let x = 0; x <= Config.GRID; x++) {
            const isVlt = x < Config.GRID && App.grid[x][z].road === 'vlt';
            if (isVlt && start === -1) start = x;
            else if (!isVlt && start !== -1) {
              if (x - start >= 2) {
                const mesh = this.createTramMesh();
                mesh.rotation.y = Math.PI / 2;
                App.groups.vehicles.add(mesh);
                this.trams.push({ axis: 'x', fixed: z, start, end: x - 1, cur: start, dir: 1, mesh });
              }
              start = -1;
            }
          }
        }
      },

      syncMetroTrains() {
        this.metroTrains = [];
        if (!UndergroundSystem.metroLines.length) return;
        UndergroundSystem.metroLines.forEach(pts => {
          if (pts.length < 2) return;
          const g = new THREE.Group();
          [-4.4, 0, 4.4].forEach(oz => {
            const car = new THREE.Mesh(new THREE.BoxGeometry(1.85, 1.75, 4.0), new THREE.MeshStandardMaterial({ color: 0xe2e8f0, metalness: 0.6, roughness: 0.3 }));
            car.position.set(0, 0, oz); g.add(car);
            const strip = new THREE.Mesh(new THREE.BoxGeometry(1.9, 0.55, 3.2), new THREE.MeshBasicMaterial({ color: 0x38bdf8 }));
            strip.position.set(0, 0.2, oz); g.add(strip);
          });
          App.groups.underground.add(g);
          this.metroTrains.push({ pts, segIdx: 0, t: 0, dir: 1, mesh: g });
        });
      },

      spawnSailboats() {
        for (let i = 0; i < 4; i++) {
          const g = new THREE.Group();
          const hull = new THREE.Mesh(new THREE.BoxGeometry(1.8, 0.75, 4.6), new THREE.MeshStandardMaterial({ color: i % 2 === 0 ? 0xf8fafc : 0x1e3a8a, roughness: 0.4 }));
          hull.position.y = 0.2; g.add(hull);
          const mast = new THREE.Mesh(new THREE.CylinderGeometry(0.08, 0.1, 5.2, 6), new THREE.MeshStandardMaterial({ color: 0xe2e8f0 }));
          mast.position.y = 2.8; g.add(mast);
          const sail = new THREE.Mesh(new THREE.ConeGeometry(1.6, 4.4, 3), new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: 0.65, side: THREE.DoubleSide }));
          sail.position.set(0, 3.0, -0.4); sail.scale.set(0.15, 1, 1); g.add(sail);
          App.groups.vehicles.add(g);
          this.boats.push({ mesh: g, x: -72 + i * 38, z: 74 + (i % 2) * 14, speed: 3.8 + i * 0.9, dir: i % 2 === 0 ? 1 : -1 });
        }
      },

      update(dt) {
        this.vehicles.forEach(v => {
          v.t += dt * v.speed;
          if (v.t >= 1) {
            v.t -= 1;
            v.gx += v.dx; v.gz += v.dz;
            const dirs = [[1, 0], [-1, 0], [0, 1], [0, -1]].filter(([dx, dz]) => Roads.hasRoad(v.gx + dx, v.gz + dz));
            if (!dirs.length) { v.t = 0; return; }
            const forward = dirs.filter(([dx, dz]) => !(dx === -v.dx && dz === -v.dz));
            const pool = forward.length ? forward : dirs;
            const [ndx, ndz] = pool[Math.floor(Math.random() * pool.length)];
            v.dx = ndx; v.dz = ndz;
          }
          const nx = v.gx + v.dx, nz = v.gz + v.dz;
          if (!Roads.hasRoad(nx, nz)) { v.t = 0; return; }
          const p1 = App.gridToWorld(v.gx, v.gz);
          const p2 = App.gridToWorld(nx, nz);
          const laneOff = 1.6;
          const ox = -v.dz * laneOff, oz = v.dx * laneOff;
          const isWater = (App.grid[v.gx][v.gz].water || App.grid[nx][nz].water);
          v.mesh.position.set(p1.x + (p2.x - p1.x) * v.t + ox, Config.LAND_Y + (isWater ? 0.88 : 0.16), p1.z + (p2.z - p1.z) * v.t + oz);
          v.mesh.rotation.y = Math.atan2(v.dx, v.dz);
        });

        this.trams.forEach(tr => {
          tr.cur += dt * 1.45 * tr.dir;
          if (tr.cur >= tr.end) { tr.cur = tr.end; tr.dir = -1; }
          if (tr.cur <= tr.start) { tr.cur = tr.start; tr.dir = 1; }
          if (tr.axis === 'z') {
            const wp = App.gridToWorld(tr.fixed, tr.cur);
            tr.mesh.position.set(wp.x + (tr.dir > 0 ? 1.4 : -1.4), Config.LAND_Y + 0.18, wp.z);
          } else {
            const wp = App.gridToWorld(tr.cur, tr.fixed);
            tr.mesh.position.set(wp.x, Config.LAND_Y + 0.18, wp.z + (tr.dir > 0 ? 1.4 : -1.4));
          }
        });

        this.metroTrains.forEach(mt => {
          const a = mt.pts[mt.segIdx];
          const b = mt.pts[mt.segIdx + mt.dir];
          if (!a || !b) { mt.dir *= -1; return; }
          const distCells = Math.max(1, Math.hypot(b.gx - a.gx, b.gz - a.gz));
          mt.t += (dt * 2.5) / distCells;
          if (mt.t >= 1) {
            mt.t = 0;
            mt.segIdx += mt.dir;
            if (mt.segIdx >= mt.pts.length - 1) { mt.segIdx = mt.pts.length - 1; mt.dir = -1; }
            else if (mt.segIdx <= 0) { mt.segIdx = 0; mt.dir = 1; }
          }
          const curA = mt.pts[mt.segIdx];
          const curB = mt.pts[mt.segIdx + mt.dir] || curA;
          const pA = App.gridToWorld(curA.gx, curA.gz);
          const pB = App.gridToWorld(curB.gx, curB.gz);
          mt.mesh.position.set(pA.x + (pB.x - pA.x) * mt.t, -6.45, pA.z + (pB.z - pA.z) * mt.t);
          if (curA !== curB) mt.mesh.rotation.y = Math.atan2(pB.x - pA.x, pB.z - pA.z);
        });

        this.boats.forEach(b => {
          b.x += dt * b.speed * b.dir;
          if (b.x > 88) b.dir = -1;
          if (b.x < -88) b.dir = 1;
          b.mesh.position.set(b.x, Config.WATER_Y + Math.sin(Shaders.waterUniforms.uTime.value * 1.8 + b.z) * 0.15, b.z);
          b.mesh.rotation.y = b.dir > 0 ? Math.PI / 2 : -Math.PI / 2;
        });
      }
    };

    // =========================================================================
    // 9. INFRASTRUCTURE SIMULATION & ECONOMY LOOP
    // =========================================================================
    const InfraSim = {
      computeBudget() {
        let taxIncome = 0, upkeep = 0;
        const rateMult = App.state.taxRate / 9.0;
        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const c = App.grid[x][z];
          if (c.road) upkeep += (Config.TOOLS[c.road].maint || 6);
          if (!c.building) continue;
          const b = c.building;
          const cfg = Config.TOOLS[b.type];
          if (cfg && cfg.maint) upkeep += cfg.maint;
          const roadMult = c.roadAccess ? 1.0 : 0.25;
          if (b.type === 'zone_r') taxIncome += b.level * 95 * rateMult * roadMult;
          if (b.type === 'zone_c') taxIncome += b.level * 145 * rateMult * roadMult;
          if (b.type === 'zone_i') taxIncome += b.level * 130 * rateMult * roadMult;
        }
        const loanInterest = Math.round(App.state.loan * 0.012);
        return { taxIncome: Math.round(taxIncome), upkeep: Math.round(upkeep), loanInterest, net: Math.round(taxIncome - upkeep - loanInterest) };
      },

      recompute() {
        let pop = 0, pCap = 0, pUse = 0, wCap = 0, wUse = 0, leaks = 0, noRoad = 0;
        const pSources = [], wSources = [], fSources = [];

        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const c = App.grid[x][z];
          c.powered = false; c.watered = false; c.fiber = false;
          c.roadAccess = Roads.hasRoad(x + 1, z) || Roads.hasRoad(x - 1, z) || Roads.hasRoad(x, z + 1) || Roads.hasRoad(x, z - 1);
          if (c.leaking) leaks++;
          if (!c.building) continue;
          const b = c.building;
          if (b.type === 'wind') { pCap += 85; pSources.push([x, z, 9]); }
          else if (b.type === 'substation') { pCap += 35; pSources.push([x, z, 6]); }
          else if (b.type === 'watertower') { wCap += 120; wSources.push([x, z, 8]); }
          else if (b.type === 'treatment') { wCap += 180; wSources.push([x, z, 11]); }
          else if (b.type === 'tower5g') { fSources.push([x, z, 9]); }
        }

        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const c = App.grid[x][z];
          if (pSources.some(([sx, sz, r]) => Math.hypot(x - sx, z - sz) <= r)) c.powered = true;
          if (wSources.some(([sx, sz, r]) => Math.hypot(x - sx, z - sz) <= r) && !c.leaking) c.watered = true;
          if (fSources.some(([sx, sz, r]) => Math.hypot(x - sx, z - sz) <= r)) c.fiber = true;
          if (c.building && c.building.type.startsWith('zone_')) {
            const lv = c.building.level;
            const mult = c.roadAccess ? 1.0 : 0.25;
            if (!c.roadAccess) noRoad++;
            if (c.building.type === 'zone_r') { pop += Math.round(lv * 45 * mult); pUse += lv * 6; wUse += lv * 9; }
            else if (c.building.type === 'zone_c') { pop += Math.round(lv * 18 * mult); pUse += lv * 9; wUse += lv * 8; }
            else if (c.building.type === 'zone_i') { pUse += lv * 12; wUse += lv * 14; }
          }
        }

        App.state.pop = pop;
        App.state.powerCap = pCap; App.state.powerUse = pUse;
        App.state.waterCap = wCap; App.state.waterUse = wUse;
        App.state.leaks = leaks;
        App.state.noRoadCount = noRoad;

        const budget = this.computeBudget();
        App.state.lastNetCash = budget.net;

        const sym = App.state.lang === 'en' ? '$' : 'R$ ';
        document.getElementById('statMoney').textContent = App.state.sandbox ? '💰 ∞' : `💰 ${sym}${Math.round(App.state.money).toLocaleString('pt-BR')}`;
        const nf = document.getElementById('statNetFlow');
        if (nf) {
          nf.classList.toggle('hidden', App.state.sandbox);
          nf.textContent = `(${budget.net >= 0 ? '+' : ''}${sym}${budget.net})`;
          nf.className = `text-[9px] font-extrabold whitespace-nowrap ${budget.net >= 0 ? 'text-emerald-300/90' : 'text-rose-300'}`;
        }
        document.getElementById('statPop').textContent = `👥 ${pop.toLocaleString('pt-BR')}`;
        document.getElementById('statPower').textContent = `⚡ ${pUse}/${pCap} MW`;
        document.getElementById('statWater').textContent = `💧 ${wUse}/${wCap} m³`;
        document.getElementById('statSanit').textContent = `♻️ ${Math.max(40, 100 - leaks * 8)}%`;

        const wb = document.getElementById('warnBadge');
        if (leaks > 0) { wb.textContent = `⚠️ ${leaks} vazamento(s)`; wb.classList.remove('hidden'); }
        else if (noRoad > 0) { wb.textContent = `🚗 ${noRoad} sem via!`; wb.classList.remove('hidden'); }
        else if (pUse > pCap) { wb.textContent = '⚡ Falta Energia!'; wb.classList.remove('hidden'); }
        else if (wUse > wCap) { wb.textContent = '💧 Falta Água!'; wb.classList.remove('hidden'); }
        else wb.classList.add('hidden');

        App.rebuildOverlay();
        MissionSystem.evaluate();
      },

      tickEconomyAndGrowth() {
        Materials.tickProduction();
        const budget = this.computeBudget();
        const upgradeCandidates = [];
        const roadTiles = [];

        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const c = App.grid[x][z];
          if (c.road && !c.leaking) roadTiles.push(c);
          if (!c.building) continue;
          const b = c.building;
          if (b.type.startsWith('zone_') && b.level < 3 && c.powered && c.watered && c.roadAccess && !Construction.getAt(x, z)) {
            if (b.type === 'zone_r' && b.level === 2 && !Services.covered(x, z, 'school')) continue; // torre exige escola
            const cost = Materials.getUpgradeCost(b.type, b.level + 1);
            if (Materials.canAfford(cost)) upgradeCandidates.push({ x, z, b, cost });
          }
        }
        if (!App.state.sandbox) App.state.money += budget.net;

        if (App.state.pop >= 180 && roadTiles.length >= 8 && App.state.leaks < 2 && Math.random() < 0.08) {
          const pick = roadTiles[Math.floor(Math.random() * roadTiles.length)];
          pick.leaking = true;
          UndergroundSystem.buildAll();
          App.toast(`⚠️ Vazamento detectado na via (${pick.x}, ${pick.z})!`);
        }

        if (upgradeCandidates.length && Construction.sites.length < 2 && Math.random() < 0.25) {
          const pick = upgradeCandidates[Math.floor(Math.random() * upgradeCandidates.length)];
          Materials.spend(pick.cost);
          Buildings.place(pick.x, pick.z, pick.b.type, pick.b.level + 1, { animate: true, isUpgrade: true });
          SoundFX.upgrade();
        }
        const taxCfg = Config.TAX_RATES.find(t => t.rate === App.state.taxRate) || Config.TAX_RATES[1];
        App.state.demand.r = Math.max(15, Math.min(95, 72 + taxCfg.demandMod - Math.floor(App.state.pop / 120)));
        App.state.demand.c = Math.max(15, Math.min(95, 58 + taxCfg.demandMod + Math.floor(App.state.pop / 280)));
        App.state.demand.i = Math.max(15, Math.min(95, 48 + taxCfg.demandMod + Math.floor(Math.random() * 14)));
        document.getElementById('barDemR').style.height = App.state.demand.r + '%';
        document.getElementById('barDemC').style.height = App.state.demand.c + '%';
        document.getElementById('barDemI').style.height = App.state.demand.i + '%';
        this.recompute();
        App.scheduleAutosave();
      }
    };

    // =========================================================================
    // 10. 3D MAP POINTS & WAYPOINTS SYSTEM
    // =========================================================================
    const PointsSystem = {
      points: [],
      meshes: {},
      labels: {},
      nextId: 1,

      clear() {
        const grp = App.groups.points;
        while (grp.children.length) grp.remove(grp.children[0]);
        document.getElementById('pointLabelsLayer').innerHTML = '';
        this.points = []; this.meshes = {}; this.labels = {};
      },

      addPoint(gx, gz, type, title, desc = '', radius = 2, reqAction = 'none') {
        const pt = { id: 'pt_' + (this.nextId++), gx, gz, type, title, desc, radius, reqAction, done: false };
        this.points.push(pt);
        this.spawnVisual(pt);
        return pt;
      },

      removePoint(id) {
        const idx = this.points.findIndex(p => p.id === id);
        if (idx === -1) return;
        if (this.meshes[id]) { App.groups.points.remove(this.meshes[id]); delete this.meshes[id]; }
        if (this.labels[id]) { this.labels[id].remove(); delete this.labels[id]; }
        this.points.splice(idx, 1);
      },

      getAt(gx, gz) {
        return this.points.find(p => p.gx === gx && p.gz === gz) || null;
      },

      spawnVisual(pt) {
        const cfg = Config.POINT_TYPES[pt.type] || Config.POINT_TYPES.poi;
        const wp = App.gridToWorld(pt.gx, pt.gz);
        const g = new THREE.Group();
        g.position.set(wp.x, Config.LAND_Y + 0.25, wp.z);

        const ring = new THREE.Mesh(
          new THREE.RingGeometry(pt.radius * 4.5 - 0.5, pt.radius * 4.5, 28),
          new THREE.MeshBasicMaterial({ color: cfg.color, transparent: true, opacity: 0.55, side: THREE.DoubleSide })
        );
        ring.rotation.x = -Math.PI / 2; ring.position.y = 0.08; g.add(ring);

        const beam = new THREE.Mesh(
          new THREE.CylinderGeometry(0.28, 0.28, 18, 10),
          new THREE.MeshBasicMaterial({ color: cfg.color, transparent: true, opacity: 0.45 })
        );
        beam.position.y = 9; g.add(beam);

        const pin = new THREE.Mesh(
          new THREE.OctahedronGeometry(1.35, 0),
          new THREE.MeshStandardMaterial({ color: cfg.color, emissive: cfg.color, emissiveIntensity: 0.5, roughness: 0.25 })
        );
        pin.position.y = 18.5; g.add(pin);
        g.userData.pin = pin;

        App.groups.points.add(g);
        this.meshes[pt.id] = g;

        const el = document.createElement('div');
        el.className = 'pt-label';
        el.style.background = cfg.css;
        el.textContent = `${cfg.icon} ${pt.title}`;
        el.onclick = () => {
          App.focusGrid(pt.gx, pt.gz);
          App.openInspector(pt.gx, pt.gz);
        };
        document.getElementById('pointLabelsLayer').appendChild(el);
        this.labels[pt.id] = el;
      },

      rebuildAll() {
        const list = this.points.slice();
        const grp = App.groups.points;
        while (grp.children.length) grp.remove(grp.children[0]);
        document.getElementById('pointLabelsLayer').innerHTML = '';
        this.meshes = {}; this.labels = {};
        list.forEach(p => this.spawnVisual(p));
      },

      checkActionsAround(gx, gz, action) {
        this.points.forEach(pt => {
          if (pt.done || pt.reqAction !== action) return;
          if (Math.hypot(pt.gx - gx, pt.gz - gz) <= pt.radius + 0.6) {
            pt.done = true;
            App.toast(`📍 Ponto concluído: ${pt.title}!`);
            MissionSystem.evaluate();
          }
        });
      },

      update(time) {
        const layer = document.getElementById('pointLabelsLayer');
        if (App.photoMode) { layer.style.opacity = '0'; return; }
        layer.style.opacity = '1';
        const w = window.innerWidth, h = window.innerHeight;
        this.points.forEach(pt => {
          const g = this.meshes[pt.id];
          const el = this.labels[pt.id];
          if (!g || !el) return;
          if (g.userData.pin) {
            g.userData.pin.rotation.y = time * 1.8;
            g.userData.pin.position.y = 18.5 + Math.sin(time * 2.5) * 0.9;
          }
          const proj = new THREE.Vector3(g.position.x, g.position.y + 21, g.position.z).project(App.camera);
          if (proj.z > 1 || proj.x < -1.1 || proj.x > 1.1 || proj.y < -1.1 || proj.y > 1.1) {
            el.style.display = 'none';
          } else {
            el.style.display = 'block';
            el.style.left = ((proj.x * 0.5 + 0.5) * w) + 'px';
            el.style.top = ((-proj.y * 0.5 + 0.5) * h) + 'px';
            el.style.opacity = pt.done ? '0.5' : '1';
          }
        });
      }
    };

    // =========================================================================
    // 11. MISSION CREATOR, PLAYTEST MODE & FEEDBACK LOG
    // =========================================================================
    const MissionSystem = {
      missions: [],
      feedback: [],
      trackerCollapsed: false,
      activeTab: 'missions',
      playtest: { active: false, startMs: 0, snapshot: null, celebrated: false },

      loadSavedFeedback() {
        try {
          const raw = localStorage.getItem(ProjectIO.FEEDBACK_KEY);
          if (raw) this.feedback = JSON.parse(raw);
        } catch (err) {}
      },

      saveFeedback() {
        try {
          localStorage.setItem(ProjectIO.FEEDBACK_KEY, JSON.stringify(this.feedback.slice(0, 60)));
        } catch (err) {}
      },

      seedStarterCampaign() {
        const en = App.state.lang === 'en';
        this.missions = [
          { id: 'st1', title: en ? 'Lay 4 Road Tiles' : 'Traçar 4 trechos de via', desc: '', type: 'roads', target: 4, reward: 4000, done: false, claimed: false },
          { id: 'st2', title: en ? 'Build Power & Water' : 'Construir Energia & Água', desc: '', type: 'utils', target: 2, reward: 6000, done: false, claimed: false },
          { id: 'st3', title: en ? 'Reach 90 Residents' : 'Alcançar 90 habitantes', desc: '', type: 'pop', target: 90, reward: 8000, done: false, claimed: false },
          { id: 'st4', title: en ? 'Build 1 Industrial Zone' : 'Construir 1 Zona Industrial', desc: '', type: 'ind_count', target: 1, reward: 7500, done: false, claimed: false },
          { id: 'st5', title: en ? 'Grow to 300 Residents' : 'Crescer para 300 habitantes', desc: '', type: 'pop', target: 300, reward: 15000, done: false, claimed: false },
          { id: 'st6', title: en ? 'Add 5G Tower or Metro' : 'Adicionar Torre 5G ou Metrô', desc: '', type: 'transit_count', target: 1, reward: 20000, done: false, claimed: false }
        ];
        this.evaluate();
      },

      seedDemo() {
        this.missions = [
          { id: 'm1', title: 'Reparar Vazamento', desc: 'Inspecione e repare o cano vazando na avenida.', type: 'leaks', target: 0, reward: 6500, done: false, claimed: false },
          { id: 'm2', title: 'Alcançar 1.800 habitantes', desc: 'Construa e evolua zonas residenciais.', type: 'pop', target: 1800, reward: 12000, done: false, claimed: false },
          { id: 'm3', title: 'Expandir Margem Leste', desc: 'Construa um edifício próximo ao ponto de obra Leste.', type: 'point', target: 1, pointId: null, reward: 9000, done: false, claimed: false }
        ];
        const ptEast = PointsSystem.points.find(p => p.type === 'zone');
        if (ptEast) this.missions[2].pointId = ptEast.id;
        this.evaluate();
      },

      getMetric(m) {
        if (m.type === 'pop') return App.state.pop;
        if (m.type === 'money') return Math.round(App.state.money);
        if (m.type === 'roads') {
          let n = 0;
          for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) if (App.grid[x][z].road) n++;
          return n;
        }
        if (m.type === 'buildings') {
          let n = 0;
          for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) if (App.grid[x][z].building) n++;
          return n;
        }
        if (m.type === 'utils') {
          let hasP = 0, hasW = 0;
          for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
            const b = App.grid[x][z].building;
            if (!b) continue;
            if (b.type === 'wind' || b.type === 'substation') hasP = 1;
            if (b.type === 'watertower' || b.type === 'treatment') hasW = 1;
          }
          return hasP + hasW;
        }
        if (m.type === 'ind_count') {
          let n = 0;
          for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
            if (App.grid[x][z].building && App.grid[x][z].building.type === 'zone_i') n++;
          }
          return n;
        }
        if (m.type === 'transit_count') {
          let n = 0;
          for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
            const b = App.grid[x][z].building;
            if (b && (b.type === 'tower5g' || b.type === 'metrostation')) n++;
          }
          return n;
        }
        if (m.type === 'leaks') return App.state.leaks === 0 ? 1 : 0;
        if (m.type === 'point') {
          const p = PointsSystem.points.find(pt => pt.id === m.pointId);
          return (p && p.done) ? 1 : 0;
        }
        return m.done ? 1 : 0;
      },

      evaluate() {
        let doneCount = 0;
        this.missions.forEach(m => {
          const wasDone = !!m.done;
          const val = this.getMetric(m);
          const goal = m.type === 'leaks' || m.type === 'point' || m.type === 'manual' ? 1 : Math.max(1, m.target);
          m.progressVal = val;
          m.goalVal = goal;
          if (val >= goal) m.done = true;
          if (!wasDone && m.done && App.state.started) {
            SoundFX.chime();
            App.toast(`✅ Missão concluída: ${m.title}!`);
          }
          if (m.done) doneCount++;
        });
        this.renderTracker();
        if (this.playtest.active) {
          document.getElementById('ptMissionProgress').textContent = `${doneCount}/${this.missions.length} missões`;
          if (this.missions.length > 0 && doneCount === this.missions.length && !this.playtest.celebrated) {
            this.playtest.celebrated = true;
            App.toast('🏆 Todas as missões de teste foram concluídas!');
            this.openFeedbackModal(true);
          }
        }
      },

      renderTracker() {
        const list = document.getElementById('trackerList');
        if (!list) return;
        if (this.trackerCollapsed) { list.innerHTML = ''; return; }
        if (!this.missions.length) {
          list.innerHTML = `<div class="text-[9.5px] text-slate-400">Nenhuma missão ainda. Clique em <b>🎯 Missões</b>.</div>`;
          return;
        }
        list.innerHTML = this.missions.map(m => {
          const pct = Math.min(100, Math.round(((m.progressVal || 0) / (m.goalVal || 1)) * 100));
          return `
            <div class="rounded-xl bg-slate-900/75 border ${m.done ? 'border-emerald-400/50' : 'border-slate-700/60'} p-2 flex flex-col gap-1">
              <div class="flex items-center justify-between gap-1 text-[10px] font-bold ${m.done ? 'text-emerald-300' : 'text-slate-100'}">
                <span class="truncate">${m.done ? '✅' : '▫️'} ${escapeHtml(m.title)}</span>
                ${m.done && !m.claimed ? `<button data-claim="${escapeHtml(m.id)}" class="px-1.5 py-0.5 rounded bg-emerald-600 text-[8.5px] text-white font-extrabold shrink-0">+R$${Number(m.reward) || 0}</button>` : ''}
              </div>
              <div class="w-full h-1.5 bg-slate-800 rounded-full overflow-hidden">
                <div class="h-full ${m.done ? 'bg-emerald-400' : 'bg-indigo-400'} transition-all duration-300" style="width:${pct}%"></div>
              </div>
            </div>
          `;
        }).join('');
        list.querySelectorAll('[data-claim]').forEach(btn => {
          btn.onclick = () => {
            const m = this.missions.find(x => x.id === btn.dataset.claim);
            if (!m || m.claimed) return;
            m.claimed = true;
            if (!App.state.sandbox) App.state.money += m.reward;
            SoundFX.chime();
            InfraSim.recompute();
            App.toast(`💰 Recompensa recebida: +R$ ${m.reward.toLocaleString('pt-BR')}!`);
            App.scheduleAutosave();
          };
        });
      },

      openModal(tab = 'missions') {
        this.activeTab = tab;
        document.getElementById('missionsModal').classList.remove('hidden');
        document.querySelectorAll('.mtab-btn').forEach(b => {
          const act = b.dataset.mtab === tab;
          b.className = `mtab-btn px-2 py-0.5 rounded-md text-[10px] font-bold ${act ? 'bg-indigo-600 text-white' : 'text-slate-300'}`;
        });
        this.renderModal();
      },

      renderModal() {
        const body = document.getElementById('missionsModalBody');
        if (this.activeTab === 'missions') {
          const ptOpts = PointsSystem.points.map(p => `<option value="${escapeHtml(p.id)}">${escapeHtml(p.title)} (${p.gx},${p.gz})</option>`).join('');
          body.innerHTML = `
            <div class="rounded-2xl bg-slate-900/80 border border-slate-700/70 p-3 flex flex-col gap-2">
              <div class="text-[11px] font-extrabold text-indigo-300">+ Nova Missão</div>
              <div class="grid grid-cols-1 sm:grid-cols-2 gap-2">
                <input id="newMTitle" type="text" placeholder="Título da missão" class="rounded-xl bg-slate-950 border border-slate-700 px-2.5 py-1.5 text-xs text-white outline-none" />
                <select id="newMType" class="rounded-xl bg-slate-950 border border-slate-700 px-2 py-1.5 text-xs text-white outline-none">
                  <option value="pop">População (Meta)</option>
                  <option value="money">Saldo R$ (Meta)</option>
                  <option value="roads">Qtd. Ruas</option>
                  <option value="buildings">Qtd. Edifícios</option>
                  <option value="ind_count">Qtd. Indústrias</option>
                  <option value="transit_count">Qtd. 5G / Metrô</option>
                  <option value="leaks">Reparar Todos Vazamentos</option>
                  <option value="point">Concluir Ponto 3D</option>
                  <option value="manual">Checklist Manual</option>
                </select>
                <input id="newMTarget" type="number" value="500" placeholder="Meta numérica" class="rounded-xl bg-slate-950 border border-slate-700 px-2.5 py-1.5 text-xs text-white outline-none" />
                <input id="newMReward" type="number" value="8000" placeholder="Recompensa R$" class="rounded-xl bg-slate-950 border border-slate-700 px-2.5 py-1.5 text-xs text-emerald-300 outline-none" />
              </div>
              <select id="newMPoint" class="rounded-xl bg-slate-950 border border-slate-700 px-2 py-1.5 text-xs text-slate-200 outline-none">${ptOpts || '<option value="">Sem pontos 3D no mapa</option>'}</select>
              <button id="btnAddMission" class="py-1.5 rounded-xl bg-indigo-600 hover:bg-indigo-500 text-white text-xs font-extrabold transition">Adicionar Missão</button>
            </div>
            <div class="flex flex-col gap-2">
              ${this.missions.map(m => `
                <div class="rounded-xl bg-slate-900/65 border border-slate-700/60 p-2.5 flex items-center justify-between gap-2 text-xs">
                  <div>
                    <div class="font-bold text-white">${m.done ? '✅' : '🎯'} ${escapeHtml(m.title)}</div>
                    <div class="text-[10px] text-slate-400">Tipo: ${escapeHtml(m.type)} · Meta: ${m.goalVal || m.target} · Recompensa: R$ ${Number(m.reward) || 0}</div>
                  </div>
                  <div class="flex items-center gap-1">
                    ${m.type === 'manual' ? `<button data-mdone="${escapeHtml(m.id)}" class="px-2 py-1 rounded-lg bg-emerald-600/80 text-white text-[10px] font-bold">OK</button>` : ''}
                    <button data-mdel="${escapeHtml(m.id)}" class="px-2 py-1 rounded-lg bg-rose-600/75 text-white text-[10px] font-bold">✕</button>
                  </div>
                </div>
              `).join('') || '<div class="text-xs text-slate-400 text-center py-4">Sem missões criadas.</div>'}
            </div>
          `;
          document.getElementById('btnAddMission').onclick = () => {
            const title = document.getElementById('newMTitle').value.trim() || 'Nova Missão';
            const type = document.getElementById('newMType').value;
            const target = parseInt(document.getElementById('newMTarget').value, 10) || 1;
            const reward = parseInt(document.getElementById('newMReward').value, 10) || 5000;
            const pointId = document.getElementById('newMPoint').value || null;
            this.missions.push({ id: 'm_' + Date.now(), title, desc: '', type, target, reward, pointId, done: false, claimed: false });
            this.evaluate();
            this.renderModal();
          };
          body.querySelectorAll('[data-mdel]').forEach(b => b.onclick = () => {
            this.missions = this.missions.filter(x => x.id !== b.dataset.mdel);
            this.evaluate(); this.renderModal();
          });
          body.querySelectorAll('[data-mdone]').forEach(b => b.onclick = () => {
            const m = this.missions.find(x => x.id === b.dataset.mdone);
            if (m) m.done = true;
            this.evaluate(); this.renderModal();
          });
        } else if (this.activeTab === 'points') {
          body.innerHTML = PointsSystem.points.map(p => {
            const cfg = Config.POINT_TYPES[p.type] || Config.POINT_TYPES.poi;
            return `
              <div class="rounded-xl bg-slate-900/75 border border-slate-700/60 p-2.5 flex items-center justify-between gap-2 text-xs">
                <div>
                  <div class="font-bold text-white">${cfg.icon} ${escapeHtml(p.title)} ${p.done ? '<span class="text-emerald-300">(Concluído)</span>' : ''}</div>
                  <div class="text-[10px] text-slate-400">(${p.gx}, ${p.gz}) · Raio ${p.radius} · Ação: ${escapeHtml(p.reqAction)}</div>
                </div>
                <div class="flex gap-1">
                  <button data-pgo="${escapeHtml(p.id)}" class="px-2 py-1 rounded-lg bg-sky-600 text-white text-[10px] font-bold">Ir</button>
                  <button data-pdel="${escapeHtml(p.id)}" class="px-2 py-1 rounded-lg bg-rose-600 text-white text-[10px] font-bold">✕</button>
                </div>
              </div>
            `;
          }).join('') || '<div class="text-xs text-slate-400 text-center py-6">Use a aba <b>📍 Pontos</b> na barra inferior para posicionar marcadores 3D no mapa.</div>';
          body.querySelectorAll('[data-pgo]').forEach(b => b.onclick = () => {
            const pt = PointsSystem.points.find(x => x.id === b.dataset.pgo);
            if (pt) { App.focusGrid(pt.gx, pt.gz); App.openInspector(pt.gx, pt.gz); document.getElementById('missionsModal').classList.add('hidden'); }
          });
          body.querySelectorAll('[data-pdel]').forEach(b => b.onclick = () => {
            PointsSystem.removePoint(b.dataset.pdel); this.renderModal();
          });
        } else {
          body.innerHTML = this.feedback.map(f => `
            <div class="rounded-xl bg-slate-900/75 border border-slate-700/60 p-2.5 text-xs flex flex-col gap-1">
              <div class="flex justify-between font-bold text-white"><span>${escapeHtml(f.author)}</span><span class="text-amber-300">${'★'.repeat(Math.max(1, Math.min(5, Number(f.rating) || 5)))}</span></div>
              <div class="text-[11px] text-slate-200">${escapeHtml(f.notes)}</div>
              <div class="text-[9px] text-slate-400">${escapeHtml(f.date)} · Tempo: ${escapeHtml(f.elapsed)}</div>
            </div>
          `).join('') || '<div class="text-xs text-slate-400 text-center py-6">Nenhum feedback de teste registrado ainda. Clique em <b>▶️ Testar</b> para abrir o modo teste!</div>';
        }
      },

      startPlaytest() {
        if (this.playtest.active) return;
        this.playtest.snapshot = ProjectIO.serialize();
        this.playtest.active = true;
        this.playtest.startMs = Date.now();
        this.playtest.celebrated = false;
        document.getElementById('playtestBanner').classList.remove('hidden');
        document.getElementById('btnStartPlaytest').classList.add('hidden');
        const spawn = PointsSystem.points.find(p => p.type === 'spawn');
        if (spawn) App.focusGrid(spawn.gx, spawn.gz);
        this.evaluate();
        App.toast('▶️ Modo Teste iniciado! Suas alterações serão restauradas ao sair.');
      },

      stopPlaytest() {
        if (!this.playtest.active) return;
        const keptFeedback = this.feedback.slice();
        this.playtest.active = false;
        document.getElementById('playtestBanner').classList.add('hidden');
        document.getElementById('btnStartPlaytest').classList.remove('hidden');
        if (this.playtest.snapshot) ProjectIO.applySerialized(this.playtest.snapshot);
        this.feedback = keptFeedback;
        this.playtest.snapshot = null;
        App.toast('↩ Editor restaurado com feedback preservado.');
      },

      openFeedbackModal(victory) {
        document.getElementById('fbTitle').textContent = victory ? '🏆 Teste Concluído! Deixe seu Feedback' : '📝 Feedback de Teste';
        const wrap = document.getElementById('fbExternalWrap');
        const link = document.getElementById('fbExternalLink');
        if (EXTERNAL_FEEDBACK_URL) {
          link.href = EXTERNAL_FEEDBACK_URL;
          wrap.classList.remove('hidden');
        } else {
          wrap.classList.add('hidden');
        }
        document.getElementById('testFeedbackModal').classList.remove('hidden');
      },

      submitFeedback() {
        const author = document.getElementById('fbAuthor').value.trim() || 'Testador';
        const rating = parseInt(document.getElementById('fbRating').value, 10) || 5;
        const notes = document.getElementById('fbNotes').value.trim() || 'Ótima cidade!';
        const elapsed = document.getElementById('ptTimer').textContent || '00:00';
        this.feedback.unshift({ author, rating, notes, elapsed, date: new Date().toLocaleString('pt-BR') });
        this.saveFeedback();
        document.getElementById('testFeedbackModal').classList.add('hidden');
        document.getElementById('fbNotes').value = '';
        SoundFX.repair();
        App.toast('Registro de feedback salvo!');
      },

      updateTimer() {
        if (!this.playtest.active) return;
        const sec = Math.floor((Date.now() - this.playtest.startMs) / 1000);
        const mm = String(Math.floor(sec / 60)).padStart(2, '0');
        const ss = String(sec % 60).padStart(2, '0');
        document.getElementById('ptTimer').textContent = `${mm}:${ss}`;
      }
    };

    // =========================================================================
    // 12. PROJECT SAVE / LOAD / EXPORT / IMPORT
    // =========================================================================
    const ProjectIO = {
      STORAGE_KEY: 'urbarys_project_v1',
      AUTOSAVE_KEY: 'urbarys_autosave_v1',
      FEEDBACK_KEY: 'urbarys_feedback_v1',

      serialize() {
        const tiles = [];
        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const c = App.grid[x][z];
          if (c.road || c.building || c.leaking || c.hasTreeProp || c.water !== App.isDefaultWater(x, z)) {
            tiles.push({
              x, z, water: c.water, road: c.road, leaking: c.leaking,
              building: c.building ? { type: c.building.type, level: c.building.level } : null,
              hasTreeProp: !!c.hasTreeProp
            });
          }
        }
        return {
          version: 3,
          cityName: App.state.cityName,
          money: App.state.money,
          taxRate: App.state.taxRate,
          loan: App.state.loan,
          sandbox: App.state.sandbox,
          lang: App.state.lang,
          hasLandmarks: App.state.hasLandmarks,
          metroLines: JSON.parse(JSON.stringify(UndergroundSystem.metroLines)),
          tiles,
          materials: JSON.parse(JSON.stringify(Materials.stock)),
          points: JSON.parse(JSON.stringify(PointsSystem.points)),
          missions: JSON.parse(JSON.stringify(MissionSystem.missions)),
          feedback: JSON.parse(JSON.stringify(MissionSystem.feedback))
        };
      },

      applySerialized(data) {
        if (!data || !Array.isArray(data.tiles)) throw new Error('Formato de projeto inválido.');
        Construction.clearAll();
        ['roads', 'underground', 'buildings', 'vehicles', 'particles', 'overlays', 'preview', 'points'].forEach(k => {
          while (App.groups[k].children.length) App.groups[k].remove(App.groups[k].children[0]);
        });
        Traffic.vehicles = []; Traffic.trams = []; Traffic.metroTrains = []; Traffic.boats = [];
        Buildings.spinners = []; Buildings.clarifiers = []; Buildings.steamPuffs = [];
        Buildings.ferris = null; Buildings.lighthouseBeam = null;
        UndergroundSystem.metroLines = [];

        App.buildTerrainAndCutaway();
        App.state.cityName = typeof data.cityName === 'string' && data.cityName.trim() ? data.cityName.trim() : 'Nova Urbarys';
        App.state.money = typeof data.money === 'number' ? data.money : Config.CAREER_START_MONEY;
        App.state.taxRate = [6, 9, 13].includes(data.taxRate) ? data.taxRate : 9;
        App.state.loan = typeof data.loan === 'number' ? Math.max(0, data.loan) : 0;
        App.state.sandbox = !!data.sandbox;
        App.state.hasLandmarks = !!data.hasLandmarks;
        document.getElementById('hudCitySub').textContent = App.state.cityName;

        if (data.materials) Materials.stock = Object.assign({}, Config.CAREER_START_MATS, data.materials);
        else Materials.stock = Object.assign({}, Config.CAREER_START_MATS);
        Materials.updateHUD();
        App.syncSandboxBtn();

        data.tiles.forEach(t => {
          if (!App.grid[t.x] || !App.grid[t.x][t.z]) return;
          const c = App.grid[t.x][t.z];
          if (typeof t.water === 'boolean' && t.water !== c.water) App.setTileWater(t.x, t.z, t.water);
          c.road = t.road || null;
          c.leaking = !!t.leaking;
          if (t.building) Buildings.place(t.x, t.z, t.building.type, t.building.level || 1);
          else if (t.hasTreeProp && !c.water && !c.road) {
            const tr = Buildings.createTreeMesh(0.95);
            const wp = App.gridToWorld(t.x, t.z);
            tr.position.set(wp.x, Config.LAND_Y, wp.z);
            App.groups.buildings.add(tr);
            c.propMesh = tr; c.hasTreeProp = true;
          }
        });

        PointsSystem.points = Array.isArray(data.points) ? JSON.parse(JSON.stringify(data.points)) : [];
        PointsSystem.rebuildAll();
        MissionSystem.missions = Array.isArray(data.missions) ? JSON.parse(JSON.stringify(data.missions)) : [];
        if (Array.isArray(data.feedback) && data.feedback.length) {
          MissionSystem.feedback = JSON.parse(JSON.stringify(data.feedback));
        }

        if (App.state.hasLandmarks) Buildings.addCoastalLandmarks();
        Roads.rebuildAll();
        if (Array.isArray(data.metroLines) && data.metroLines.length) {
          UndergroundSystem.metroLines = JSON.parse(JSON.stringify(data.metroLines));
          UndergroundSystem.buildAll();
        } else {
          UndergroundSystem.syncMetroFromStations();
        }
        Traffic.syncRoadVehicles();
        Traffic.syncTrams();
        Traffic.spawnSailboats();
        if (data.lang === 'en' || data.lang === 'pt') I18N.apply(data.lang);
        else InfraSim.recompute();
      },

      hasAutosave() {
        try { return !!localStorage.getItem(this.AUTOSAVE_KEY); } catch (err) { return false; }
      },

      autosave() {
        if (!App.state.started || MissionSystem.playtest.active) return;
        try { localStorage.setItem(this.AUTOSAVE_KEY, JSON.stringify(this.serialize())); } catch (err) {}
      },

      loadAutosave() {
        try {
          const raw = localStorage.getItem(this.AUTOSAVE_KEY);
          if (!raw) return false;
          this.applySerialized(JSON.parse(raw));
          return true;
        } catch (err) { return false; }
      },

      saveLocal() {
        try {
          localStorage.setItem(this.STORAGE_KEY, JSON.stringify(this.serialize()));
          this.autosave();
          SoundFX.repair();
          App.toast('💾 Cidade salva neste navegador!');
        } catch (err) {
          App.toast('Erro ao salvar no localStorage.');
        }
      },

      loadLocal() {
        try {
          const raw = localStorage.getItem(this.STORAGE_KEY) || localStorage.getItem(this.AUTOSAVE_KEY);
          if (!raw) { App.toast('Nenhum projeto salvo encontrado.'); return; }
          this.applySerialized(JSON.parse(raw));
          App.toast('📂 Cidade carregada!');
        } catch (err) {
          App.toast('Falha ao carregar projeto salvo.');
        }
      },

      downloadJson() {
        const str = JSON.stringify(this.serialize(), null, 2);
        const blob = new Blob([str], { type: 'application/json' });
        const a = document.createElement('a');
        a.href = URL.createObjectURL(blob);
        const slug = App.state.cityName.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '') || 'cidade';
        a.download = `urbarys-${slug}.json`;
        a.click();
        URL.revokeObjectURL(a.href);
        App.toast('⬇️ Arquivo JSON baixado!');
      },

      copyJson() {
        const str = JSON.stringify(this.serialize());
        const ta = document.createElement('textarea');
        ta.value = str;
        document.body.appendChild(ta);
        ta.select();
        document.execCommand('copy');
        document.body.removeChild(ta);
        App.toast('📋 JSON copiado para a área de transferência!');
      }
    };

    // =========================================================================
    // 13. MAIN APPLICATION CONTROLLER
    // =========================================================================
    const App = {
      scene: null, camera: null, renderer: null,
      sunLight: null, fillLight: null, hemiLight: null, ambLight: null,
      groups: {}, grid: [], pickTiles: [], surfaceMats: [], tileMeshes: [],
      sharedWaterMat: null,
      raycaster: new THREE.Raycaster(),
      camTarget: new THREE.Vector3(0, 0, 6),
      camOrbit: { yaw: 0.72, pitch: 0.54, dist: 168 },
      hoverCell: null,
      ghostMesh: null,
      photoMode: false,
      lastFrameTime: 0,
      ecoTimer: 0,
      signalTimer: 0,
      signalPhase: 0,
      signalNSGreen: true,
      state: {
        cityName: 'Nova Urbarys', started: false, lang: 'pt', quality: 'high',
        money: 85000, taxRate: 9, loan: 0, lastNetCash: 0, noRoadCount: 0,
        pop: 0, speed: 1, view: 'surface', xrayOpacity: 0.22,
        cat: 'inspect', tool: 'inspect', weather: 'golden', selected: null,
        sandbox: false, brushMode: false, buildLevel: 1, hasLandmarks: false,
        powerCap: 0, powerUse: 0, waterCap: 0, waterUse: 0, leaks: 0,
        demand: { r: 68, c: 54, i: 45 }
      },
      lastBrushKey: null,
      _autosaveDebounce: null,
      _warnedNoRoad: false,

      scheduleAutosave() {
        clearTimeout(this._autosaveDebounce);
        this._autosaveDebounce = setTimeout(() => ProjectIO.autosave(), 1800);
      },

      clampCameraTarget() {
        this.camTarget.x = Math.max(-115, Math.min(255, this.camTarget.x));
        this.camTarget.z = Math.max(-115, Math.min(255, this.camTarget.z));
      },

      setQuality(level) {
        this.state.quality = level;
        const map = { high: [Math.min(window.devicePixelRatio || 1, 2), true], medium: [1.0, true], low: [0.85, false] };
        const [pr, sh] = map[level] || map.high;
        this.renderer.setPixelRatio(pr);
        this.resizePostFX();
        if (this.bloomPass) this.bloomPass.enabled = level !== 'low' && !matchMedia('(pointer: coarse)').matches;
        this.setAO(level === 'high');
        this.renderer.shadowMap.enabled = sh;
        this.sunLight.castShadow = sh;
        document.querySelectorAll('.qual-btn').forEach(b => {
          const act = b.dataset.quality === level;
          b.className = `qual-btn px-2 py-1 rounded-lg text-[10px] font-bold ${act ? 'bg-sky-600 text-white' : 'bg-slate-800 text-slate-300'}`;
        });
        this.toast(`Gráficos: ${level === 'high' ? 'Alta' : (level === 'medium' ? 'Média' : 'Baixa')}`);
      },

      startFromMenu(mode) {
        const nameInput = document.getElementById('inputStartCityName').value.trim();
        this.state.cityName = nameInput || 'Nova Urbarys';
        document.getElementById('hudCitySub').textContent = this.state.cityName;
        this.state.started = true;
        document.getElementById('startOverlay').classList.add('hidden');

        if (mode === 'continue') {
          if (!ProjectIO.loadAutosave()) this.loadPreset('empty');
          else this.toast(`↺ Bem-vindo de volta a ${this.state.cityName}!`);
        } else if (mode === 'sandbox') {
          this.state.sandbox = true;
          this.loadPreset('empty');
          document.getElementById('presetSelect').value = 'empty';
          this.toast(`∞ ${this.state.cityName} criada em Modo Livre!`);
        } else if (mode === 'village') {
          this.state.sandbox = false;
          this.loadPreset('village');
          document.getElementById('presetSelect').value = 'village';
        } else if (mode === 'demo') {
          this.state.sandbox = false;
          this.loadPreset('demo');
          document.getElementById('presetSelect').value = 'demo';
        } else {
          this.state.sandbox = false;
          this.loadPreset('empty');
          document.getElementById('presetSelect').value = 'empty';
          this.toast(`🏗️ ${this.state.cityName} iniciada do zero! Trace suas primeiras vias.`);
        }
        SoundFX.chime();
        this.scheduleAutosave();
      },

      openFinanceModal() {
        document.getElementById('financeModal').classList.remove('hidden');
        this.renderFinanceModal();
      },

      renderFinanceModal() {
        const b = InfraSim.computeBudget();
        const body = document.getElementById('financeModalBody');
        body.innerHTML = `
          <div class="rounded-2xl bg-slate-900/80 border border-slate-700/70 p-3 flex flex-col gap-1.5 text-[11px]">
            <div class="flex justify-between"><span class="text-slate-300">Arrecadação de Impostos (${this.state.taxRate}%):</span><b class="text-emerald-300">+R$ ${b.taxIncome}</b></div>
            <div class="flex justify-between"><span class="text-slate-300">Manutenção (Vias &amp; Infra):</span><b class="text-rose-300">-R$ ${b.upkeep}</b></div>
            <div class="flex justify-between"><span class="text-slate-300">Juros do Empréstimo:</span><b class="text-amber-300">-R$ ${b.loanInterest}</b></div>
            <div class="flex justify-between pt-1.5 border-t border-slate-700/70 font-black"><span>Saldo por ciclo:</span><span class="${b.net >= 0 ? 'text-emerald-300' : 'text-rose-300'}">${b.net >= 0 ? '+' : ''}R$ ${b.net}</span></div>
          </div>
          <div class="flex flex-col gap-1.5">
            <div class="text-[10px] font-extrabold text-slate-300 uppercase tracking-wide">Alíquota de Impostos</div>
            <div class="grid grid-cols-3 gap-1.5">
              ${Config.TAX_RATES.map(t => `<button data-tax="${t.rate}" class="py-1.5 rounded-xl text-[10px] font-bold transition ${this.state.taxRate === t.rate ? 'bg-emerald-600 text-white' : 'bg-slate-800 hover:bg-slate-700 text-slate-200'}">${t.label}</button>`).join('')}
            </div>
          </div>
          <div class="rounded-2xl bg-slate-900/75 border border-slate-700/60 p-3 flex flex-col gap-2">
            <div class="flex justify-between text-[11px]"><span class="text-slate-300">Dívida Atual:</span><b class="text-amber-300">R$ ${this.state.loan.toLocaleString('pt-BR')}</b></div>
            <div class="flex gap-2">
              <button id="btnTakeLoan" class="flex-1 py-1.5 rounded-xl bg-sky-600 hover:bg-sky-500 text-white text-[10px] font-extrabold">Emprestar +R$ 25.000</button>
              <button id="btnPayLoan" class="flex-1 py-1.5 rounded-xl bg-emerald-700 hover:bg-emerald-600 text-white text-[10px] font-extrabold ${this.state.loan <= 0 ? 'opacity-40' : ''}">Quitar R$ 25.000</button>
            </div>
          </div>
        `;
        body.querySelectorAll('[data-tax]').forEach(btn => {
          btn.onclick = () => {
            this.state.taxRate = parseInt(btn.dataset.tax, 10);
            InfraSim.recompute();
            this.renderFinanceModal();
          };
        });
        body.querySelector('#btnTakeLoan').onclick = () => {
          if (this.state.loan >= 100000) { this.toast('Limite de crédito atingido (R$ 100.000).'); return; }
          this.state.loan += 25000;
          this.state.money += 25000;
          SoundFX.repair();
          InfraSim.recompute();
          this.renderFinanceModal();
          this.toast('💰 Empréstimo municipal liberado (+R$ 25.000)!');
        };
        body.querySelector('#btnPayLoan').onclick = () => {
          if (this.state.loan <= 0) return;
          const pay = Math.min(25000, this.state.loan);
          if (this.state.money < pay) { this.toast('Saldo insuficiente para quitar esta parcela.'); return; }
          this.state.loan -= pay;
          this.state.money -= pay;
          SoundFX.repair();
          InfraSim.recompute();
          this.renderFinanceModal();
          this.toast(`Parcela quitada (-R$ ${pay.toLocaleString('pt-BR')})!`);
        };
      },

      isDefaultWater(x, z) {
        return (z >= 16 && z < 20 && x < 20) || (x >= 13 && x <= 14) || (z >= 26 && z <= 27);
      },

      gridToWorld(gx, gz) {
        const half = 100;
        return { x: gx * Config.CELL - half + Config.CELL / 2, z: gz * Config.CELL - half + Config.CELL / 2 };
      },

      toast(msg) {
        const el = document.getElementById('toast');
        el.textContent = msg;
        el.classList.remove('hidden');
        clearTimeout(this._toastTimer);
        this._toastTimer = setTimeout(() => el.classList.add('hidden'), 2800);
      },

      initPostFX() {
        this.composer = null;
        this.bloomPass = null;
        // sem WebGL2 ou sem os addons, renderiza direto como antes
        if (!this.renderer.capabilities.isWebGL2 || !THREE.EffectComposer || !THREE.UnrealBloomPass) return;
        const target = new THREE.WebGLRenderTarget(1, 1, { type: THREE.HalfFloatType, samples: 4 });
        this.composer = new THREE.EffectComposer(this.renderer, target);
        this.bloomPass = new THREE.UnrealBloomPass(new THREE.Vector2(window.innerWidth, window.innerHeight), 0.3, 0.45, 0.85);
        Shaders.uLinear.value = 1;
      },

      initSSAO() {
        this.ssaoPass = null;
        if (!THREE.SSAOPass || !THREE.SimplexNoise) return;
        const ao = new THREE.SSAOPass(this.scene, this.camera, window.innerWidth, window.innerHeight);
        ao.beautyRenderTarget.texture.type = THREE.HalfFloatType;
        ao.beautyRenderTarget.samples = 4;
        ao.kernelRadius = 1.8;
        ao.minDistance = 0.00002;
        ao.maxDistance = 0.0025;
        // transparentes, linhas e partículas não geram sombra de contato
        let hidden = [];
        ao.overrideVisibility = () => {
          hidden = [];
          this.scene.traverse(o => {
            if (o.visible && (o.isPoints || o.isLine || (o.material && o.material.transparent))) { o.visible = false; hidden.push(o); }
          });
        };
        ao.restoreVisibility = () => hidden.forEach(o => { o.visible = true; });
        this.ssaoPass = ao;
        this.composer.addPass(ao);
        this.setAO(!matchMedia('(pointer: coarse)').matches);
      },

      // o SSAO já renderiza a cena, então substitui o RenderPass quando ligado
      setAO(on) {
        if (!this.ssaoPass) return;
        this.ssaoPass.enabled = on;
        this.renderPass.enabled = !on;
      },

      resizePostFX() {
        if (!this.composer) return;
        this.composer.setPixelRatio(this.renderer.getPixelRatio());
        this.composer.setSize(window.innerWidth, window.innerHeight);
      },

      init() {
        const canvas = document.getElementById('gameCanvas');
        this.scene = new THREE.Scene();
        this.camera = new THREE.PerspectiveCamera(44, window.innerWidth / window.innerHeight, 0.5, 1600);

        this.renderer = new THREE.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' });
        this.renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
        this.renderer.setSize(window.innerWidth, window.innerHeight);
        this.renderer.shadowMap.enabled = true;
        this.renderer.shadowMap.type = THREE.PCFSoftShadowMap;
        this.renderer.outputEncoding = THREE.sRGBEncoding;
        this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
        this.renderer.toneMappingExposure = 1.08;
        this.initPostFX();

        const sky = new THREE.Mesh(new THREE.SphereGeometry(900, 32, 16), Shaders.createSkyMat());
        this.scene.add(sky);
        Hdri.sky = sky;
        Hdri.fallback = sky.material;

        if (this.composer) {
          this.renderPass = new THREE.RenderPass(this.scene, this.camera);
          this.composer.addPass(this.renderPass);
          this.initSSAO();
          this.composer.addPass(this.bloomPass);
          this.composer.addPass(new THREE.ShaderPass(THREE.GammaCorrectionShader));
          this.resizePostFX();
        }

        this.ambLight = new THREE.AmbientLight(0xffe8cc, 0.38);
        this.scene.add(this.ambLight);

        this.hemiLight = new THREE.HemisphereLight(0xfed7aa, 0x54684a, 0.78);
        this.scene.add(this.hemiLight);

        this.sunLight = new THREE.DirectionalLight(0xffd194, 1.55);
        this.sunLight.castShadow = true;
        this.sunLight.shadow.mapSize.set(2048, 2048);
        this.sunLight.shadow.camera.near = 20;
        this.sunLight.shadow.camera.far = 480;
        const d = 135;
        this.sunLight.shadow.camera.left = -d;
        this.sunLight.shadow.camera.right = d;
        this.sunLight.shadow.camera.top = d;
        this.sunLight.shadow.camera.bottom = -d;
        this.sunLight.shadow.bias = -0.0005;
        this.scene.add(this.sunLight);

        this.fillLight = new THREE.DirectionalLight(0x93c5fd, 0.62);
        this.fillLight.position.set(-140, 95, -120);
        this.scene.add(this.fillLight);

        ['terrain', 'strata', 'roads', 'underground', 'buildings', 'vehicles', 'particles', 'rain', 'overlays', 'preview', 'points'].forEach(k => {
          this.groups[k] = new THREE.Group();
          this.scene.add(this.groups[k]);
        });

        Textures.init();
        WeatherAndSky.initRain();
        WeatherAndSky.apply('golden');
        MissionSystem.loadSavedFeedback();

        this.bindUI();
        this.bindControls(canvas);
        this.loadPreset('empty', { silent: true });
        this.updateCamera();

        if (ProjectIO.hasAutosave()) {
          document.getElementById('btnPlayContinue').classList.remove('hidden');
        }

        window.addEventListener('resize', () => {
          this.camera.aspect = window.innerWidth / window.innerHeight;
          this.camera.updateProjectionMatrix();
          this.renderer.setSize(window.innerWidth, window.innerHeight);
          this.resizePostFX();
        });

        this.lastFrameTime = performance.now();
        requestAnimationFrame(t => this.animate(t));
      },

      buildTerrainAndCutaway() {
        ['terrain', 'strata'].forEach(k => {
          while (this.groups[k].children.length) this.groups[k].remove(this.groups[k].children[0]);
        });
        this.grid = [];
        this.tileMeshes = [];
        this.surfaceMats = [];

        const grassMat = new THREE.MeshStandardMaterial({
          map: Textures.cache.grassAlbedo,
          bumpMap: Textures.cache.grassBump, bumpScale: 0.14,
          roughness: 0.90, transparent: true, opacity: 1
        });
        const bedMat = new THREE.MeshStandardMaterial({
          color: 0x3b6e82, roughness: 0.95, transparent: true, opacity: 1
        });
        this.surfaceMats.push(grassMat, bedMat);

        for (let x = 0; x < Config.GRID; x++) {
          this.grid[x] = [];
          this.tileMeshes[x] = [];
          for (let z = 0; z < Config.GRID; z++) {
            const isWater = this.isDefaultWater(x, z);
            const wp = this.gridToWorld(x, z);
            const geo = new THREE.BoxGeometry(Config.CELL, isWater ? 2.4 : 0.8, Config.CELL);
            const tile = new THREE.Mesh(geo, isWater ? bedMat : grassMat);
            tile.position.set(wp.x, isWater ? Config.WATER_Y - 1.55 : Config.LAND_Y - 0.4, wp.z);
            tile.receiveShadow = true;
            tile.userData = { gx: x, gz: z };
            this.groups.terrain.add(tile);
            this.tileMeshes[x][z] = tile;
            this.grid[x][z] = {
              x, z, water: isWater, road: null, building: null, buildingMesh: null,
              propMesh: null, hasTreeProp: false, powered: false, watered: false, fiber: false, leaking: false, roadAccess: false
            };
          }
        }

        this.pickTiles = this.groups.terrain.children.slice();

        this.sharedWaterMat = Shaders.createWaterMat();
        const size = Config.GRID * Config.CELL;
        const water = new THREE.Mesh(new THREE.PlaneGeometry(size, size, 48, 48), this.sharedWaterMat);
        water.rotation.x = -Math.PI / 2;
        water.position.set(size / 2 - 100, Config.WATER_Y, size / 2 - 100);
        this.groups.terrain.add(water);

        const strataLayers = [
          { y: -2.0, h: 3.2, col: 0x6d523c },
          { y: -5.2, h: 3.4, col: 0x4b5563 },
          { y: -8.9, h: 4.0, col: 0x1e293b }
        ];
        strataLayers.forEach(ly => {
          const mat = new THREE.MeshStandardMaterial({ color: ly.col, roughness: 0.95 });
          const n = new THREE.Mesh(new THREE.BoxGeometry(size, ly.h, 0.6), mat); n.position.set(size / 2 - 100, ly.y, -100);
          const s = n.clone(); s.position.z = size - 100;
          const e = new THREE.Mesh(new THREE.BoxGeometry(0.6, ly.h, size), mat); e.position.set(size - 100, ly.y, size / 2 - 100);
          const w = e.clone(); w.position.x = -100;
          this.groups.strata.add(n, s, e, w);
        });
        Land.addMountains();
      },

      setTileWater(gx, gz, makeWater) {
        const c = this.grid[gx][gz];
        c.water = makeWater;
        const mesh = this.tileMeshes[gx][gz];
        mesh.geometry.dispose();
        mesh.geometry = new THREE.BoxGeometry(Config.CELL, makeWater ? 2.4 : 0.8, Config.CELL);
        mesh.position.y = makeWater ? Config.WATER_Y - 1.55 : Config.LAND_Y - 0.4;
        mesh.material = makeWater ? this.surfaceMats[1] : this.surfaceMats[0];
      },

      syncSandboxBtn() {
        const b = document.getElementById('btnSandbox');
        if (b) b.classList.toggle('sandbox-active', this.state.sandbox);
        const sym = this.state.lang === 'en' ? '$' : 'R$ ';
        const moneyEl = document.getElementById('statMoney');
        if (moneyEl) {
          moneyEl.textContent = this.state.sandbox
            ? '💰 ∞'
            : `💰 ${sym}${Math.round(this.state.money).toLocaleString('pt-BR')}`;
        }
        const nf = document.getElementById('statNetFlow');
        if (nf) nf.classList.toggle('hidden', this.state.sandbox);
      },

      loadPreset(name, opts = {}) {
        Construction.clearAll();
        ['roads', 'underground', 'buildings', 'vehicles', 'particles', 'overlays', 'preview', 'points'].forEach(k => {
          while (this.groups[k].children.length) this.groups[k].remove(this.groups[k].children[0]);
        });
        Traffic.vehicles = []; Traffic.trams = []; Traffic.metroTrains = []; Traffic.boats = [];
        Buildings.spinners = []; Buildings.clarifiers = []; Buildings.steamPuffs = [];
        Buildings.ferris = null; Buildings.lighthouseBeam = null;
        UndergroundSystem.metroLines = [];

        this.buildTerrainAndCutaway();
        this.state.selected = null;
        this.state.loan = 0;
        this.state.taxRate = 9;
        this.state.hasLandmarks = (name === 'demo');
        document.getElementById('inspectorCard').classList.add('hidden');
        PointsSystem.clear();
        MissionSystem.missions = [];

        if (name === 'demo') {
          Materials.resetDemo();
          this.state.money = 280000;
          for (let x = 1; x <= 18; x++) this.grid[x][5].road = 'highway';
          for (let x = 2; x <= 17; x++) { this.grid[x][10].road = 'avenue'; this.grid[x][14].road = 'avenue'; }
          for (let z = 3; z <= 14; z++) { this.grid[4][z].road = 'local'; this.grid[8][z].road = 'local'; this.grid[16][z].road = 'local'; }
          for (let z = 3; z <= 14; z++) this.grid[12][z].road = 'vlt';
          this.grid[9][10].leaking = true;

          Buildings.place(6, 7, 'zone_c', 3); Buildings.place(7, 7, 'zone_c', 3);
          Buildings.place(9, 7, 'zone_c', 2); Buildings.place(10, 7, 'zone_c', 3);
          Buildings.place(9, 8, 'zone_c', 2); Buildings.place(11, 8, 'zone_c', 2);
          Buildings.place(6, 9, 'zone_c', 2); Buildings.place(7, 9, 'zone_c', 1);
          Buildings.place(10, 9, 'zone_c', 2);

          Buildings.place(5, 11, 'zone_r', 2); Buildings.place(6, 11, 'zone_r', 3);
          Buildings.place(7, 11, 'zone_r', 2); Buildings.place(9, 11, 'zone_r', 2);
          Buildings.place(10, 11, 'zone_r', 3); Buildings.place(11, 11, 'zone_r', 2);
          Buildings.place(5, 12, 'zone_r', 1); Buildings.place(6, 12, 'zone_r', 1);
          Buildings.place(7, 12, 'zone_r', 2); Buildings.place(9, 12, 'zone_r', 1);
          Buildings.place(10, 12, 'zone_r', 1); Buildings.place(11, 12, 'zone_r', 2);
          Buildings.place(5, 13, 'zone_r', 1); Buildings.place(6, 13, 'zone_r', 1);

          Buildings.place(17, 7, 'zone_i', 2); Buildings.place(18, 7, 'zone_i', 1);
          Buildings.place(17, 8, 'zone_i', 2); Buildings.place(18, 8, 'zone_i', 1);
          Buildings.place(2, 3, 'wind', 1); Buildings.place(4, 3, 'wind', 1);
          Buildings.place(6, 3, 'substation', 1);
          Buildings.place(17, 12, 'watertower', 1); Buildings.place(18, 12, 'treatment', 1);
          Buildings.place(10, 13, 'park', 1); Buildings.place(3, 12, 'park', 1);
          Buildings.place(10, 6, 'metrostation', 1);
          Buildings.place(7, 6, 'tower5g', 1);

          Buildings.addCoastalLandmarks();
          Buildings.populateWildTrees();

          PointsSystem.addPoint(8, 10, 'spawn', 'Início da Cidade', 'Câmera inicial de teste', 1.5, 'none');
          PointsSystem.addPoint(9, 10, 'alert', 'Vazamento!', 'Repare o cano no Inspetor', 1.2, 'repair');
          PointsSystem.addPoint(16, 12, 'zone', 'Expandir Leste', 'Construa um edifício aqui', 2.0, 'building');
          MissionSystem.seedDemo();

          Roads.rebuildAll();
          UndergroundSystem.buildMetroLine(10, 2, 18);
          Traffic.spawnInitial(26);
          Traffic.syncTrams();
          Traffic.spawnSailboats();
          this.flyTo(-4, 6, 0.72, 0.54, 168);
        } else if (name === 'village') {
          Materials.stock = { wood: 75, concrete: 90, steel: 45, glass: 30 };
          Materials.updateHUD();
          this.state.money = 120000;
          for (let x = 3; x <= 11; x++) this.grid[x][9].road = 'local';
          for (let z = 6; z <= 13; z++) this.grid[7][z].road = 'local';
          Buildings.place(5, 8, 'zone_r', 1); Buildings.place(6, 8, 'zone_r', 1);
          Buildings.place(8, 8, 'zone_c', 1); Buildings.place(5, 10, 'zone_r', 1);
          Buildings.place(3, 6, 'wind', 1); Buildings.place(9, 11, 'watertower', 1);
          Buildings.populateWildTrees();
          Roads.rebuildAll();
          UndergroundSystem.syncMetroFromStations();
          Traffic.syncRoadVehicles();
          Traffic.spawnSailboats();
          this.flyTo(-18, 0, 0.65, 0.58, 125);
        } else {
          Materials.stock = Object.assign({}, Config.CAREER_START_MATS);
          Materials.updateHUD();
          this.state.money = Config.CAREER_START_MONEY;
          Buildings.populateWildTrees();
          Roads.rebuildAll();
          UndergroundSystem.syncMetroFromStations();
          Traffic.syncRoadVehicles();
          Traffic.spawnSailboats();
          MissionSystem.seedStarterCampaign();
          this.flyTo(0, 0, 0.72, 0.54, 158);
        }

        this.syncSandboxBtn();
        InfraSim.recompute();
        if (!opts.silent) this.toast(name === 'empty' ? 'Terreno pronto para construir do zero!' : 'Mapa carregado!');
      },

      flyTo(tx, tz, yaw, pitch, dist) {
        this.camTarget.set(tx, 0, tz);
        this.camOrbit.yaw = yaw;
        this.camOrbit.pitch = pitch;
        this.camOrbit.dist = dist;
        this.updateCamera();
      },

      focusGrid(gx, gz) {
        const wp = this.gridToWorld(gx, gz);
        this.camTarget.set(wp.x, 0, wp.z);
        this.clampCameraTarget();
        this.updateCamera();
      },

      updateCamera() {
        const { yaw, pitch, dist } = this.camOrbit;
        const cp = Math.cos(pitch), sp = Math.sin(pitch);
        this.camera.position.set(
          this.camTarget.x + Math.sin(yaw) * cp * dist,
          this.camTarget.y + sp * dist,
          this.camTarget.z + Math.cos(yaw) * cp * dist
        );
        this.camera.lookAt(this.camTarget);
      },

      applyView(view) {
        this.state.view = view;
        if (view === 'xray') SoundFX.toggleXray();
        document.querySelectorAll('.view-btn').forEach(b => {
          b.classList.remove('active', 'xray-active');
          if (b.dataset.view === view) b.classList.add(view === 'xray' ? 'xray-active' : 'active');
        });
        document.getElementById('xrayControls').classList.toggle('hidden', view !== 'xray');
        this.updateXRayOpacity();
        this.rebuildOverlay();
      },

      updateXRayOpacity() {
        const isX = this.state.view === 'xray';
        const op = isX ? this.state.xrayOpacity : 1.0;
        this.surfaceMats.forEach(m => { m.opacity = op; m.depthWrite = !isX; });
        if (this.sharedWaterMat) this.sharedWaterMat.visible = !isX;
        this.groups.buildings.visible = !isX || op > 0.35;
        this.groups.roads.traverse(o => {
          if (o.isMesh && o.material && o.material.isMeshStandardMaterial) {
            o.material.transparent = isX;
            o.material.opacity = isX ? Math.max(0.22, op) : 1;
          }
        });
        document.getElementById('xrayPct').textContent = Math.round(this.state.xrayOpacity * 100) + '%';
      },

      rebuildOverlay() {
        const grp = this.groups.overlays;
        while (grp.children.length) grp.remove(grp.children[0]);
        const view = this.state.view;
        if (view === 'surface' || view === 'xray') return;

        for (let x = 0; x < Config.GRID; x++) for (let z = 0; z < Config.GRID; z++) {
          const c = this.grid[x][z];
          const wp = this.gridToWorld(x, z);
          if (view === 'power') {
            if (c.building && ['wind', 'substation'].includes(c.building.type)) {
              const r = c.building.type === 'wind' ? 90 : 60;
              const ring = new THREE.Mesh(new THREE.RingGeometry(r - 1.5, r, 36), new THREE.MeshBasicMaterial({ color: 0xfacc15, transparent: true, opacity: 0.55, side: THREE.DoubleSide }));
              ring.rotation.x = -Math.PI / 2; ring.position.set(wp.x, Config.LAND_Y + 0.45, wp.z); grp.add(ring);
            } else if (c.building && c.building.type.startsWith('zone_')) {
              const pad = new THREE.Mesh(new THREE.PlaneGeometry(9.2, 9.2), new THREE.MeshBasicMaterial({ color: c.powered ? 0xfacc15 : 0xef4444, transparent: true, opacity: 0.36, side: THREE.DoubleSide }));
              pad.rotation.x = -Math.PI / 2; pad.position.set(wp.x, Config.LAND_Y + 0.4, wp.z); grp.add(pad);
            }
          } else if (view === 'water') {
            if (c.leaking) {
              const ring = new THREE.Mesh(new THREE.RingGeometry(3, 6.5, 24), new THREE.MeshBasicMaterial({ color: 0xef4444, transparent: true, opacity: 0.85, side: THREE.DoubleSide }));
              ring.rotation.x = -Math.PI / 2; ring.position.set(wp.x, Config.LAND_Y + 0.55, wp.z); grp.add(ring);
            } else if (c.building && c.building.type.startsWith('zone_')) {
              const pad = new THREE.Mesh(new THREE.PlaneGeometry(9.2, 9.2), new THREE.MeshBasicMaterial({ color: c.watered ? 0x0ea5e9 : 0xef4444, transparent: true, opacity: 0.36, side: THREE.DoubleSide }));
              pad.rotation.x = -Math.PI / 2; pad.position.set(wp.x, Config.LAND_Y + 0.4, wp.z); grp.add(pad);
            }
          } else if (view === 'traffic' && c.road) {
            const col = c.road === 'highway' ? 0x22c55e : (c.road === 'avenue' ? 0xfacc15 : (c.road === 'vlt' ? 0x38bdf8 : 0xf97316));
            const pad = new THREE.Mesh(new THREE.PlaneGeometry(9.4, 9.4), new THREE.MeshBasicMaterial({ color: col, transparent: true, opacity: 0.42, side: THREE.DoubleSide }));
            pad.rotation.x = -Math.PI / 2; pad.position.set(wp.x, Config.LAND_Y + (c.water ? 1.1 : 0.35), wp.z); grp.add(pad);
          } else if (view === 'fiber') {
            if (c.building && c.building.type === 'tower5g') {
              const ring = new THREE.Mesh(new THREE.RingGeometry(88, 90, 36), new THREE.MeshBasicMaterial({ color: 0x22d3ee, transparent: true, opacity: 0.65, side: THREE.DoubleSide }));
              ring.rotation.x = -Math.PI / 2; ring.position.set(wp.x, Config.LAND_Y + 0.45, wp.z); grp.add(ring);
            } else if (c.road || c.fiber) {
              const pad = new THREE.Mesh(new THREE.PlaneGeometry(8.8, 8.8), new THREE.MeshBasicMaterial({ color: 0x06b6d4, transparent: true, opacity: c.fiber ? 0.25 : 0.42, side: THREE.DoubleSide }));
              pad.rotation.x = -Math.PI / 2; pad.position.set(wp.x, Config.LAND_Y + 0.35, wp.z); grp.add(pad);
            }
          }
        }
      },

      pickGrid(cx, cy) {
        if (!this.pickTiles || !this.pickTiles.length) return null;
        const rect = this.renderer.domElement.getBoundingClientRect();
        const ndc = new THREE.Vector2(((cx - rect.left) / rect.width) * 2 - 1, -((cy - rect.top) / rect.height) * 2 + 1);
        this.raycaster.setFromCamera(ndc, this.camera);
        const hits = this.raycaster.intersectObjects(this.pickTiles, false);
        for (let i = 0; i < hits.length; i++) {
          const ud = hits[i].object && hits[i].object.userData;
          if (ud && Number.isInteger(ud.gx) && Number.isInteger(ud.gz)) return { gx: ud.gx, gz: ud.gz };
        }
        return null;
      },

      updateHover(cx, cy) {
        const h = this.pickGrid(cx, cy);
        this.hoverCell = h;
        const tip = document.getElementById('cursorTip');
        const grp = this.groups.preview;
        while (grp.children.length) grp.remove(grp.children[0]);
        if (!h || !this.grid[h.gx] || !this.grid[h.gx][h.gz]) { tip.classList.add('hidden'); return; }

        const c = this.grid[h.gx][h.gz];
        const wp = this.gridToWorld(h.gx, h.gz);
        const t = Config.TOOLS[this.state.tool];
        tip.textContent = `${t ? t.icon + ' ' + I18N.toolName(this.state.tool) : 'Lote'} (${h.gx}, ${h.gz})${c.water ? ' · Água' : ''}`;
        tip.style.left = (cx + 14) + 'px';
        tip.style.top = (cy + 14) + 'px';
        tip.classList.remove('hidden');

        if (this.state.tool !== 'inspect') {
          const isBuild = this.state.tool.startsWith('zone_') || ['wind', 'substation', 'watertower', 'treatment', 'metrostation', 'tower5g', 'park'].includes(this.state.tool);
          const blocked = isBuild && (c.water || !!c.road);
          const color = blocked ? 0xef4444 : (this.state.tool === 'bulldoze' ? 0xf97316 : (this.state.tool === 'terr_water' ? 0x0ea5e9 : 0x22c55e));
          const pad = new THREE.Mesh(
            new THREE.BoxGeometry(Config.CELL * 0.96, 0.35, Config.CELL * 0.96),
            new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.42 })
          );
          pad.position.set(wp.x, Config.LAND_Y + (c.water ? 0.6 : 0.25), wp.z);
          grp.add(pad);
        }
      },

      handlePointerClick(cx, cy, fromBrush = false) {
        const h = this.pickGrid(cx, cy);
        if (!h || !this.grid[h.gx] || !this.grid[h.gx][h.gz]) return;
        const c = this.grid[h.gx][h.gz];
        const tool = this.state.tool;
        const t = Config.TOOLS[tool];

        if (fromBrush) {
          const key = `${h.gx}_${h.gz}_${tool}`;
          if (this.lastBrushKey === key) return;
          this.lastBrushKey = key;
        }

        if (tool === 'inspect') {
          this.openInspector(h.gx, h.gz);
          return;
        }

        if (tool === 'bulldoze') {
          const wasMetro = c.building && c.building.type === 'metrostation';
          const wasVlt = c.road === 'vlt';
          Construction.clearAt(h.gx, h.gz);
          if (c.building) Materials.recycleFrom(c.building);
          if (c.buildingMesh) { this.groups.buildings.remove(c.buildingMesh); c.buildingMesh = null; c.building = null; }
          if (c.propMesh) { this.groups.buildings.remove(c.propMesh); c.propMesh = null; c.hasTreeProp = false; }
          if (c.road) {
            c.road = null; c.leaking = false;
            Roads.rebuildAll(); UndergroundSystem.buildAll();
            Traffic.syncRoadVehicles();
            if (wasVlt) Traffic.syncTrams();
          }
          if (wasMetro) UndergroundSystem.syncMetroFromStations();
          if (!this.state.sandbox) this.state.money = Math.max(0, this.state.money - 20);
          SoundFX.bulldoze();
          InfraSim.recompute();
          this.scheduleAutosave();
          if (!fromBrush) this.toast(`Lote (${h.gx}, ${h.gz}) demolido (materiais reciclados!).`);
          return;
        }

        if (tool.startsWith('pt_')) {
          const ptType = tool.replace('pt_', '');
          const cfg = Config.POINT_TYPES[ptType] || Config.POINT_TYPES.poi;
          PointsSystem.addPoint(h.gx, h.gz, ptType, `${cfg.label} (${h.gx},${h.gz})`, 'Ponto criado no mapa', 2, ptType === 'alert' ? 'repair' : (ptType === 'zone' ? 'building' : 'none'));
          this.openInspector(h.gx, h.gz);
          this.toast(`📍 Ponto "${cfg.label}" criado!`);
          return;
        }

        if (tool === 'terr_land') {
          if (c.water) {
            if (!this.state.sandbox && this.state.money < t.cost) { SoundFX.error(); if (!fromBrush) this.toast(`Saldo insuficiente! Precisa de R$ ${t.cost}.`); return; }
            this.setTileWater(h.gx, h.gz, false);
            if (!this.state.sandbox) this.state.money -= t.cost;
            if (c.road) Roads.rebuildAll();
            SoundFX.build();
            InfraSim.recompute();
            this.scheduleAutosave();
          }
          return;
        }

        if (tool === 'terr_water') {
          if (!c.water && !c.road && !c.building) {
            if (!this.state.sandbox && this.state.money < t.cost) { SoundFX.error(); if (!fromBrush) this.toast(`Saldo insuficiente! Precisa de R$ ${t.cost}.`); return; }
            if (c.propMesh) { this.groups.buildings.remove(c.propMesh); c.propMesh = null; c.hasTreeProp = false; }
            this.setTileWater(h.gx, h.gz, true);
            if (!this.state.sandbox) this.state.money -= t.cost;
            SoundFX.build();
            InfraSim.recompute();
            this.scheduleAutosave();
          }
          return;
        }

        if (tool === 'terr_tree') {
          if (!c.water && !c.road && !c.building && !c.hasTreeProp) {
            if (!this.state.sandbox && this.state.money < t.cost) { SoundFX.error(); if (!fromBrush) this.toast(`Saldo insuficiente! Precisa de R$ ${t.cost}.`); return; }
            const tr = Buildings.createTreeMesh(0.85 + Math.random() * 0.35);
            const wp = this.gridToWorld(h.gx, h.gz);
            tr.position.set(wp.x, Config.LAND_Y, wp.z);
            this.groups.buildings.add(tr);
            c.propMesh = tr;
            c.hasTreeProp = true;
            if (!this.state.sandbox) this.state.money -= t.cost;
            SoundFX.build();
            InfraSim.recompute();
            this.scheduleAutosave();
          }
          return;
        }

        const effCost = (Config.ROAD_ORDER.includes(tool) && c.water) ? Math.round(t.cost * 1.6) : t.cost;
        if (!this.state.sandbox && this.state.money < effCost) {
          SoundFX.error();
          if (!fromBrush) this.toast(`Saldo insuficiente! Precisa de R$ ${effCost}.`);
          return;
        }

        if (Config.ROAD_ORDER.includes(tool)) {
          if (c.building) { SoundFX.error(); if (!fromBrush) this.toast('Demola o edifício antes de passar uma via.'); return; }
          c.road = tool;
          if (c.propMesh) { this.groups.buildings.remove(c.propMesh); c.propMesh = null; c.hasTreeProp = false; }
          Roads.rebuildAll();
          UndergroundSystem.buildAll();
          Traffic.syncRoadVehicles();
          if (tool === 'vlt') Traffic.syncTrams();
          if (!this.state.sandbox) this.state.money -= effCost;
          SoundFX.build();
          PointsSystem.checkActionsAround(h.gx, h.gz, 'road');
          InfraSim.recompute();
          this.scheduleAutosave();
          if (!fromBrush) this.toast(`${I18N.toolName(tool)}${c.water ? ' (Ponte)' : ''} construída!`);
        } else {
          if (c.water) { SoundFX.error(); if (!fromBrush) this.toast('Não é possível construir sobre a água.'); return; }
          if (c.road) { SoundFX.error(); if (!fromBrush) this.toast('Remova a via antes de construir aqui.'); return; }
          const lvl = tool.startsWith('zone_') ? this.state.buildLevel : 1;
          const matCost = Services.cost(tool, lvl);
          if (matCost && !this.state.sandbox && !Materials.canAfford(matCost)) {
            SoundFX.error();
            if (!fromBrush) {
              const names = { wood: '🪵 madeira', concrete: '🧱 concreto', steel: '🔩 aço', glass: '🪟 vidro' };
              this.toast('Falta: ' + Object.keys(matCost).filter(k => (Materials.stock[k] || 0) < matCost[k]).map(k => `${names[k]} ${Math.ceil(matCost[k] - (Materials.stock[k] || 0))}`).join(', '));
            }
            return;
          }
          if (matCost) Materials.spend(matCost);
          Buildings.place(h.gx, h.gz, tool, lvl, { animate: true, isUpgrade: false });
          if (tool === 'metrostation') UndergroundSystem.syncMetroFromStations();
          if (!this.state.sandbox) this.state.money -= effCost;
          SoundFX.build();
          PointsSystem.checkActionsAround(h.gx, h.gz, 'building');
          InfraSim.recompute();
          this.scheduleAutosave();
          if (tool.startsWith('zone_') && !this.grid[h.gx][h.gz].roadAccess && !this._warnedNoRoad) {
            this._warnedNoRoad = true;
            this.toast('💡 Conecte uma rua ao lado da zona para liberar 100% da população!');
          } else if (!fromBrush) {
            this.toast(`🏗️ ${I18N.toolName(tool)}${tool.startsWith('zone_') ? ' (Nv.' + lvl + ')' : ''} em construção!`);
          }
        }
      },

      openInspector(gx, gz) {
        const c = this.grid[gx][gz];
        if (!c) return;
        this.state.selected = { gx, gz };
        const card = document.getElementById('inspectorCard');
        card.classList.remove('hidden');

        const title = c.road ? Config.TOOLS[c.road].name
          : (c.building ? `${Config.TOOLS[c.building.type].name} (Nv.${c.building.level})`
          : (c.water ? 'Água / Rio / Baía' : 'Terreno Natural'));
        document.getElementById('inspTitle').textContent = title;
        document.getElementById('inspSub').textContent = `Coordenada (${gx}, ${gz})${c.water ? ' · Leito Aquático' : ''}`;

        const badges = [];
        badges.push(`<span class="px-1.5 py-0.5 rounded ${c.powered ? 'bg-amber-500/20 text-amber-300' : 'bg-rose-500/20 text-rose-300'}">${c.powered ? '⚡ Energia OK' : '⚡ Sem Energia'}</span>`);
        badges.push(`<span class="px-1.5 py-0.5 rounded ${c.watered ? 'bg-sky-500/20 text-sky-300' : 'bg-rose-500/20 text-rose-300'}">${c.watered ? '💧 Água OK' : '💧 Sem Água'}</span>`);
        if (c.building && c.building.type.startsWith('zone_')) {
          badges.push(`<span class="px-1.5 py-0.5 rounded ${c.roadAccess ? 'bg-emerald-500/20 text-emerald-300' : 'bg-rose-500/25 text-rose-300'}">${c.roadAccess ? '🚗 Via OK' : '🚗 Sem Via!'}</span>`);
        }
        if (c.fiber) badges.push(`<span class="px-1.5 py-0.5 rounded bg-cyan-500/20 text-cyan-300">📡 5G</span>`);
        if (c.leaking) badges.push(`<span class="px-1.5 py-0.5 rounded bg-rose-600/40 text-rose-200 animate-pulse">🚨 Vazamento!</span>`);
        document.getElementById('inspBadges').innerHTML = badges.join('');

        document.getElementById('inspCrossSection').innerHTML = `
          <div class="text-[8.5px] font-extrabold text-slate-400 mb-1">CORTE GEOLÓGICO SUBTERRÂNEO</div>
          <svg viewBox="0 0 220 96" class="w-full h-auto rounded-lg">
            <rect x="0" y="0" width="220" height="16" fill="#475569"/>
            <rect x="0" y="16" width="220" height="26" fill="#6d523c"/>
            <rect x="0" y="42" width="220" height="28" fill="#4b5563"/>
            <rect x="0" y="70" width="220" height="26" fill="#1e293b"/>
            <text x="6" y="11" fill="#e2e8f0" font-size="7" font-weight="bold">${c.road ? 'Via: ' + Config.TOOLS[c.road].name : 'Superfície'}</text>
            ${c.road ? `
              <circle cx="38" cy="24" r="3" fill="#22d3ee"/><text x="45" y="26" fill="#67e8f9" font-size="6.5">-0.9m Fibra</text>
              <circle cx="122" cy="24" r="3.5" fill="#f59e0b"/><text x="129" y="26" fill="#fcd34d" font-size="6.5">-1.4m Energia</text>
              <circle cx="38" cy="36" r="4.2" fill="${c.leaking ? '#ef4444' : '#0ea5e9'}"/><text x="45" y="38" fill="${c.leaking ? '#fca5a5' : '#7dd3fc'}" font-size="6.5">-2.1m Água ${c.leaking ? '(VAZANDO)' : ''}</text>
              <circle cx="122" cy="36" r="3.6" fill="#fde047"/><text x="129" y="38" fill="#fef08a" font-size="6.5">-2.9m Gás</text>
              <circle cx="70" cy="54" r="5.5" fill="#a8a29e"/><text x="80" y="56" fill="#e7e5e4" font-size="6.5">-3.8m Esgoto / Pluvial</text>
            ` : `<text x="58" y="44" fill="#cbd5e1" font-size="7">Sem dutos viários neste lote</text>`}
            <circle cx="110" cy="82" r="8" fill="#6d28d9" opacity="0.65"/>
            <text x="122" y="85" fill="#c4b5fd" font-size="6.5">-6.2m Túnel Metrô</text>
          </svg>
        `;

        const acts = document.getElementById('inspActions');
        acts.innerHTML = '';

        const activeSite = Construction.getAt(gx, gz);
        if (activeSite) {
          const pct = Math.round(activeSite.progress * 100);
          const prog = document.createElement('div');
          prog.className = 'rounded-xl bg-amber-500/15 border border-amber-400/45 p-2 flex items-center justify-between gap-2 text-[10px] font-bold text-amber-200';
          prog.innerHTML = `<span>🏗️ Em obras (${pct}%)</span><button id="btnFinishSite" class="px-2 py-0.5 rounded-lg bg-amber-500 hover:bg-amber-400 text-slate-950 font-extrabold">⏩ Concluir</button>`;
          acts.appendChild(prog);
          prog.querySelector('#btnFinishSite').onclick = () => {
            Construction.finishNow(gx, gz);
            this.openInspector(gx, gz);
            this.toast('Obra concluída!');
          };
        }

        if (c.building && c.building.type.startsWith('zone_')) {
          const curLvl = c.building.level;
          const rowLvl = document.createElement('div');
          rowLvl.className = 'flex items-center gap-1';
          [1, 2, 3, 4, 5].forEach(lv => {
            const bl = document.createElement('button');
            const needMat = lv > curLvl ? Materials.getUpgradeCost(c.building.type, lv) : null;
            const ok = !needMat || Materials.canAfford(needMat);
            bl.className = `flex-1 py-1 rounded-lg text-[10px] font-bold transition ${lv === curLvl ? 'bg-sky-500 text-white' : (ok ? 'bg-slate-800 hover:bg-slate-700 text-slate-200' : 'bg-slate-900 text-slate-500 border border-rose-500/30')}`;
            bl.textContent = `Nv.${lv}`;
            bl.title = needMat ? `Custo: ${Materials.formatCost(needMat)}` : '';
            bl.onclick = () => {
              if (lv === curLvl) return;
              if (needMat && !Materials.canAfford(needMat)) {
                this.toast(`Faltam materiais (${Materials.formatCost(needMat)}). Abra 📦 Suprimentos (K)!`);
                Materials.openModal();
                return;
              }
              const item = lv > curLvl && !App.state.sandbox && Gov.need[lv];
              if (item && !Gov.data[item]) return this.toast(`Falta o item ${Gov.items[item]}. Fique de olho nos balões e cidadãos!`);
              if (item) { Gov.data[item]--; Gov.save(); }
              if (needMat) Materials.spend(needMat);
              Buildings.place(gx, gz, c.building.type, lv, { animate: true, isUpgrade: lv > curLvl });
              InfraSim.recompute();
              this.openInspector(gx, gz);
              this.toast(`🏗️ Obra iniciada para Nível ${lv}!`);
            };
            rowLvl.appendChild(bl);
          });
          acts.appendChild(rowLvl);
          if (curLvl < 5) {
            const nextCost = Materials.getUpgradeCost(c.building.type, curLvl + 1);
            const info = document.createElement('div');
            info.className = 'text-[9px] text-slate-300 text-center';
            info.innerHTML = `Evolução Nv.${curLvl + 1}: <b class="text-sky-300">${Materials.formatCost(nextCost)}</b>${Gov.need[curLvl + 1] ? ' + ' + Gov.items[Gov.need[curLvl + 1]] : ''}`;
            acts.appendChild(info);
          }
        }

        if (c.road) {
          const nextIdx = Config.ROAD_ORDER.indexOf(c.road) + 1;
          if (nextIdx < Config.ROAD_ORDER.length) {
            const nextType = Config.ROAD_ORDER[nextIdx];
            const btnUp = document.createElement('button');
            btnUp.className = 'w-full py-1.5 rounded-xl bg-sky-600/85 hover:bg-sky-500 text-white text-[10.5px] font-bold transition';
            btnUp.textContent = `⬆️ Evoluir para ${Config.TOOLS[nextType].name}`;
            btnUp.onclick = () => {
              c.road = nextType;
              Roads.rebuildAll();
              UndergroundSystem.buildAll();
              if (nextType === 'vlt') Traffic.syncTrams();
              InfraSim.recompute();
              this.openInspector(gx, gz);
            };
            acts.appendChild(btnUp);
          }
          const btnLeak = document.createElement('button');
          btnLeak.className = `w-full py-1.5 rounded-xl text-white text-[10.5px] font-bold transition ${c.leaking ? 'bg-emerald-600 hover:bg-emerald-500' : 'bg-amber-600/80 hover:bg-amber-500'}`;
          btnLeak.textContent = c.leaking ? '🔧 Reparar Vazamento' : '⚠️ Simular Vazamento';
          btnLeak.onclick = () => {
            c.leaking = !c.leaking;
            if (!c.leaking) { PointsSystem.checkActionsAround(gx, gz, 'repair'); SoundFX.repair(); }
            UndergroundSystem.buildAll();
            InfraSim.recompute();
            this.openInspector(gx, gz);
            this.scheduleAutosave();
            this.toast(c.leaking ? 'Vazamento simulado no duto de água!' : 'Vazamento reparado!');
          };
          acts.appendChild(btnLeak);
        }

        const pt = PointsSystem.getAt(gx, gz);
        if (pt) {
          const box = document.createElement('div');
          box.className = 'rounded-xl bg-indigo-950/60 border border-indigo-400/45 p-2 flex flex-col gap-1.5 text-[10px]';
          box.innerHTML = `
            <div class="font-extrabold text-indigo-200">📍 Ponto 3D</div>
            <input id="editPtTitle" value="${escapeHtml(pt.title)}" class="rounded-lg bg-slate-950 border border-slate-700 px-2 py-1 text-[10px] text-white outline-none" />
            <div class="flex gap-1">
              <button id="btnSavePt" class="flex-1 py-1 rounded-lg bg-indigo-600 text-white font-bold">Salvar</button>
              <button id="btnDelPt" class="px-2 py-1 rounded-lg bg-rose-600 text-white font-bold">Excluir</button>
            </div>
          `;
          acts.appendChild(box);
          box.querySelector('#btnSavePt').onclick = () => {
            pt.title = box.querySelector('#editPtTitle').value.trim() || pt.title;
            PointsSystem.rebuildAll();
            this.toast('Ponto atualizado!');
          };
          box.querySelector('#btnDelPt').onclick = () => {
            PointsSystem.removePoint(pt.id);
            this.openInspector(gx, gz);
          };
        }
      },

      renderSubBar(cat) {
        const sub = document.getElementById('subBar');
        const list = Config.CATS[cat] || [];
        if (!list.length) { sub.classList.add('hidden'); return; }
        sub.classList.remove('hidden');
        sub.innerHTML = list.map(tk => {
          const t = Config.TOOLS[tk];
          return `<button data-tool="${tk}" class="tool-btn ${this.state.tool === tk ? 'active' : ''} px-2.5 py-1 rounded-xl border border-slate-600/50 bg-slate-800/70 text-[10px] font-bold text-slate-100 whitespace-nowrap transition">${t.icon} ${I18N.toolName(tk)}${t.cost ? ` <span class="text-emerald-300 text-[9px]">${this.state.lang === 'en' ? '$' : 'R$'}${t.cost}</span>` : ''}</button>`;
        }).join('') + `
          <button id="btnBrush" class="px-2 py-1 rounded-xl border border-slate-600/50 ${this.state.brushMode ? 'bg-amber-500 text-slate-950' : 'bg-slate-800/70 text-slate-200'} text-[10px] font-extrabold whitespace-nowrap">${I18N[this.state.lang].brush}</button>
        ` + (cat === 'zones' ? `
          <div class="flex items-center gap-0.5 pl-1 border-l border-slate-700/70">
            ${[1, 2, 3].map(lv => `<button data-blvl="${lv}" class="px-1.5 py-1 rounded-lg text-[10px] font-extrabold ${this.state.buildLevel === lv ? 'bg-sky-500 text-white' : 'bg-slate-800 text-slate-300'}">N${lv}</button>`).join('')}
          </div>
        ` : '');

        sub.querySelectorAll('[data-tool]').forEach(btn => {
          btn.onclick = () => {
            this.state.tool = btn.dataset.tool;
            this.renderSubBar(cat);
          };
        });
        const bb = document.getElementById('btnBrush');
        if (bb) bb.onclick = () => { this.state.brushMode = !this.state.brushMode; this.renderSubBar(cat); };
        sub.querySelectorAll('[data-blvl]').forEach(btn => {
          btn.onclick = () => { this.state.buildLevel = parseInt(btn.dataset.blvl, 10); this.renderSubBar(cat); };
        });
      },

      bindUI() {
        document.querySelectorAll('.view-btn').forEach(b => {
          b.addEventListener('click', () => this.applyView(b.dataset.view));
        });
        document.getElementById('xraySlider').addEventListener('input', e => {
          this.state.xrayOpacity = parseFloat(e.target.value);
          this.updateXRayOpacity();
        });
        document.querySelectorAll('.weather-btn').forEach(b => {
          b.addEventListener('click', () => WeatherAndSky.apply(b.dataset.weather));
        });
        document.querySelectorAll('.speed-btn').forEach(b => {
          b.addEventListener('click', () => {
            this.state.speed = parseInt(b.dataset.speed, 10);
            document.querySelectorAll('.speed-btn').forEach(x => x.classList.toggle('active', x === b));
          });
        });
        document.getElementById('presetSelect').addEventListener('change', e => this.loadPreset(e.target.value));
        document.getElementById('btnSandbox').addEventListener('click', () => {
          this.state.sandbox = !this.state.sandbox;
          this.syncSandboxBtn();
          this.toast(this.state.sandbox ? '∞ Modo Livre ativado!' : 'Modo Economia ativado.');
        });

        document.querySelectorAll('.cat-btn').forEach(b => {
          b.addEventListener('click', () => {
            const cat = b.dataset.cat;
            this.state.cat = cat;
            document.querySelectorAll('.cat-btn').forEach(x => x.classList.toggle('active', x === b));
            if (cat === 'inspect') { this.state.tool = 'inspect'; this.renderSubBar(cat); }
            else if (cat === 'bulldoze') { this.state.tool = 'bulldoze'; this.renderSubBar(cat); }
            else {
              const list = Config.CATS[cat];
              if (list && list.length) this.state.tool = list[0];
              this.renderSubBar(cat);
            }
          });
        });

        document.getElementById('btnCloseInsp').addEventListener('click', () => document.getElementById('inspectorCard').classList.add('hidden'));
        document.getElementById('btnToggleTracker').addEventListener('click', e => {
          MissionSystem.trackerCollapsed = !MissionSystem.trackerCollapsed;
          e.target.textContent = MissionSystem.trackerCollapsed ? '+' : '−';
          MissionSystem.renderTracker();
        });

        const togglePhoto = () => {
          this.photoMode = !this.photoMode;
          document.querySelectorAll('.ui-layer').forEach(el => el.classList.toggle('photo-hidden', this.photoMode));
          document.getElementById('btnExitPhoto').classList.toggle('hidden', !this.photoMode);
        };
        document.getElementById('btnPhoto').addEventListener('click', togglePhoto);
        document.getElementById('btnExitPhoto').addEventListener('click', togglePhoto);

        document.getElementById('btnMissionsModal').addEventListener('click', () => MissionSystem.openModal('missions'));
        document.getElementById('btnProjectModal').addEventListener('click', () => document.getElementById('projectModal').classList.remove('hidden'));
        document.getElementById('btnStartPlaytest').addEventListener('click', () => MissionSystem.startPlaytest());
        document.getElementById('btnStopPlaytest').addEventListener('click', () => MissionSystem.stopPlaytest());
        document.getElementById('btnOpenFeedback').addEventListener('click', () => MissionSystem.openFeedbackModal(false));
        document.getElementById('btnFbSubmit').addEventListener('click', () => MissionSystem.submitFeedback());
        document.getElementById('btnMaterialsModal').addEventListener('click', () => Materials.openModal());
        document.getElementById('btnFinanceModal').addEventListener('click', () => this.openFinanceModal());

        document.getElementById('btnPlayCareer').addEventListener('click', () => this.startFromMenu('career'));
        document.getElementById('btnPlaySandbox').addEventListener('click', () => this.startFromMenu('sandbox'));
        document.getElementById('btnPlayContinue').addEventListener('click', () => this.startFromMenu('continue'));
        document.getElementById('btnPlayVillage').addEventListener('click', () => this.startFromMenu('village'));
        document.getElementById('btnPlayDemo').addEventListener('click', () => this.startFromMenu('demo'));
        document.getElementById('btnHome').addEventListener('click', () => {
          document.getElementById('btnPlayContinue').classList.toggle('hidden', !ProjectIO.hasAutosave());
          document.getElementById('startOverlay').classList.remove('hidden');
        });
        document.getElementById('btnSound').addEventListener('click', e => {
          SoundFX.muted = !SoundFX.muted;
          e.target.textContent = SoundFX.muted ? '🔇' : '🔊';
        });
        const swapLang = () => I18N.apply(this.state.lang === 'pt' ? 'en' : 'pt');
        document.getElementById('btnLang').addEventListener('click', swapLang);
        document.getElementById('btnStartLang').addEventListener('click', swapLang);
        document.querySelectorAll('.qual-btn').forEach(b => b.addEventListener('click', () => this.setQuality(b.dataset.quality)));

        let resetArm = false, resetTimer = null;
        document.getElementById('btnResetCity').addEventListener('click', e => {
          if (!resetArm) {
            resetArm = true;
            e.target.textContent = '⚠️ Clique p/ Confirmar';
            resetTimer = setTimeout(() => { resetArm = false; e.target.textContent = '🔄 Recomeçar do Zero'; }, 3500);
            return;
          }
          clearTimeout(resetTimer); resetArm = false;
          e.target.textContent = '🔄 Recomeçar do Zero';
          document.getElementById('projectModal').classList.add('hidden');
          this.loadPreset('empty');
          document.getElementById('presetSelect').value = 'empty';
          this.scheduleAutosave();
        });

        document.querySelectorAll('.mtab-btn').forEach(b => b.addEventListener('click', () => MissionSystem.openModal(b.dataset.mtab)));
        document.querySelectorAll('[data-close-modal]').forEach(b => b.addEventListener('click', () => {
          document.getElementById(b.dataset.closeModal).classList.add('hidden');
        }));

        document.getElementById('btnSaveLocal').addEventListener('click', () => ProjectIO.saveLocal());
        document.getElementById('btnLoadLocal').addEventListener('click', () => ProjectIO.loadLocal());
        document.getElementById('btnDownloadJson').addEventListener('click', () => ProjectIO.downloadJson());
        document.getElementById('btnCopyJson').addEventListener('click', () => ProjectIO.copyJson());
        document.getElementById('btnImportTextJson').addEventListener('click', () => {
          try {
            ProjectIO.applySerialized(JSON.parse(document.getElementById('textareaImportJson').value));
            document.getElementById('projectModal').classList.add('hidden');
            this.toast('📥 Projeto importado com sucesso!');
          } catch (err) { this.toast('JSON inválido!'); }
        });
        document.getElementById('inputJsonFile').addEventListener('change', e => {
          const file = e.target.files[0];
          if (!file) return;
          const reader = new FileReader();
          reader.onload = () => {
            try {
              ProjectIO.applySerialized(JSON.parse(reader.result));
              document.getElementById('projectModal').classList.add('hidden');
              this.toast('📥 Arquivo importado com sucesso!');
            } catch (err) { this.toast('Erro ao ler arquivo JSON.'); }
          };
          reader.readAsText(file);
        });

        window.addEventListener('keydown', e => {
          if (!document.getElementById('startOverlay').classList.contains('hidden')) return;
          if (e.target && ['INPUT', 'TEXTAREA', 'SELECT'].includes(e.target.tagName)) return;
          if (e.key === 'u' || e.key === 'U') this.applyView(this.state.view === 'xray' ? 'surface' : 'xray');
          if (e.key === 'p' || e.key === 'P') togglePhoto();
          if (e.key === 'k' || e.key === 'K') Materials.openModal();
          if ((e.key === 'm' || e.key === 'M') && !MissionSystem.playtest.active) MissionSystem.openModal('missions');
          if (e.key === 't' || e.key === 'T') MissionSystem.startPlaytest();
          if (e.key === 'Escape') {
            ['missionsModal', 'projectModal', 'testFeedbackModal', 'materialsModal', 'financeModal'].forEach(id => document.getElementById(id).classList.add('hidden'));
            document.querySelector('[data-cat="inspect"]').click();
            document.getElementById('inspectorCard').classList.add('hidden');
          }
        });
      },

      bindControls(canvas) {
        let dragging = false, button = -1, lastX = 0, lastY = 0, moved = 0;

        canvas.addEventListener('contextmenu', e => e.preventDefault());
        canvas.addEventListener('mousedown', e => {
          dragging = true; button = e.button;
          lastX = e.clientX; lastY = e.clientY; moved = 0;
          this.lastBrushKey = null;
        });

        window.addEventListener('mousemove', e => {
          this.updateHover(e.clientX, e.clientY);
          if (!dragging) return;
          const dx = e.clientX - lastX, dy = e.clientY - lastY;
          moved += Math.hypot(dx, dy);
          lastX = e.clientX; lastY = e.clientY;

          if (button === 0 && (this.state.brushMode || e.shiftKey) && this.state.tool !== 'inspect') {
            this.handlePointerClick(e.clientX, e.clientY, true);
            return;
          }
          if (button === 2 || button === 1) {
            this.camOrbit.yaw -= dx * 0.0065;
            this.camOrbit.pitch = Math.max(0.18, Math.min(1.42, this.camOrbit.pitch + dy * 0.0055));
            this.updateCamera();
          } else if (button === 0 && moved > 6) {
            const panScale = this.camOrbit.dist * 0.0014;
            const cy = Math.cos(this.camOrbit.yaw), sy = Math.sin(this.camOrbit.yaw);
            this.camTarget.x -= (dx * cy + dy * sy) * panScale;
            this.camTarget.z -= (-dx * sy + dy * cy) * panScale;
            this.clampCameraTarget();
            this.updateCamera();
          }
        });

        window.addEventListener('mouseup', e => {
          if (dragging && button === 0 && moved <= 6) {
            this.handlePointerClick(e.clientX, e.clientY, false);
          }
          dragging = false; button = -1; this.lastBrushKey = null;
        });

        canvas.addEventListener('wheel', e => {
          e.preventDefault();
          this.camOrbit.dist = Math.max(38, Math.min(560, this.camOrbit.dist + e.deltaY * 0.14));
          this.updateCamera();
        }, { passive: false });

        let lastAngle = 0, lastMidY = 0, lastPinchDist = 0, touchStartX = 0, touchStartY = 0, touchMoved = 0;
        canvas.addEventListener('touchstart', e => {
          if (e.touches.length === 1) {
            touchStartX = lastX = e.touches[0].clientX;
            touchStartY = lastY = e.touches[0].clientY;
            touchMoved = 0;
          } else if (e.touches.length === 2) {
            const [a, b] = e.touches;
            lastPinchDist = Math.hypot(a.clientX - b.clientX, a.clientY - b.clientY);
            lastAngle = Math.atan2(b.clientY - a.clientY, b.clientX - a.clientX);
            lastMidY = (a.clientY + b.clientY) / 2;
            touchMoved = 999;
          }
        }, { passive: true });

        canvas.addEventListener('touchmove', e => {
          if (e.touches.length === 1) {
            const tx = e.touches[0].clientX, ty = e.touches[0].clientY;
            const dx = tx - lastX, dy = ty - lastY;
            touchMoved += Math.hypot(dx, dy);
            lastX = tx; lastY = ty;
            if (this.state.brushMode && this.state.tool !== 'inspect') {
              this.handlePointerClick(tx, ty, true);
            } else {
              const panScale = this.camOrbit.dist * 0.0018;
              const cy = Math.cos(this.camOrbit.yaw), sy = Math.sin(this.camOrbit.yaw);
              this.camTarget.x -= (dx * cy + dy * sy) * panScale;
              this.camTarget.z -= (-dx * sy + dy * cy) * panScale;
              this.clampCameraTarget();
              this.updateCamera();
            }
          } else if (e.touches.length === 2) {
            const d = Math.hypot(e.touches[0].clientX - e.touches[1].clientX, e.touches[0].clientY - e.touches[1].clientY);
            if (lastPinchDist > 0) {
              this.camOrbit.dist = Math.max(38, Math.min(560, this.camOrbit.dist - (d - lastPinchDist) * 0.45));
            }
            const [a, b] = e.touches;
            const angle = Math.atan2(b.clientY - a.clientY, b.clientX - a.clientX);
            const midY = (a.clientY + b.clientY) / 2;
            const turn = Math.atan2(Math.sin(angle - lastAngle), Math.cos(angle - lastAngle));
            this.camOrbit.yaw += turn;
            this.camOrbit.pitch = Math.max(0.18, Math.min(1.42, this.camOrbit.pitch + (midY - lastMidY) * 0.006));
            this.updateCamera();
            lastAngle = angle; lastMidY = midY;
            lastPinchDist = d;
          }
        }, { passive: true });

        canvas.addEventListener('touchend', e => {
          if (e.changedTouches.length === 1 && touchMoved < 10) {
            this.handlePointerClick(touchStartX, touchStartY, false);
          }
          // ao soltar um dos dois dedos, evita salto no mapa
          if (e.touches.length === 1) { lastX = e.touches[0].clientX; lastY = e.touches[0].clientY; }
          this.lastBrushKey = null;
        }, { passive: true });
      },

      animate(now) {
        requestAnimationFrame(t => this.animate(t));
        const rawDt = Math.min(0.05, (now - this.lastFrameTime) / 1000);
        this.lastFrameTime = now;
        const dt = rawDt * this.state.speed;

        if (!document.getElementById('startOverlay').classList.contains('hidden')) {
          this.camOrbit.yaw += rawDt * 0.08;
          this.updateCamera();
        }

        Shaders.waterUniforms.uTime.value += rawDt;
        WeatherAndSky.update(rawDt);
        Buildings.update(dt > 0 ? dt : rawDt * 0.35);
        Traffic.update(dt);
        PointsSystem.update(now / 1000);
        MissionSystem.updateTimer();

        this.signalTimer += rawDt * (this.state.speed || 1);
        if (this.signalPhase === 0 && this.signalTimer > 6.5) { this.signalPhase = 1; this.signalTimer = 0; }
        else if (this.signalPhase === 1 && this.signalTimer > 1.6) { this.signalPhase = 0; this.signalNSGreen = !this.signalNSGreen; this.signalTimer = 0; }
        Roads.updateTrafficLights(this.signalPhase, this.signalNSGreen);

        if (this.state.speed > 0) {
          this.ecoTimer += dt;
          if (this.ecoTimer >= 4.5) {
            this.ecoTimer = 0;
            InfraSim.tickEconomyAndGrowth();
          }
        }

        if (this.composer) this.composer.render();
        else this.renderer.render(this.scene, this.camera);
      }
    };

    window.onload = function () {
      try {
        App.init();
      } catch (err) {
        console.error('Initialization error:', err);
        const toast = document.getElementById('toast');
        if (toast) {
          toast.textContent = 'Erro ao iniciar WebGL: ' + err.message;
          toast.classList.remove('hidden');
        }
      }
    };
  