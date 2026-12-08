// Kubus – physics, shared by the browser (window.Physik), the bot (bot.js) and Node tools (require).
// Pure arithmetic without randomness or drawing, with a fixed step: same inputs -> same path.
// So a bot in the browser or in Node (e.g. for training) plays exactly the same game.
//
// Units: 1 block = 1. y points up, the floor is at y = 0, the ceiling at y = level.hoehe.
// Input per step: pressed (true/false). Holding = jump again and again (cube) or climb (ship).
(function(root, factory){
  if(typeof module === 'object' && module.exports) module.exports = factory();
  else root.Physik = factory();
})(this, function(){
  'use strict';

  const DT        = 1/240;   // fixed step (s)
  const TEMPO     = 10.4;    // blocks per second to the right
  const G         = 97.6;    // cube gravity (blocks/s²)
  const SPRUNG    = 20.5;    // jump: just over 2 blocks high, just over 4 blocks far
  const PAD       = 27.6;    // yellow jump pad: almost 4 blocks high
  const MAX_FALL  = 26;
  const SCHIFF_HOCH = 46, SCHIFF_RUNTER = 40, SCHIFF_MAX = 9.5;
  const KANTE     = 0.35;    // how deep you may sink into a block edge and still be placed on top
  const INNEN     = 0.3;     // inner box (margin per side): only it dies on blocks
  const GROESSE   = { wuerfel:{ b:1, h:1 }, schiff:{ b:1, h:0.7 } };

  // hazards (spikes) as small rectangles relative to the cell: [x0, x1, y0, y1]
  const GEFAHR = {
    '^': [0.4, 0.6, 0, 0.45],     // spike pointing up
    'v': [0.4, 0.6, 0.55, 1],     // spike pointing down (hanging)
    '.': [0.38, 0.62, 0, 0.22],   // small spike
    "'": [0.38, 0.62, 0.78, 1],   // small hanging spike
  };
  const FESTE = '#';

  // ===== build a level from text rows =====
  // def.teile: list of sections, each section = rows from top to bottom (bottom-aligned).
  // Characters: '#' block, '^' 'v' spike, '.' "'" small spike, 'p' jump pad ('P' on the ceiling),
  //             'o' jump ring, 'G' flip gravity, 'N' normal gravity, 'S' ship, 'C' cube.
  const ANLAUF = 14, AUSLAUF = 14;
  // A part is a row, a list of rows or a section { name, zeilen, gang }.
  // gang: the section fills the full height (top row = ceiling, bottom row = floor, e.g. ship or gravity).
  // If the level is taller, empty rows are inserted in the middle.
  function bauen(def){
    const teile = def.teile.map(t => typeof t === 'string' ? { zeilen:[t] } : Array.isArray(t) ? { zeilen:t } : t);
    // without a height the ceiling is far up (cube levels); ship and gravity need a fixed height
    let hoehe = 0;
    for(const t of teile) hoehe = Math.max(hoehe, t.zeilen.length);
    hoehe = def.hoehe ? Math.max(def.hoehe, hoehe) : hoehe + 8;
    const spalten = [];   // spalten[x] = characters from bottom to top
    const leer = () => ' '.repeat(hoehe);
    for(let i = 0; i < ANLAUF; i++) spalten.push(leer());
    const abschnitte = [];
    for(const t of teile){
      let zeilen = t.zeilen;
      if(t.gang && zeilen.length < hoehe){
        // find an empty row as close to the middle as possible and repeat it
        const mitte = Math.floor(zeilen.length/2);
        const reihe = [...zeilen.keys()].filter(i => !zeilen[i].trim()).sort((a, b) => Math.abs(a - mitte) - Math.abs(b - mitte))[0];
        if(reihe === undefined) throw new Error('Abschnitt ' + t.name + ': keine leere Zeile zum Strecken');
        zeilen = [...zeilen.slice(0, reihe), ...Array(hoehe - zeilen.length).fill(''), ...zeilen.slice(reihe)];
      }
      const breite = Math.max(...zeilen.map(z => z.length));
      abschnitte.push({ name:t.name || '', x0:spalten.length, x1:spalten.length + breite });
      for(let x = 0; x < breite; x++){
        let s = '';
        for(let y = 0; y < hoehe; y++){
          const zeile = zeilen[zeilen.length - 1 - y];
          s += (zeile && zeile[x]) || ' ';
        }
        spalten.push(s);
      }
    }
    const ende = spalten.length;
    for(let i = 0; i < AUSLAUF; i++) spalten.push(leer());
    const L = { id:def.id, name:def.name, def, hoehe, breite:spalten.length, ende, spalten, abschnitte, objekte:[] };
    // numbered objects (for "already used")
    for(let x = 0; x < spalten.length; x++) for(let y = 0; y < hoehe; y++){
      const c = spalten[x][y];
      if('pPoGNSC'.includes(c)) L.objekte.push({ n:L.objekte.length, c, x, y });
    }
    L.objektIn = new Map(L.objekte.map(o => [o.x + ',' + o.y, o]));
    L.fassung = fassung(L);
    return L;
  }
  // fingerprint of the geometry (FNV-1a, 8 hex characters): if a level changes, old leaderboard entries
  // no longer count (the server compares it with api/level.json).
  function fassung(L){
    let h = 0x811c9dc5;
    const text = L.hoehe + ':' + L.spalten.join('|');
    for(let i = 0; i < text.length; i++){ h ^= text.charCodeAt(i); h = Math.imul(h, 0x01000193) >>> 0; }
    return h.toString(16).padStart(8, '0');
  }
  const zelle = (L, x, y) => (x < 0 || x >= L.breite || y < 0 || y >= L.hoehe) ? ' ' : L.spalten[x][y];

  // ===== state =====
  function start(L){
    return { x:0, y:0, vy:0, grav:1, modus:'wuerfel', amBoden:true, vorher:false, puffer:false,
             tot:false, fertig:false, schritt:0, spruenge:0, benutzt:[] };
  }
  const kopie = s => Object.assign({}, s, { benutzt:s.benutzt.slice() });
  const fortschritt = (L, s) => Math.max(0, Math.min(1, s.x / L.ende));
  const kasten = s => { const g = GROESSE[s.modus]; return { x0:s.x, x1:s.x + g.b, y0:s.y, y1:s.y + g.h }; };
  const ueberlapp = (a, x0, x1, y0, y1) => a.x0 < x1 && a.x1 > x0 && a.y0 < y1 && a.y1 > y0;

  // ===== one step =====
  function schritt(L, s, gedrueckt){
    if(s.tot || s.fertig) return s;
    if(gedrueckt && !s.vorher) s.puffer = true;   // new click: may trigger a ring
    if(!gedrueckt) s.puffer = false;
    s.vorher = gedrueckt;
    const gr = s.grav;

    if(s.modus === 'wuerfel'){
      if(s.amBoden && gedrueckt){ s.vy = SPRUNG*gr; s.amBoden = false; s.puffer = false; s.spruenge++; }
      s.vy -= G*gr*DT;
      if(s.vy*gr < -MAX_FALL) s.vy = -MAX_FALL*gr;
    } else {
      s.vy += (gedrueckt ? SCHIFF_HOCH : -SCHIFF_RUNTER)*gr*DT;
      if(s.vy >  SCHIFF_MAX) s.vy =  SCHIFF_MAX;
      if(s.vy < -SCHIFF_MAX) s.vy = -SCHIFF_MAX;
    }
    s.x += TEMPO*DT;
    s.y += s.vy*DT;
    s.amBoden = false;
    s.schritt++;

    bloecke(L, s);
    if(!s.tot) gefahren(L, s);
    if(!s.tot) objekte(L, s);
    if(!s.tot && s.x >= L.ende) s.fertig = true;
    return s;
  }

  // landing: "down" is always the direction of gravity
  function aufsetzen(s, h, oben, unten){
    if(s.grav > 0) s.y = oben; else s.y = unten - h;
    s.vy = 0; s.amBoden = true;
  }
  function anstossen(s, h, oben, unten){
    if(s.grav > 0) s.y = unten - h; else s.y = oben;
    s.vy = 0;
  }

  function bloecke(L, s){
    const h = GROESSE[s.modus].h, gr = s.grav, schiff = s.modus === 'schiff';
    // floor and ceiling of the world: always solid, never deadly
    if(s.y < 0){ if(gr > 0) aufsetzen(s, h, 0, 0); else { s.y = 0; if(s.vy < 0) s.vy = 0; } }
    if(s.y + h > L.hoehe){ if(gr < 0) aufsetzen(s, h, L.hoehe, L.hoehe); else { s.y = L.hoehe - h; if(s.vy > 0) s.vy = 0; } }

    // pass 1: land on blocks (or, as a ship, bump the top)
    let k = kasten(s);
    for(let x = Math.floor(k.x0); x < k.x1; x++) for(let y = Math.floor(k.y0); y < k.y1; y++){
      if(zelle(L, x, y) !== FESTE || !ueberlapp(k, x, x + 1, y, y + 1)) continue;
      const fuss = gr > 0 ? (y + 1) - k.y0 : k.y1 - y;   // how deep the feet are inside the block
      const kopf = gr > 0 ? k.y1 - y : (y + 1) - k.y0;
      const steigt = s.vy*gr > 0;
      if(!steigt && fuss <= KANTE){ aufsetzen(s, h, y + 1, y); k = kasten(s); }
      else if(schiff && steigt && kopf <= KANTE){ anstossen(s, h, y + 1, y); k = kasten(s); }
    }
    // pass 2: is the inner box inside a block? -> dead
    const i0 = k.x0 + INNEN, i1 = k.x1 - INNEN, j0 = k.y0 + INNEN*h, j1 = k.y1 - INNEN*h;
    for(let x = Math.floor(i0); x < i1; x++) for(let y = Math.floor(j0); y < j1; y++){
      if(zelle(L, x, y) === FESTE){ s.tot = true; return; }
    }
  }

  function gefahren(L, s){
    const k = kasten(s);
    for(let x = Math.floor(k.x0); x < k.x1; x++) for(let y = Math.floor(k.y0); y < k.y1; y++){
      const r = GEFAHR[zelle(L, x, y)];
      if(r && ueberlapp(k, x + r[0], x + r[1], y + r[2], y + r[3])){ s.tot = true; return; }
    }
  }

  function objekte(L, s){
    const k = kasten(s);
    for(let x = Math.floor(k.x0) - 1; x <= Math.floor(k.x1); x++) for(let y = Math.floor(k.y0) - 2; y <= Math.floor(k.y1) + 1; y++){
      const o = L.objektIn.get(x + ',' + y);
      if(!o || s.benutzt.includes(o.n)) continue;
      const c = o.c;
      if(c === 'p' || c === 'P'){
        // pad sits at the bottom of the cell (P: at the top of the cell)
        const y0 = c === 'p' ? y : y + 0.75, y1 = c === 'p' ? y + 0.25 : y + 1;
        if(!ueberlapp(k, x, x + 1, y0, y1)) continue;
        s.vy = PAD*(c === 'p' ? 1 : -1); s.amBoden = false; s.benutzt.push(o.n);
      } else if(c === 'o'){
        // ring: distance box–centre < radius, and a fresh click is pending
        const dx = Math.max(k.x0 - (x + 0.5), 0, (x + 0.5) - k.x1), dy = Math.max(k.y0 - (y + 0.5), 0, (y + 0.5) - k.y1);
        if(dx*dx + dy*dy > 0.6*0.6 || !s.puffer) continue;
        s.vy = SPRUNG*s.grav; s.amBoden = false; s.puffer = false; s.spruenge++; s.benutzt.push(o.n);
      } else {
        // portals: narrow strip, 3 blocks high
        if(!ueberlapp(k, x + 0.3, x + 0.7, y - 1, y + 2)) continue;
        s.benutzt.push(o.n);
        if(c === 'G' && s.grav > 0){ s.grav = -1; s.vy *= 0.5; s.amBoden = false; }
        if(c === 'N' && s.grav < 0){ s.grav =  1; s.vy *= 0.5; s.amBoden = false; }
        if(c === 'S' && s.modus !== 'schiff'){ s.modus = 'schiff'; s.vy *= 0.5; s.amBoden = false; }
        if(c === 'C' && s.modus !== 'wuerfel'){ s.modus = 'wuerfel'; s.vy *= 0.5; }
      }
    }
  }

  return { DT, TEMPO, G, SPRUNG, PAD, GROESSE, GEFAHR, FESTE, ANLAUF, INNEN, KANTE,
           bauen, zelle, start, kopie, schritt, fortschritt, kasten };
});
