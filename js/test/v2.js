'use strict';
// Version 2.0: the packed PRG (boot.asm), thrust (#25), the two bugs of briefs/v10-test-notes.md
// (red fighters after a jump, white points left on the radar) and the second display (#7, #1).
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
};
