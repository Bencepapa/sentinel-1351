'use strict';
// Version 2.0: the packed PRG (boot.asm), thrust (#25), the two bugs of briefs/v10-test-notes.md
// (red fighters after a jump, white points left on the radar), the second display (#7, #1), the gray
// stars, the sun and the planet (#6, #5), the radar's heights (#4).
module.exports = function ({boot, run, check, snap, PROGRAMS}) {
  const crypto = require('crypto'), Video = require('../src/video.js');
  const C128 = require('../src/machine.js').C128 || require('../src/machine.js');
  const sha = b => crypto.createHash('sha1').update(b).digest('hex');
  const late = m => { let n = 0; for (let i = 0; i < m.vicLog.length; i += 4) { const [l, c, r] = m.vicLog.slice(i, i + 3);
    if ((r === 32 || r === 33) && c >= 16 && c <= 55 && ((l >= 50 && l <= 76) || (l >= 230 && l <= 245))) n++; } return n; };
  const play = (frames = 120) => { const k = boot('game', 'trace'); k.m.dma = true; run(k.m, k.hooks, frames); return {k, m: k.m, A: k.m.ram, S: k.p.symbols}; };
  const press = (g, col, row, frames = 4) => { run(g.m, g.k.hooks, frames, () => g.m.setKey(col, row, true)); g.m.setKey(col, row, false); };
  const energy = (A, at) => [0, 1, 2, 3].reduce((v, i) => v * 10 + A[at + i] - 0x70, 0);

  // ---- the packed PRG ---------------------------------------------------------------------
  {
    const p = PROGRAMS.game, prg = new Uint8Array(Buffer.from(p.prg, 'base64'));
    const m = new C128('c128');
    m.loadPrg(prg);
    m.vdcRam.fill(0xFF); m.vdcReg[10] = 0;       // whatever was on the second display
    // BASIC's ROMs are in at the SYS: reading them would be a bug that plain RAM hides
    const read = C128.prototype.read;
    let romReads = 0;
    C128.prototype.read = function (a) {
      if (this.mmuCR === 0 && a >= 0x4000 && a < 0xD000) { romReads++; return 0xFF; }
      return read.call(this, a);
    };
    try { m.unpack(p.boot, p.entry); } finally { C128.prototype.read = read; }
    check(sha(m.ram.slice(0x1C01, 0xFF00)) === p.image && !romReads,
      `packed PRG: ${prg.length} bytes unpack in place to the whole load image $1C01-$FEFF, no read of a ROM`);
    const picture = Buffer.concat(p.picture.map(([a, n]) => Buffer.from(m.vdcRam.slice(a, a + n))));
    check(sha(picture) === p.pictureSum && m.vdcReg[12] === 0x10 && m.vdcReg[20] === 0x18 && m.vdcReg[10] === 0x20 && !(m.vdcReg[26] & 15),
      `packed PRG: the second display's picture (${picture.length} bytes) is in the VDC's RAM, the title's screen shown, black, no cursor`);
  }

  // ---- thrust, against the C64 game with the key held 100 frames, then released ------------------
  {
    const o = boot('c64game', 'trace'), R = o.m.ram;
    run(o.m, o.hooks, 400);
    R[0x88] = R[0xBA] = R[0xFB] = 0; o.m.dma = true;
    run(o.m, o.hooks, 30);
    const g = play(), {m, A, S} = g;
    const trace = (mm, hooks, mem, hud, speed, z) => {
      const e0 = energy(mem, hud), full = [], back = [], z0 = mem[z] | mem[z + 1] << 8;
      for (let i = 0; i < 100; i++) { mm.setKey(1, 1, true); mm.runFrame(); full.push(mem[speed]); }
      mm.setKey(1, 1, false);
      const used = e0 - energy(mem, hud), closer = (z0 - (mem[z] | mem[z + 1] << 8)) & 0xFFFF;
      for (let i = 0; i < 60; i++) { mm.runFrame(); back.push(mem[speed]); }
      return {up: full.indexOf(5), down: back.indexOf(0x41), used, closer};
    };
    const a = trace(o.m, o.hooks, R, 0x543E, 0xF209, 0x22), b = trace(m, g.k.hooks, A, S.HUDE, S.RSPD, S.ENZ);
    check(Math.abs(a.up - b.up) <= 4 && Math.abs(a.down - b.down) <= 4 && Math.abs(a.used - b.used) < a.used * 0.1 && Math.abs(a.closer - b.closer) < a.closer * 0.12,
      `thrust (#25): full speed after ${b.up} frames (C64 ${a.up}), at rest again after ${b.down} (${a.down}); 100 frames cost ${b.used} energy (${a.used}) and bring everything ${b.closer} closer (${a.closer})`);
    A[S.APPR] = 0; A[S.TRUN] = A[S.TRACK] = A[S.TON] = 1;
    run(m, g.k.hooks, 2, () => m.setKey(1, 1, true)); m.setKey(1, 1, false);
    check(!A[S.TRUN] && !A[S.TON], 'thrust: the tracking computer lets go');
    A[S.HYPON] = 2; A[S.HCNT] = 50; A[S.HNORAD] = 1; run(m, g.k.hooks, 1);
    const e = energy(A, S.HUDE); run(m, g.k.hooks, 5, () => m.setKey(1, 1, true)); m.setKey(1, 1, false);
    check(e - energy(A, S.HUDE) <= 6 && A[S.RSPD] === 0x41 && !A[S.V2THR], 'thrust: not in hyperspace');
  }

  // ---- a jump while a squadron warps in ------------------------------------------------------
  {
    let ghosts = 0, jumps = 0, points = 0;
    for (const at of [1, 10, 30, 45, 58]) {
      const g = play(80), {m, A, S} = g;
      press(g, 7, 5); run(m, g.k.hooks, 260);
      A[S.M_STATE + 24] = 1; A[S.M_COUNT + 24] = 5; A[S.SQTYPE] = 1; A[S.ARRFX] = 1;
      run(m, g.k.hooks, at);
      A[S.M_STATE + 27] = A[S.M_COUNT + 27] = 0; A[S.M_CURX] = A[S.M_SELX] = 7; A[S.MJUMPF] = 1;
      let inside = false;
      for (let i = 0; i < 1500; i++) {
        m.runFrame();
        if (A[S.HYPON]) { inside = true; if (A[S.ALIVE] | A[S.ALIVE + 1] | A[S.ALIVE + 2]) ghosts++; }
        if (inside && !A[S.HYPON]) { jumps++; break; }
      }
      if (A[S.ARRFX]) points++;
    }
    check(jumps === 5 && !ghosts && !points, `warp-in cut by a jump: no fighters appear in hyperspace (${jumps} jumps, ${ghosts} frames with ghosts)`);
  }

  // ---- an explosion cut by the map leaves nothing on the cockpit's art ------------------------
  {
    let before = 0, left = 0, over = 0;
    for (const at of [6, 12, 20, 30, 39]) {
      const g = play(), {m, A, S} = g, art = A.slice(0x7680, 0x7CC0);
      const changed = () => A.subarray(0x7680, 0x7CC0).reduce((n, v, i) => n + (v !== art[i] ? 1 : 0), 0);
      A[S.EXPX] = 0x50; A[S.EXPY] = 0x80; A[S.EVX0] = 0; A[S.EVY0] = 0x10; A[S.EXPL] = 1;
      A[S.EXPX2] = 0x40; A[S.EXPY2] = 0x90; A[S.EXPL2] = 1;
      run(m, g.k.hooks, at); before += changed();
      press(g, 7, 5); run(m, g.k.hooks, 100); left += changed(); over += A[S.OVRUN];
      if (!A[S.MAPSHOWN] || A[S.EXPL] || A[S.EXPL2] || A[S.EXPB] || A[S.EXPB2]) left += 1000;
    }
    check(before > 50 && !left && !over, `explosion cut by the map: ${before} bytes of the radar and the guns had its points, ${left} keep them`);
  }

  // ---- the gray stars, the sun and the planet (#6, #5: sky.asm) --------------------------------
  {
    const VIEW = 120, CELLS = 600;
    const quiet = (x, y) => { const g = play(90), {A, S} = g;     // (the start sector is entered) nobody anywhere, the ship in sector x, y
      for (let i = 0; i < 60; i++) if (A[S.M_STATE + i] < 0x80) A[S.M_STATE + i] = A[S.M_COUNT + i] = 0;
      A[S.M_SELX] = x; A[S.M_SELY] = y; A[S.WTCNT] = 200; run(g.m, g.k.hooks, 40); return g; };
    // what the VIC shows in the view's middle (line 140) and below it (line 205)
    const watch = g => { const at = {}; const seen = {};
      g.k.hooks.on('SPRGUNS', () => { seen.d17 = (seen.d17 | g.m.vic[0x17]) & 0xFF; });   // (the sweep is tall in every third frame)
      g.k.hooks.on('V2SKY', () => { seen.view = {en: g.m.vic[0x15], d17: g.m.vic[0x17], d1b: g.m.vic[0x1b], ptr: Array.from(g.A.subarray(0x47F8, 0x4800))}; });
      return Object.assign(at, {seen}); };
    const grays = A => new Set(A.subarray(0x3000 + VIEW, 0x3000 + VIEW + CELLS));
    const same = g => { let n = 0; for (let i = VIEW; i < VIEW + CELLS; i++) if ((g.m.colorRam[i] & 15) !== g.A[0x3000 + i]) n++; return n; };

    const shown = {}, sweep = new Set();
    for (const [x, y] of [[4, 2], [5, 3], [3, 1], [6, 4], [4, 1], [2, 2], [0, 0], [9, 5]]) {
      const g = quiet(x, y), w = watch(g); run(g.m, g.k.hooks, 3);
      const v = w.seen.view; shown[x + ',' + y] = ((v.en & 0x6C) === 0x6C ? 'sun' : '') + (v.en & 0x10 ? v.d17 & 0x10 ? '+PLANET' : '+planet' : '');
      sweep.add(w.seen.d17);
      if (x === 4 && y === 2) {
        check(JSON.stringify([3, 5, 6, 2, 4].map(i => v.ptr[i])) === '[138,139,140,141,142]' && (v.d1b & 0x7C) === 0x6C,
          'sky: the sun is sprites 3, 5, 6 and 2 behind the stars, the planet sprite 4');
        // the picture shown is a whole one of bank 1's 16 (left: lit from there) every 8 frames
        const all = [], turn = []; for (let n = 0; n < 32; n++) all.push(Buffer.from(g.m.ram1.subarray(0x9E00 + 64 * n, 0x9E40 + 64 * n)).toString('hex'));
        for (let i = 0; i < 160; i++) { g.m.runFrame(); const n = all.indexOf(Buffer.from(g.A.subarray(0x6380, 0x63C0)).toString('hex')); if (n >= 0 && n !== turn[turn.length - 1]) turn.push(n); }
        check(new Set(turn).size === 16 && turn.every((n, i) => n < 16 && (!i || n === (turn[i - 1] + 1) % 16)), `sky: the planet turns, 16 pictures in order (${turn.length} in 160 frames)`);
        snap(g.m, 'v2-sky');
      }
    }
    check(shown['4,2'] === 'sun+PLANET' && shown['5,3'] === 'sun+PLANET' && shown['3,1'] === 'sun+planet' && shown['6,4'] === 'sun+planet' &&
      shown['4,1'] === 'sun+planet' && shown['2,2'] === 'sun' && shown['0,0'] === 'sun' && shown['9,5'] === 'sun',
      `sky: the sun everywhere, the planet from the 12 sectors around it, large next to it (${JSON.stringify(shown)})`);

    check([...sweep].every(v => (v & 0x88) === 0x80), `sky: below the view the right gun and the radar's sweep have their own height again, with the large planet too ($D017 ${[...sweep].map(v => v.toString(16))})`);

    // steering: they move as far as the stars are moved, out of the view, and come round again
    {
      const f = quiet(4, 2), B = f.A, T = f.S, ww = watch(f); let sum = 0, gone = 0, back = 0, wrong = 0, n = 0;
      const turned = () => B[T.SKH] | B[T.SKHH] << 8;
      f.k.hooks.on('SKY', () => { sum += (B[T.SHX] << 24 >> 24) * 2; });       // (screen pixels: a star's point is 2 wide)
      for (let i = 0; i < 25; i++) { f.m.mouse.x -= 4; f.m.runFrame(); }
      for (; n < 1600 && !back; n++) {
        B[T.WTCNT] = 200; if (n % 4 === 0) f.m.mouse.x -= 2; f.m.runFrame();   // (the crosshair glides back)
        if (Math.abs(((turned() - sum) % 1024 + 1024 + 512) % 1024 - 512) > 4) wrong++;
        const on = (ww.seen.view.en & 0x6C) !== 0;
        if (!on) gone++; else if (gone > 100) back = n;
      }
      check(!wrong && gone > 100 && back, `sky: steering moves the sun as far as the stars; out of the view for ${gone} frames, round again after ${back} (${wrong} frames apart)`);
      const v0 = quiet(4, 2), ys = []; const run2 = dy => { for (let i = 0; i < 30; i++) { v0.m.mouse.y += dy; v0.m.runFrame(); } run(v0.m, v0.k.hooks, 90); ys.push(v0.A[v0.S.SKV]); };
      run2(3); run2(-3); run2(-3);
      check(ys[0] > 55 && ys[2] < 35 && ys.every(v => v <= 94), `sky: up and down against the crosshair, inside the view (${ys})`);
    }

    // an approach: the sun is there, the blip on the radar too, and the shapes are back before the fight
    {
      const f = quiet(4, 2), B = f.A, T = f.S, c = B[T.M_SELY] * 10 + B[T.M_SELX], ww = watch(f);
      B[T.M_STATE + c] = 2; B[T.M_COUNT + c] = 6;
      const cpu = f.m.cpu, s = [cpu.pc, cpu.sp, cpu.p, cpu.x, cpu.a, cpu.y];
      cpu.push(255); cpu.push(243); cpu.pc = T.SECTORIN; cpu.p |= 4; while (cpu.pc !== 0xFFF4) cpu.step(); [cpu.pc, cpu.sp, cpu.p, cpu.x, cpu.a, cpu.y] = s;
      let sun = 0, frames = 0, blip = 0, noShape = 0, lateN = 0;
      const line = () => f.m.read(0xD012) + (f.m.read(0xD011) & 0x80 ? 256 : 0);
      let low = null; f.k.hooks.on('SPRGUNS', () => { low = {x: f.m.vic[8], y: f.m.vic[9], ptr: B[0x47FC], col: f.m.vic[0x2B] & 15, d1c: f.m.vic[0x1C], d1d: f.m.vic[0x1D], d17: f.m.vic[0x17], line: line()}; });
      for (let i = 0; i < 4000 && !B[T.ALIVE]; i++) {
        B[T.SHLD] = 30; f.m.mouse.x += i % 80 < 40 ? 1 : -1; f.m.runFrame(); lateN += late(f.m);
        if (B[T.BLIPON] && !B[T.V2NEAR] && low) { frames++; if ((ww.seen.view.en & 0x6C) === 0x6C) sun++;
          if (Math.abs(low.x - B[T.ESH]) > 4 || Math.abs(low.y - B[T.ESH + 1]) > 2 || low.ptr < 0x36 || low.ptr > 0x38 || low.col !== 3 || (low.d1c | low.d1d | low.d17) & 0x10) blip++; }
        if (B[T.ALIVE] && B[T.SHLT] !== 2) noShape++;
      }
      check(frames > 300 && sun > 30 && blip <= 6 && !noShape && B[T.ALIVE] && lateN <= 6, `sky: approaching a squadron the sun is there (${sun} of ${frames} frames, steering takes it away), the blip on the radar is right (${blip} frames late), the fighters have their shapes at once (${lateN} late splits)`);
    }

    // the colours: through the map, a torpedo, and the switch
    const g = quiet(4, 2), {m, A, S} = g, w = watch(g);
    check([1, 11, 12, 15].every(c => grays(A).has(c)) && !same(g), 'stars: dark gray, gray, light gray and white from the middle outwards, no work for the processor');
    press(g, 7, 5); run(m, g.k.hooks, 40);
    const map = A[S.MAPSHOWN] && !(w.seen.view.en & 0x7C);
    press(g, 7, 5); run(m, g.k.hooks, 60);
    check(map && !A[S.MAPSHOWN] && !same(g) && (w.seen.view.en & 0x7C) === 0x7C, 'sky: gone while the map is open, then back, and so are the grays');
    press(g, 7, 4); run(m, g.k.hooks, 20);
    const flying = A[S.TPF] === 1 && !(w.seen.view.en & 0x68);
    run(m, g.k.hooks, 200);
    check(flying && !A[S.TPF] && !same(g) && (w.seen.view.en & 0x7C) === 0x7C, 'sky: a torpedo has its sprites to itself; after its blast the stars are gray again');
    press(g, 1, 6); run(m, g.k.hooks, 30);
    const off = !(w.seen.view.en & 0x7C) && grays(A).size === 1 && grays(A).has(1) && !same(g);
    press(g, 7, 5); run(m, g.k.hooks, 40); press(g, 7, 5); run(m, g.k.hooks, 60);
    const still = !(w.seen.view.en & 0x7C) && grays(A).size === 1 && !same(g);
    press(g, 1, 6); run(m, g.k.hooks, 30);
    check(off && still && (w.seen.view.en & 0x7C) === 0x7C && grays(A).size === 4 && !same(g), 'key E: the original look (white stars, nothing else), and back');
    check(!A[S.OVRUN], `sky: ${A[S.OVRUN]} overruns so far`);

    // a squadron comes in: its shapes are there before its ships, whatever its type
    // (also right after the level menu, whose code leaves SHLT at $7F)
    for (const [type, menu] of [[1, 0], [2, 0], [3, 0], [1, 1], [2, 1], [3, 1]]) {
      const f = quiet(4, 2), B = f.A, T = f.S, wf = watch(f), c = B[T.M_SELY] * 10 + B[T.M_SELX];
      const sky = B[T.SHLT] === 0x80;
      if (menu) { B[T.SHLT] = 0x7F; B.fill(0x22, 0x6000, 0x63C0); }
      B[T.M_STATE + c] = type; B[T.M_COUNT + c] = 3; B[T.MVON] = 0; f.m.cpu.x = c;
      B[T.SQTYPE] = type; B[T.shpj] = 0x20; B[T.ARRFX] = 1;          // (what SQINCHK does)
      let early = 0, n = 0;
      while (!B[T.ALIVE] && n++ < 200) { f.m.runFrame(); if (B[T.ALIVE] && B[T.SHLT] !== type) early++; }
      const at = T['TSH' + type], len = [0, 15, 7, 8][type] * 64;
      check(sky && B[T.ALIVE] && !early && !(wf.seen.view.en & 0x0C) && Buffer.from(B.subarray(0x6000, 0x6000 + len)).equals(Buffer.from(B.subarray(at, at + len))),
        `sky: gives the fighters of type ${type} their shapes back before they come in${menu ? ', after the menu too' : ''}`);
    }

    // a game that ends while the slots are being filled: the next one fills them from the start
    {
      const f = quiet(4, 2), B = f.A, T = f.S;
      B[T.v2i_l + 1] = 0x80; B[T.v2i_h + 1] = 0x61; B[T.SHLT] = 1; B.fill(0x22, 0x6000, 0x63C0);
      run(f.m, f.k.hooks, 10);
      for (let i = 0; i < T.NSTARS; i++) B[T.STARX + i] = B[T.STARY + i] = 0;      // (as after a reset: they are erased at 0, 0)
      run(f.m, f.k.hooks, 50);
      check(!f.m.stopped && B[T.SHLT] === 0x80 && Buffer.from(B.subarray(0x6000, T.SKYOR)).equals(Buffer.from(f.m.ram1.subarray(0x9400, 0x9400 + T.SKYOR - 0x6000))),
        'sky: a load cut short (the end of a game) starts again from the beginning, and the stars without a place leave the code alone');
    }

    // what it costs
    let lates = 0, over = 0, guns = 0;
    for (const [x, y] of [[4, 2], [0, 0]]) {
      const f = quiet(x, y);
      f.k.hooks.on('SPRGUNS', () => { guns = Math.max(guns, f.m.read(0xD012)); });
      for (let i = 0; i < 400; i++) { f.A[f.S.WTCNT] = 200; f.m.mouse.x += i % 23 - 11; f.m.mouse.y += i % 17 - 8; f.m.mouse.left = i % 30 < 20; f.m.runFrame(); lates += late(f.m); }
      over += f.A[f.S.OVRUN];
    }
    check(!lates && !over && guns <= 214, `sky: steering and firing under the sun: ${lates} late split writes, ${over} overruns, the guns' sprites from line ${guns} (before 2.0: 214)`);
  }

  // ---- the radar's heights (#4: radar.asm), against the cockpit's own radar, which run.js holds to the original ----
  {
    const mk = name => { const k = boot(name, 'trace'); run(k.m, k.hooks, 60); return {k, m: k.m, A: k.m.ram, S: k.p.symbols}; };
    const g = mk('game'), o = mk('cockpit');
    const call = (x, a) => { const c = x.m.cpu; c.push(255); c.push(243); c.pc = a; c.p |= 4; let n = 0; const t = c.cycles;
      while (c.pc !== 0xfff4 && n++ < 1e5) c.step(); return c.cycles - t; };
    const px = (A, x, y) => A[0x6000 + (y >> 3) * 320 + (y & 7) + (x >> 2) * 8] >> (6 - 2 * (x & 3)) & 3;
    const marks = A => { const out = []; for (let y = 130; y < 190; y++) for (let x = 32; x < 128; x++) if (px(A, x, y) === 3) out.push(x + ',' + y); return out.join(' '); };
    const clear = A => { for (let y = 130; y < 190; y++) for (let x = 32; x < 128; x++) if (px(A, x, y) === 3) A[0x6000 + (y >> 3) * 320 + (y & 7) + (x >> 2) * 8] &= ~(3 << (6 - 2 * (x & 3))); };
    let sd = 4711; const rnd = n => { sd = (sd * 1103515245 + 12345) & 0x7fffffff; return (sd >> 8) % n; };
    let bad = '', shown = 0, up = 0, down = 0, slow = 0;
    clear(g.A); const empty = g.A.slice(0x6000, 0x7F40);
    for (let t = 0; t < 600 && !bad; t++) {
      const near = t % 3 !== 0, off = t % 4 === 1, at = [];
      for (let i = 0; i < 3; i++) at.push([near ? 0x8600 + rnd(0x540) : rnd(0x10000), near ? 0x8890 + rnd(401) - 200 : rnd(0x10000), near ? 0x8180 + rnd(0x980) : rnd(0x10000)]);
      for (const {A, S} of [g, o]) {
        clear(A);
        for (let i = 0; i < 3; i++) { A[S.RBON + i] = 0; A[S.GSIZE + i] = 3;
          [S.ENX, S.ENY, S.ENZ].forEach((b, j) => { A[b + 2 * i] = at[i][j] & 255; A[b + 2 * i + 1] = at[i][j] >> 8; }); }
        A[S.LRMODE] = near ? 0 : 1; A[S.SYSHP + 1] = A[S.SYSHP + 2] = 9;
        [0x86, 0x8A, 0x82, 0x8A].forEach((v, j) => { A[S.RXLO + j] = near ? v : [1, 0xFE, 1, 0xFE][j]; });
      }
      g.A[g.S.V2OFF] = off ? 1 : 0;
      for (let n = 0; n < 6; n++) { g.m.cpu.p &= ~1; slow = Math.max(slow, call(g, g.S.RADAR)); g.m.cpu.p |= 1; slow = Math.max(slow, call(g, g.S.RADAR)); call(o, o.S.RADAR); }   // (C: the pass's halves)
      const want = new Set();
      for (let i = 0; i < 3; i++) {
        const on = o.A[o.S.RBON + i], x = o.A[o.S.RBX + i], y = o.A[o.S.RBY + i];
        if (!on !== !g.A[g.S.RBON + i] || (on && (x !== g.A[g.S.RBX + i] || y !== g.A[g.S.RBY + i]))) bad = `slot ${i} of ${at[i]}: not where the original's is`;
        if (!on) continue;
        shown++;
        const dy = at[i][1] - 0x8890, rows = Math.min(12, Math.floor(near ? dy / 8 : (dy >> 8) / 8));
        const end = Math.max(146, Math.min(180, y + 1 + rows));
        if (end < y + 1) up++; else if (end > y + 1) down++;
        const at1 = off ? y + 1 : end;               // the H's middle; the stem from our plane to 3 rows from it
        for (const [j, r] of [[0, -1], [0, 0], [0, 1], [1, 0], [2, -1], [2, 0], [2, 1]]) want.add((x + j) + ',' + (at1 + r));
        if (off) continue;
        for (let r = end + 3; r <= y + 1; r++) want.add((x + 1) + ',' + r);
        for (let r = y + 1; r <= end - 3; r++) want.add((x + 1) + ',' + r);
      }
      const seen = marks(g.A).split(' ').filter(Boolean);
      const miss = [...want].filter(q => { const [x, y] = q.split(',').map(Number); return px(g.A, x, y) !== 3 && px(g.A, x, y) !== 2; });
      if (seen.some(q => !want.has(q)) || miss.length) bad = bad || `case ${t}: ${seen.filter(q => !want.has(q)).slice(0, 4)} too many, ${miss.slice(0, 4)} missing`;
    }
    clear(g.A);
    check(!bad && shown > 300 && up > 80 && down > 80 && Buffer.from(g.A.subarray(0x6000, 0x7F40)).equals(Buffer.from(empty)),
      `radar (#4): the original's marks, as high above or below their place on our plane as the ship, a stem between (${shown} marks, ${up} up, ${down} down, close and long range), the box and the circle whole; key E: the original's marks${bad ? ' - ' + bad : ''}`);
    check(slow < 6800, `radar: at most ${slow} cycles a pass, with the longest stems`);
  }

  // ---- the second display -------------------------------------------------------------------
  {
    const t = boot('game', 'trace', {atTitle: true});
    run(t.m, t.hooks, 60);
    check(t.m.vdcReg[12] === 0x10 && t.m.vdcReg[20] === 0x18, 'second display: the title shows the key list');
    const g = play(), {m, A, S} = g, ram = m.vdcRam;
    const code = c => c >= 1 && c <= 26 ? String.fromCharCode(64 + c) : c >= 32 && c < 64 ? String.fromCharCode(c) : '#';
    const text = (x, y, n) => Array.from(ram.subarray(y * 80 + x, y * 80 + x + n), code).join('');
    const colour = (x, y) => ram[0x800 + y * 80 + x];
    const iconAt = i => [A[S.V2COL + i % 10], 2 + 3 * (i / 10 | 0) + (i < 30 ? 1 : 2)];
    const expected = i => { const s = A[S.M_STATE + i], n = A[S.M_COUNT + i];
      return !s ? 'BLANK' : s === 0xFF ? 'FRBASE' : s === 0x80 ? 'ENBASE' : n < 4 ? 'SQ1' : n < 7 ? 'SQ2' : 'SQ3'; };
    const wrong = () => { let w = 0; for (let i = 0; i < 60; i++) { const [x, y] = iconAt(i), c = S['V2' + expected(i)];
      if (ram[y * 80 + x] !== c || ram[y * 80 + x + 1] !== c + 1) w++; } return w; };
    run(m, g.k.hooks, 80);
    A[S.WTCNT] = 200;                             // (hold the world still while it is compared)
    run(m, g.k.hooks, 60);
    const ships = A.subarray(S.M_COUNT, S.M_COUNT + 60).reduce((n, v, i) => n + ([1, 2, 3].includes(A[S.M_STATE + i]) ? v : 0), 0);
    check(!wrong() && text(58, 17, 3) === String(ships).padStart(3, '0') && text(56, 13, 4) === String(energy(A, S.HUDE)) && text(56, 14, 5) === '05.03' && text(56, 19, 4) === 'SAFE',
      `second display: all 60 sectors, the ships' count (${text(58, 17, 3)}), energy ${text(56, 13, 4)}, sector ${text(56, 14, 5)}, JARALOBA ${text(56, 19, 4)}`);
    check(m.vdcReg[12] === 0 && m.vdcReg[20] === 8, 'second display: play shows the star cluster');
    // the planet has its nine characters to itself (#1)
    const planet = new Set(); for (let y = 10; y < 13; y++) for (let x = 22; x < 25; x++) planet.add(y * 80 + x);
    let shared = 0; for (let i = 0; i < 60; i++) { const [x, y] = iconAt(i), my = 2 + 3 * (i / 10 | 0) + (i < 30 ? 2 : 1);
      for (const c of [y * 80 + x, y * 80 + x + 1, my * 80 + x, my * 80 + x + 1]) if (planet.has(c)) shared++; }
    check(!shared && [...planet].every(c => ram[c] >= S.V2PLCH), 'second display (#1): no icon or mark shares a character with the planet');
    A[S.SYSHP + 1] = 1; A[S.SYSHP + 4] = 0; A[S.M_ENGC + 4] = 90; A[S.M_ENGC] = 90;
    const saved = [...A.subarray(S.M_STATE, S.M_STATE + 60)];
    run(m, g.k.hooks, 40);
    const [bx, by] = iconAt(A[S.M_INNER]);
    check(text(74, 4, 4) === 'LOW ' && text(74, 7, 4) === 'DOWN' && text(74, 3, 4) === 'OK  ' && text(56, 19, 5) === 'SIEGE' && (colour(22, 10) & 0x10) && (colour(bx, by) & 0x10),
      'second display: a weak and a destroyed system, the planet under siege and an attacked base blink');
    A[S.SYSHP + 4] = 5; A[S.M_ENGC + 4] = A[S.M_ENGC] = 0;
    for (let i = 0; i < 40; i++) A[S.LRROW + i] = 0x40;
    [0x57, 0x41, 0x52, 0x4E, 0x40, 0x71, 0x79].forEach((c, i) => { A[S.LRROW + 5 + i] = c; });
    run(m, g.k.hooks, 40);
    check(text(25, 23, 7) === 'WARN 19', `second display: the message row ("${text(25, 23, 7)}")`);
    void saved;
    snap(m, 'v2-second-display');

    // what it costs: nothing late, no frame over, also with a VDC that stays busy for 200 cycles a byte
    for (const wait of [0, 200]) {
      const f = play(80), M = f.m, B = f.A, T = f.S;
      M.vdcWait = wait;
      let rounds = 0, lates = 0;
      f.k.hooks.on('V2ROUND', () => rounds++);
      for (let i = 0; i < 600; i++) {
        if (i === 200 || i === 420) M.setKey(7, 5, true);
        if (i === 204 || i === 424) M.setKey(7, 5, false);
        M.runFrame(); lates += late(M);
      }
      check(rounds >= 6 && !lates && !B[T.OVRUN], `second display: ${rounds} rounds in 12 s of flight and map${wait ? ' with a slow VDC' : ''}, ${lates} late split writes, ${B[T.OVRUN]} overruns`);
    }
  }

  // ---- the level menu's settings, ENHANCED ON / OFF and SPEED (menu.asm) -----------------------------------
  for (const mouse of [false, true]) {
    const k = boot('game', 'trace', {atTitle: true}), g = {k, m: k.m}, m = k.m, A = m.ram, S = k.p.symbols;
    m.dma = true;
    let over = 0, lates = 0;
    const go = (n, until) => { for (let i = 0; i < n && !(until && until()); i++) { m.runFrame(); over += A[S.OVRUN]; lates += late(m); } };
    const fire = () => { if (mouse) m.mouse.left = true; else m.joy2 = 16; go(3); m.mouse.left = false; m.joy2 = 0; go(3); };
    const move = (d, row) => { for (let i = 0; i < 90 && A[S.MENUROW] !== row; i++) { if (mouse) m.moveMouse(0, -6 * d); else m.joy2 = d > 0 ? 2 : 1; go(1); } m.joy2 = 0; go(2); return A[S.MENUROW] === row; };
    const colours = () => [...new Set(A.subarray(S.COLORDATA + 120, S.COLORDATA + 720))].length;
    // the item's word: its last three glyphs, against the font (the smaller letters: a pixel is a pair)
    const word = () => [0, 1, 2].map(i => ['ON', 'OFF'].map(w => w.padEnd(3)).map(w => { const code = w[i] === ' ' ? 0x40 : w.charCodeAt(i);
      for (let y = 0; y < 8; y++) for (let b = 0; b < 8; b++) if ((A[0x6000 + 15 * 320 + (26 + 2 * i + (b >> 2)) * 8 + y] >> (6 - 2 * (b & 3)) & 3) !== (A[0x4000 + code * 8 + y] >> (7 - b) & 1) * 2) return 0;
      return 1; })).reduce((t, v) => [t[0] & v[0], t[1] & v[1]], [1, 1]).join('');
    const open = () => { m.setKey(0, 6, true); go(60, () => A[S.TITLEMENU]); m.setKey(0, 6, false); go(12); };
    const begin = () => { fire(); for (let i = 0; i < 1500 && !A[S.MAPSHOWN]; i++) { m.setKey(7, 4, i % 20 < 4); go(1); } m.setKey(7, 4, false);
      go(20); m.setKey(7, 5, true); go(4); m.setKey(7, 5, false); go(60, () => A[S.SHLT] === 0x80); go(12); };
    const sky = () => A[S.SKENA];           // (the sprites of the sun and the planet that are in sight)
    go(300);
    open();
    const first = word() === '10' && !A[S.V2OFF] && colours() === 4 && A[S.MENUROW] === 0;
    const down = move(1, 5) && A[S.DIFF] === 4 && A[0x4400 + 15 * 40 + 10] === 0x13 && A[0x4400 + 13 * 40 + 12] === 0x19 && A[0x4400 + 17 * 40 + 10] === 0x16;
    fire();
    const off = word() === '01' && A[S.V2OFF] === 1 && A[S.TITLEMENU] === 1;
    fire(); const on = word() === '10' && !A[S.V2OFF] && A[S.TITLEMENU] === 1;
    fire();                                        // OFF, and a level taken at once: the colours follow in the confirm
    const up = move(-1, 4) && A[S.DIFF] === 4 && word() === '01';
    if (!mouse) snap(m, 'v2-menu-enhanced-off');
    begin();
    const plain = A[S.DIFF] === 4 && colours() === 1 && A[S.SHLT] === 0x80 && !sky() &&
      Buffer.from(A.subarray(0x6100, 0x6200)).equals(Buffer.from(m.ram1.subarray(S.SKYB1 + 0x100, S.SKYB1 + 0x200)));
    // F7 back to the title: the choice stays; ON again, the first level
    const before = lates;
    m.setKey(0, 3, true); go(6); m.setKey(0, 3, false); go(600, () => A[S.OVOWNER] === S.TITLEOWNER);
    go(10); lates = before; go(140);   // (the title blackens the picture wherever the beam is when it takes over)
    open();
    const kept = word() === '01' && A[S.V2OFF] === 1 && A[S.MENUROW] === 0;
    const again = move(1, 5) && (fire(), word() === '10') && move(-1, 0) && A[S.DIFF] === 0;
    begin();
    const rich = A[S.DIFF] === 0 && colours() === 4 && A[S.SHLT] === 0x80 && sky();
    check(first && down && off && on && up, `level menu (${mouse ? 'mouse' : 'joystick'}): the row below the levels switches ENHANCED ON / OFF and starts nothing ${[first, down, off, on, up].map(Number).join('')}`);
    check(plain && kept && again && rich && !over && !lates, `level menu: OFF gives white stars and an empty sky, a new game keeps it, ON brings both back, ${lates} late splits, ${over} overruns ${[plain, kept, again, !!rich].map(Number).join('')}`);
  }

  // ---- SPEED SLOW / NORMAL / FAST (#10) ----------------------------------------------------------
  {
    const seen = {};
    for (const [name, fires] of [['NORMAL', 0], ['FAST', 1], ['SLOW', 2]]) {
      const k = boot('game', 'trace', {atTitle: true}), m = k.m, A = m.ram, S = k.p.symbols;
      m.dma = true;
      let lates = 0, steps = 0, fgs = 0, shots = 0, ticks = 0;
      const go = (n, until) => { for (let i = 0; i < n && !(until && until()); i++) { m.runFrame(); lates += late(m) ? 1 : 0; } };
      k.hooks.on('stk2', () => { steps += m.cpu.y; }); k.hooks.on('EDRIFT', () => fgs++); k.hooks.on('EFIRE', () => shots++); k.hooks.on('M_TICK', () => ticks++);
      const word = text => [...text.padEnd(6)].every((c, i) => { const code = c === ' ' ? 0x40 : c.charCodeAt(0);
        for (let y = 0; y < 8; y++) for (let b = 0; b < 8; b++) if ((A[0x6000 + 17 * 320 + (22 + 2 * i + (b >> 2)) * 8 + y] >> (6 - 2 * (b & 3)) & 3) !== (A[0x4000 + code * 8 + y] >> (7 - b) & 1) * 2) return false;
        return true; });
      const open = () => { m.setKey(0, 6, true); go(60, () => A[S.TITLEMENU]); m.setKey(0, 6, false); go(12); };
      const move = (d, row) => { for (let i = 0; i < 90 && A[S.MENUROW] !== row; i++) { m.joy2 = d; go(1); } m.joy2 = 0; go(2); };
      const fire = () => { m.joy2 = 16; go(3); m.joy2 = 0; go(3); };
      const rates = () => [A[S.STARTK + 7], A[S.FGSTEP + 5], A[S.EFRAME + 1], A[S.TRKFRAME + 13] << 8 | A[S.TRKFRAME + 5], A[S.APPASSES + 18] << 8 | A[S.APPASSES + 10], A[S.CHARGE2 + 6],
        A[S.g_wd0 + 6], A[S.g_wd0 + 13], A[S.g_wd0 + 20], A[S.g_wd0 + 37], A[S.et_run + 5],
        m.ram1[S.B1MINES + S.MNSTARON + 1 - S.MNSTART], m.ram1[S.B1MINES + S.MNSTAROFF + 1 - S.MNSTART]];
      go(300); open(); move(2, 6);
      for (let i = 0; i < fires; i++) fire();
      const shown = word(name), menu = A[S.TITLEMENU] === 1;
      move(1, 0);
      if (name === 'FAST') snap(m, 'v2-menu-speed');
      fire();
      for (let i = 0; i < 1500 && !A[S.MAPSHOWN]; i++) { m.setKey(7, 4, i % 20 < 4); go(1); }
      m.setKey(7, 4, false); go(20); m.setKey(7, 5, true); go(4); m.setKey(7, 5, false); go(100);
      for (let i = 0; i < 60; i++) if (A[S.M_STATE + i] > 0 && A[S.M_STATE + i] < 0x80) A[S.M_STATE + i] = A[S.M_COUNT + i] = 0;
      steps = ticks = 0; go(1200);
      const flight = [steps / 1200, ticks / 1200], quietLates = lates;
      // a long fight with type 3, turning and firing all the time
      const c = A[S.M_SELY] * 10 + A[S.M_SELX]; let fight = 0, joy = 0, hold = 0, sd = 7; const rnd = () => (sd = (sd * 1103515245 + 12345) & 0x7fffffff) >> 8;
      lates = fgs = shots = 0;
      for (let i = 0; i < 1800; i++) {
        A[S.SHLD] = 40; m.setKey(1, 2, !!A[S.TRUN] && i % 8 < 4);
        const alive = A[S.ALIVE] || A[S.ALIVE + 1] || A[S.ALIVE + 2];
        if (!alive && !A[S.ARRFX] && !A[S.APPR]) { A[S.M_STATE + c] = 3; A[S.M_COUNT + c] = 9; A[S.MVON] = 0; A[S.SQTYPE] = 3; A[S.shpj] = 0x20; A[S.ARRFX] = 1; }
        if (--hold < 0) { hold = 10 + rnd() % 50; joy = [0, 1, 2, 4, 8, 5, 6, 9, 10][rnd() % 9]; }
        m.joy2 = joy | (i % 40 < 20 ? 16 : 0);
        const f0 = fgs, s0 = shots; go(1); if (alive && !A[S.TRUN]) fight++; else { fgs = f0; shots = s0; }
      }
      m.joy2 = 0; m.setKey(1, 2, false);
      const fightLates = lates, now = rates().join();
      m.setKey(0, 3, true); go(6); m.setKey(0, 3, false); go(600, () => A[S.OVOWNER] === S.TITLEOWNER); go(150);
      A[S.STARTK + 7] = 0xE0;                      // (as a minefield left half-way leaves it)
      open(); const kept = word(name) && rates().join() === now;
      seen[name] = {shown, menu, kept, now, flight, pace: [flight[0], flight[1], fgs / fight, shots / fight], quietLates, fightLates, fight};
    }
    const N = seen.NORMAL, ratio = name => seen[name].pace.map((v, i) => +(v / N.pace[i]).toFixed(2));
    const near = (name, want) => ratio(name).every(v => Math.abs(v - want) < 0.06);
    check(['NORMAL', 'FAST', 'SLOW'].every(n => seen[n].shown && seen[n].menu && seen[n].kept), 'level menu: SPEED goes NORMAL, FAST, SLOW, starts nothing, and is kept after F7, with every rate put right again');
    check(N.now === '112,202,13,1497,870,7,33,200,54,44,216,224,112' && near('FAST', 1.25) && near('SLOW', 0.75),
      `speed (#10): NORMAL is the original's rates; stars, world, fighters and enemy fire run at ${ratio('FAST').join(', ')} (FAST) and ${ratio('SLOW').join(', ')} (SLOW) of it`);
    check(['NORMAL', 'FAST', 'SLOW'].every(n => !seen[n].quietLates && seen[n].fightLates <= seen[n].fight * 0.005 && seen[n].fight > 1200),
      `speed: late frames in a long type 3 fight, turning and firing: ${['SLOW', 'NORMAL', 'FAST'].map(n => `${n} ${seen[n].fightLates} of ${seen[n].fight}`).join(', ')} (the radar in one frame, before: 10 %)`);
  }

  // ---- the frame around the chosen group (#3: frame.asm), and the approach's pace ----------------
  {
    const start = () => {
      const k = boot('game', 'trace'), m = k.m, A = m.ram, S = k.p.symbols, x = {k, m, A, S, lates: 0};
      m.dma = true;
      x.go = (n, until) => { let i = 0; for (; i < n && !(until && until()); i++) { m.runFrame(); x.lates += late(m) ? 1 : 0; } return i; };
      x.call = (a, X = 0) => { const c = m.cpu, saved = [c.pc, c.sp, c.p, c.a, c.x, c.y]; c.x = X; c.push(255); c.push(243); c.pc = a; c.p |= 4; let n = 0; while (c.pc !== 0xfff4 && n++ < 1e5) c.step(); [c.pc, c.sp, c.p, c.a, c.x, c.y] = saved; };
      x.set = (b, v) => { A[b] = v & 255; A[b + 1] = v >> 8 & 255; };
      x.at = (dx, dy, dz) => { x.set(S.ENX, 0x88A0 + dx); x.set(S.ENY, 0x8890 + dy); x.set(S.ENZ, 0x8600 + dz); };
      x.go(300);
      const c = A[S.M_SELY] * 10 + A[S.M_SELX]; A[S.M_STATE + c] = 2; A[S.M_COUNT + c] = 3;
      x.call(S.SECTORIN); x.go(900, () => A[S.APRUN]);
      return x;
    };
    const x = start(), {m, A, S} = x; let view = 0, bad = '', shown = 0, edge = 0, hidden = 0, updated = 0, sd = 99;
    x.k.hooks.on('APPASSES', () => { view = m.vic[0x15]; });
    x.k.hooks.on('fr_end', () => { updated++; });
    const rnd = n => { sd = (sd * 1103515245 + 12345) & 0x7fffffff; return (sd >> 8) % n; };
    const settle = p => { updated = 0; for (let i = 0; i < 12; i++) { x.at(...p); m.runFrame(); } };
    x.at(0x1800, 0x600, 0x4000); for (let i = 0; i < 40; i++) { x.at(0x1800, 0x600, 0x4000); m.runFrame(); }
    const pic = Buffer.from(A.subarray(0x6380, 0x63BF)).equals(Buffer.from(m.ram1.subarray(S.SKYB1 + 0x1A00, S.SKYB1 + 0x1A3F)));
    for (let t = 0; t < 60 && !bad; t++) {
      const dz = 0x1200 + rnd(0x6000), wide = t % 4 === 3, p = [wide ? rnd(0xE000) - 0x7000 : rnd(dz >> 1) - (dz >> 2), wide ? rnd(0xE000) - 0x7000 : rnd(dz >> 2) - (dz >> 3), dz];
      settle(p);
      const px = v => Math.sign(v) * Math.min(127, Math.floor(Math.abs(v) * 512 / dz)), X = 158 + px(p[0]), Y = Math.max(90, Math.min(150, 118 + px(p[1])));
      const gx = A[S.SHOTX] + 256 * (A[S.SHOTXH] ? 1 : 0), gy = A[S.SHOTY];
      if (!(view & 2) || Math.abs(gx - X) > 4 || Math.abs(gy - Y) > 4) bad = `${p}: at ${gx}, ${gy}, not ${X}, ${Y} (${view & 2})`;
      if (Math.abs(px(p[0])) === 127) edge++; shown++;
    }
    const regs = !(m.vic[0x1C] & 2) && A[S.SPRPTR + 1] === S.SKYPLA;
    for (const p of [[0x100, 0, -0x2000], [-0x1000, 0x800, -0x5000]]) { settle(p); if (!(view & 2)) hidden++; }
    settle([0x800, 0, 0x4000]); const again = view & 2;
    A[S.SYSHP + 1] = 0; settle([0x800, 0, 0x4000]); if (!(view & 2)) hidden++; A[S.SYSHP + 1] = 9;
    A[S.V2OFF] = 1; settle([0x800, 0, 0x4000]); if (!(view & 2)) hidden++; A[S.V2OFF] = 0; settle([0x800, 0, 0x4000]);
    snap(m, 'v2-approach-frame');
    check(!bad && pic && regs && again && shown === 60 && edge > 5, `approach frame (#3): around the chosen group, at the view's edge if it is further out (${edge} of ${shown} places) ${bad}`);
    check(hidden === 4, 'approach frame: none behind the ship, with the long range scanner broken, or in the original look');
    // it leaves sprite 1 fit for the others: the map's planet, and the phasors' shot in the fight
    const planet = y => { y.m.setKey(7, 5, true); y.go(4); y.m.setKey(7, 5, false); y.go(150); return [0x1C, 0x17, 0x1D, 0x1B].map(r => y.m.vic[r] & 2).join() + '/' + (y.m.vic[0x28] & 15) + '/' + y.A[y.S.MAPSHOWN]; };
    const w = start(), o = start(); o.A[o.S.V2OFF] = 1; o.go(5); w.at(0x800, 0, 0x4000); w.go(30);
    const maps = [planet(w), planet(o)];
    // straight ahead to the fight: the pace, then a shot
    const f = start(); f.at(0x100, 0, 0x5000); f.lates = 0;
    const took = f.go(600, () => f.A[f.S.ALIVE]), lateN = f.lates; let shot = '';
    f.go(60); f.m.joy2 = 16; f.go(60, () => f.A[f.S.SHOTON]); f.go(3); f.m.joy2 = 0;
    shot = [0x1C, 0x17, 0x1D].map(r => f.m.vic[r] & 2).join();
    check(maps[0] === maps[1] && maps[0].endsWith('/1') && shot === '2,0,0', `approach frame: the map's planet (${maps[0]}) and the phasors' shot (${shot}) are as ever after it`);
    check(took >= 110 && took <= 145 && lateN <= 2, `approach: $5000 straight ahead takes ${took} frames (before 2.0: 141, the sun had made it 253), ${lateN} late frames`);
  }
};
