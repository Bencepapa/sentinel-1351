module.exports = function ({boot, run, check}) {
  // Hyperspace steering, vertical. Joystick: as the original's dodge ($B8D9), down moves the meteors DOWN
  // (bit 1 of $96 clear: Y += growth). Mouse, with the cursor shown: swapped, a deliberate difference (#29).
  const {m, hooks, p} = boot('game', 'trace');
  m.dma = true;
  run(m, hooks, 60);
  const r = m.ram, s = p.symbols;
  r[s.M_SELX] = r[s.M_SELY] = r[s.HFROMY] = 2; r[s.HFROMX] = 1; r[s.HPEND] = 1; r[s.HYPON] = 4;
  for (let i = 0; i < 1500 && r[s.HYPON] !== 2; i++) { r[s.WTCNT] = 100; m.runFrame(); }
  check(r[s.HYPON] === 2, 'port hyperspace: the jump is running');
  const st = m.saveState();
  let before = 0, joyAt = 0, after = 0, calls = 0;
  hooks.on('HDODGE', () => { r[s.HMACT] = 1; r[s.HMSHP] = 0x70; r[s.HMY] = 120; r[s.HMX] = 80; r[s.HMXH] = 0; before = 120; joyAt = r[s.HDJ] & 15; });
  hooks.on('mt_ddr', () => { after = r[s.HMY]; calls++; });
  function dodge(label, setup, expectDy) {
    m.loadState(st); calls = 0; after = 0; joyAt = 15;
    for (let f = 0; f < 90 && !(calls && joyAt !== 15); f++) { setup(); r[s.WTCNT] = 100; m.runFrame(); }
    setup = null;
    check(calls > 0 && (after - before) * expectDy > 0, `port hyperspace dodge: ${label}: HDJ ${joyAt.toString(2).padStart(4, '0')}, meteor Y ${before} -> ${after} (${expectDy > 0 ? 'down' : 'up'} expected)`);
  }
  dodge('joystick down', () => { m.mouse.present = false; m.joy2 = 2; }, +1);
  dodge('joystick up', () => { m.mouse.present = false; m.joy2 = 1; }, -1);
  dodge('mouse pulled back (cursor down), meteors up (#29)', () => m.moveMouse(0, -3), -1);
  dodge('mouse pushed forward (cursor up), meteors down (#29)', () => m.moveMouse(0, 3), +1);
  // Positioning ($9A95) in the jump: the destination's groups. Up / down is their depth (ENZ): with a joystick
  // down takes $40 off as the original; with a mouse pulled back it adds it (#29).
  hooks.on('HDODGE', () => {});
  function position(label, setup, expect) {
    m.loadState(st);
    r[s.HSCAN] = 3;
    let from = null, delta = 0;
    hooks.on('HJPOS', () => { r[s.ENZ] = 0; r[s.ENZ + 1] = 0x80; from = 0x8000; });
    hooks.on('HREAD', () => {});
    hooks.on('g_po5', () => { if (from !== null && !delta) delta = (r[s.ENZ] | r[s.ENZ + 1] << 8) - from; });
    for (let f = 0; f < 90 && !delta; f++) { setup(); r[s.WTCNT] = 100; r[s.HSCAN] = 3; m.runFrame(); }
    check(delta === expect, `port hyperspace positioning: ${label}: depth step ${delta} (${expect} expected)`);
  }
  position('joystick down', () => { m.mouse.present = false; m.joy2 = 2; }, -64);
  position('joystick up', () => { m.mouse.present = false; m.joy2 = 1; }, 64);
  position('mouse pulled back, swapped (#29)', () => { m.joy2 = 0; m.mouse.present = true; m.moveMouse(0, -3); }, 64);
  position('mouse pushed forward, swapped (#29)', () => { m.joy2 = 0; m.mouse.present = true; m.moveMouse(0, 3); }, -64);
  m.joy2 = 0; m.mouse.present = true;
  // The C64 patch (v11), the same: in the jump ($DA = 3) the mouse's up and down are swapped in $96.
  {
    const c = boot('c64game', 'trace'), o = c.m, R = o.ram;
    run(o, c.hooks, 300); run(o, c.hooks, 300, i => { o.mouse.left = i < 10 || (i >= 150 && i < 160); }); o.mouse.left = false; run(o, c.hooks, 200);
    for (let f = 0; f < 6; f++) { o.moveMouse(5, 0); o.runFrame(); }   // (the X pot starts at the patch's "no mouse" value)
    // the directions seen in $96 over some frames: bit 0 clear = up, bit 1 clear = down
    const seen = setup => { let up = 0, down = 0; for (let f = 0; f < 20; f++) { setup(); o.runFrame(); if (!(R[0x96] & 1)) up++; if (!(R[0x96] & 2)) down++; } o.joy2 = 0; for (let f = 0; f < 6; f++) o.runFrame(); return [up, down]; };
    run(o, c.hooks, 20, () => o.setKey(7, 5, true)); o.setKey(7, 5, false); run(o, c.hooks, 300);
    const mapped = seen(() => o.moveMouse(0, -3));
    check(R[0xDA] === 0 && mapped[1] > 10 && mapped[0] === 0, `c64: outside the jump a mouse pulled back stays DOWN (up/down frames ${mapped})`);
    o.dma = true;
    R[0xBA] = 1; R[0x2B13] = 9; R[0xDF] = R[0xDE] = 2; R[0x33C + 22] = R[0x378 + 22] = 3; o.cpu.pc = 0xFC9A;
    for (let f = 0; f < 600 && R[0xDA] !== 3; f++) o.runFrame();
    const jump = R[0xDA];
    const back = seen(() => o.moveMouse(0, -3)), fwd = seen(() => o.moveMouse(0, 3));
    check(jump === 3 && back[0] > 10 && back[1] === 0 && fwd[1] > 10 && fwd[0] === 0,
      `c64: in the jump the mouse is swapped (#29): pulled back up/down ${back}, pushed ${fwd}`);
    o.mouse.present = false;
    for (let f = 0; f < 6; f++) o.runFrame();
    const stick = seen(() => { o.joy2 = 2; });
    check(R[0xDA] === 3 && stick[1] > 10 && stick[0] === 0, `c64: in the jump a joystick down stays DOWN (up/down frames ${stick})`);
    for (let f = 0; f < 1500 && R[0xB8]; f++) o.runFrame();
    check(R[0xB8] === 0 && R[0xDA] === 0, `c64: the jump ends with the swap off ($DA ${R[0xDA]})`);
  }
};


