// Generates the Godot test data from the JS reference physics (referenz/):
//   godot/daten/level.json      – all levels, fully built
//   godot/daten/bot.json        – the bot's solution per level (demo mode, saves computing it in GDScript)
//   godot/testdaten/faelle.json – runs (bot + random) with the end state the JS physics produces
// Usage: node werkzeuge/golden_export.js
'use strict';
const fs = require('fs'), path = require('path');
const P = require('../referenz/physik.js'), Bot = require('../referenz/bot.js');
const { LEVEL } = require('../referenz/level.js');

const ziel = path.join(__dirname, '../godot/testdaten');
let saat = 7;
const zufall = () => { saat = (saat*1103515245 + 12345) % 2147483648; return saat/2147483648; };

const levelAus = {}, botAus = {}, faelle = [];
for(const def of LEVEL){
  const L = P.bauen(def);
  levelAus[def.id] = { name:def.name, stufe:def.stufe, farbe:def.farbe, bpm:def.bpm, ton:def.ton, decke:!!def.hoehe,
    fassung:L.fassung, hoehe:L.hoehe, breite:L.breite, ende:L.ende, spalten:L.spalten };
  const folgen = [];
  const bot = Bot.loesen(L, { takt:6 });
  if(bot.ok) botAus[def.id] = { takt:bot.takt, eingaben:bot.eingaben.map(e => e ? 1 : 0) };
  for(const halten of [false, true]){
    const r = Bot.loesen(L, { takt:6, halten });
    if(!r.ok) continue;
    const w = []; let d = false;
    for(let t = 0; t < r.eingaben.length*r.takt; t++){ const e = Bot.eingabe(r, t); if(e !== d){ w.push(t); d = e; } }
    folgen.push(w);
  }
  for(let i = 0; i < 20; i++){
    const w = []; let t = 0;
    while(t < 20000){ t += 1 + Math.floor(zufall()*120); w.push(t); }
    folgen.push(w);
  }
  for(const w of folgen){
    const s = P.start(L); let d = false, i = 0;
    while(!s.tot && !s.fertig && s.schritt < 30000){
      while(i < w.length && w[i] <= s.schritt){ d = !d; i++; }
      P.schritt(L, s, d);
    }
    const prozent = s.fertig ? 100 : Math.floor(P.fortschritt(L, s)*100);
    faelle.push({ level:def.id, wechsel:w, erwartet:{ x:s.x, y:s.y, vy:s.vy, schritt:s.schritt, tot:s.tot, fertig:s.fertig, prozent } });
  }
}
fs.mkdirSync(path.join(ziel, '../daten'), { recursive:true });
fs.writeFileSync(path.join(ziel, '../daten/level.json'), JSON.stringify(levelAus));
fs.writeFileSync(path.join(ziel, '../daten/bot.json'), JSON.stringify(botAus));
fs.writeFileSync(path.join(ziel, 'faelle.json'), JSON.stringify(faelle));
console.log(`${Object.keys(levelAus).length} Level, ${faelle.length} Läufe (${faelle.filter(f => f.erwartet.fertig).length} geschafft)`);
