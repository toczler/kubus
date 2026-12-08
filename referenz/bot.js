// Kubus – bot: finds an input sequence that completes a level (depth-first search over the real physics).
// Browser: window.Bot, Node: require('./bot.js'). Result: a list of true/false, one entry per
// decision; each decision holds for `takt` physics steps.
// This is the "perfect" bot (it knows the level). A learning bot (e.g. DQN) can use the same physics:
// Physik.schritt(L, s, gedrueckt) is the whole environment.
(function(root, factory){
  if(typeof module === 'object' && module.exports) module.exports = factory(require('./physik.js'));
  else root.Bot = factory(root.Physik);
})(this, function(P){
  'use strict';

  // takt: steps per decision (6 = 40 decisions per second). Larger = coarser, more "human".
  // halten: prefer keeping the current input over switching (fewer clicks, e.g. stairs with the key held).
  // done only counts as a cube with normal gravity (otherwise a portal was missed).
  function loesen(L, { takt = 6, maxKnoten = 400000, halten = false } = {}){
    const besucht = new Set();
    const pfad = [];
    const stapel = [{ s:P.start(L), tiefe:0, a:null }];
    let knoten = 0, weitest = 0;
    while(stapel.length){
      const n = stapel.pop();
      if(n.a !== null){ pfad.length = n.tiefe - 1; pfad.push(n.a); }
      if(n.s.fertig){
        if(n.s.grav === 1 && n.s.modus === 'wuerfel') return { ok:true, eingaben:pfad.slice(), takt, knoten };
        continue;
      }
      if(++knoten > maxKnoten) break;
      // try "don't press" (or "don't switch") first – it goes onto the stack last
      for(const a of halten ? [!n.s.vorher, n.s.vorher] : [true, false]){
        const c = P.kopie(n.s);
        for(let i = 0; i < takt && !c.tot && !c.fertig; i++) P.schritt(L, c, a);
        if(c.tot) continue;
        weitest = Math.max(weitest, c.x);
        const key = c.schritt + '|' + Math.round(c.y*32) + '|' + Math.round(c.vy*4) + '|' + c.grav + c.modus +
                    (c.puffer ? 1 : 0) + (c.vorher ? 1 : 0) + '|' + c.benutzt.length;
        if(besucht.has(key)) continue;
        besucht.add(key);
        stapel.push({ s:c, tiefe:n.tiefe + 1, a });
      }
    }
    return { ok:false, eingaben:null, takt, knoten, weitest: weitest / L.ende };
  }

  // playback: returns the input for physics step number `schritt`
  const eingabe = (loesung, schritt) => !!loesung.eingaben[Math.floor(schritt / loesung.takt)];

  return { loesen, eingabe };
});
