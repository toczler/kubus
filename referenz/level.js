// Kubus – levels, built from named sections (ABSCHNITTE). A section is a list of text rows
// (top to bottom, bottom-aligned; the lowest row lies on the floor). physik.js adds the run-up and run-out.
// Every section starts and ends as a cube with normal gravity, except with schiff:true
// (a ship section, placed between 's_rein' and 's_raus').
//   #  block              ^  spike            v  hanging spike
//   .  small spike        '  small hanging spike
//   p  jump pad (floor)   P  jump pad (ceiling, for flipped gravity)
//   o  jump ring (click in the air)
//   G  flip gravity    N  normal gravity    S  ship    C  cube
// gang:true = the section fills the full level height (top row = ceiling); it is stretched in the middle if needed.
// Changed? Run `node werkzeuge/golden_export.js`, then the Godot tests (see README).
(function(root, factory){
  if(typeof module === 'object' && module.exports) module.exports = factory();
  else root.Level = factory();
})(this, function(){
  'use strict';

  // build a ship channel of height 9: per piece [length, free from y, free to y], block elsewhere; floor is always block
  function kanal(stuecke){
    const zeilen = Array(9).fill('');
    for(const [n, unten, oben] of stuecke) for(let i = 0; i < n; i++)
      for(let r = 0; r < 9; r++){ const y = 8 - r; zeilen[r] += y >= unten && y < oben ? ' ' : '#'; }
    return zeilen;
  }

  const A = {
    // ===== easy (cube) =====
    e_start:  { zeilen:['      ^         ^          ^^           ^         '] },
    e_treppe: { zeilen:[
      '                     ###                 ',
      '               ##    ###                 ',
      '       #       ##    ###      ^          ',
    ] },
    e_einzeln: { zeilen:['     ^        .      ^^        ^         .  .   '] },
    e_saeulen: { zeilen:[
      '          #       #        #           ',
      '     #  ^ #  ^    #  ^^    #    ^      ',
    ] },
    e_plattform: { zeilen:[
      '                ^           ^                ',
      '    ####################################     ',
      '    #                                  #  ^  ',
    ] },
    e_reihe:  { zeilen:['    ^^      ^       ^^       ^^^        '] },
    e_bloecke: { zeilen:[
      '                  #           ##                 ',
      '        #    ^    #     ^     ##     ^   #       ',
    ] },
    e_abwaerts: { zeilen:[
      '          ###                         ',
      '       ######                         ',
      '    #########     ^      ^            ',
    ] },
    e_luecken: { zeilen:[
      '   #####   #####   #####       ',
      '   #####^^^#####^^^#####   ^   ',
    ] },
    e_klein:  { zeilen:['   .      ..      .      ...       .   ^     .    '] },

    // ===== medium (cube, pads, rings) =====
    m_pad:    { zeilen:['      ^      ^^       p^^^^          '] },
    m_ring:   { zeilen:[
      '            o                      ',
      '                                   ',
      '          ^^^^^^                   ',
    ] },
    m_saeulen: { zeilen:[
      '            ##    ##    ##    ##        ',
      '     p      ##.^^.##.^^.##.^^.##   ^    ',
    ] },
    m_ringkette: { zeilen:[
      '            o    o    o                ',
      '                                       ',
      '     ^^    ^^^^^^^^^^^^^^              ',
    ] },
    m_stufen: { zeilen:[
      '                   ###    ###    ###         ',
      '             ###   ###    ###    ###         ',
      '   ^       p^###^^^###^^^^###^^^^###   ^^    ',
    ] },
    m_mix:    { zeilen:['    .^.      ^^      p^^^^       ^         '] },
    m_padturm: { zeilen:[
      '          ###          ',
      '          ###          ',
      '      p   ###    ^^    ',
    ] },
    m_ringhoch: { zeilen:[
      '        o   ###        ',
      '            ###        ',
      '      ^^^^^^###   ^    ',
    ] },
    m_hohepfad: { zeilen:[
      '            ^          ^^^       ^          ',
      '     ###############################        ',
      '     #                             #  ^^    ',
    ] },
    m_dreier: { zeilen:['   ^^^      ^^^     ^^^       ^^     ^^^       '] },

    // ===== gravity (gang: top row hangs from the ceiling) =====
    g_eins: { gang:true, zeilen:[
      '                     vvv      v     vv                         ',
      '                                                N               ',
      '                                                                ',
      '                                                                ',
      '                                                                ',
      '        G                                                       ',
      '    ^                                                    ^^     ',
    ] },
    g_zwei: { gang:true, zeilen:[
      '                 v  v     vvv                   ',
      '                                  N              ',
      '                                                 ',
      '                                                 ',
      '                                                 ',
      '       G                                         ',
      '   ^^              ^       ^               ^     ',
    ] },
    g_drei: { gang:true, zeilen:[
      '          ######          ######                  ',
      '               N               N                  ',
      '                                                  ',
      '                                                  ',
      '                                                  ',
      '                                                  ',
      '                                                  ',
      '      G                G                          ',
      '   ^     ######          ######        ^^         ',
    ] },
    g_vier: { gang:true, zeilen:[
      '                vvv       vvv                                    ',
      '                                  N                              ',
      '                                                                 ',
      '                                                                 ',
      '                                                                 ',
      '                                                                 ',
      '      G                                                          ',
      '  ^                     ^                 ^^^                    ',
    ] },
    g_wechsel: { gang:true, zeilen:[
      '              vv           vvv                vv          ',
      '                    N                               N      ',
      '                                                           ',
      '                                                           ',
      '                                                           ',
      '                                                           ',
      '                                                           ',
      '    G                               G                      ',
      '                          ^^                 ^       ^^    ',
    ] },
    g_bloecke: { gang:true, zeilen:[
      '            ###        vvv       ###          ',
      '            ###                  ###   N      ',
      '                                              ',
      '                                              ',
      '                                              ',
      '                                              ',
      '                                              ',
      '     G                                        ',
      '                                          ^   ',
    ] },

    // ===== ship =====
    s_rein: { gang:true, zeilen:[
      '              ',
      '              ',
      '              ',
      '              ',
      '              ',
      '              ',
      '              ',
      '              ',
      '     ^     S  ',
    ] },
    s_raus: { gang:true, zeilen:[
      '##############  ',
      '   #######      ',
      '   #######      ',
      '                ',
      '         C      ',
      '                ',
      '   #######      ',
      '   #######      ',
      '^^^#######      ',
    ] },
    s_gang1: { gang:true, schiff:true, zeilen:[
      '###################################################################################',
      'vvvv       vvvvv               vvv          ######        vvvv            #####    ',
      '                               ###          ######                        #####    ',
      '                                            ######                        #####    ',
      '                                                                                   ',
      '                     ###                                ^^^^                       ',
      '                     ###            ###                 ####       ^^^             ',
      '                     ###            ###                 ####       ###             ',
      '^^^^^^^^^^^^^^^^^^^^^###^^^^^^^^^^^^###^^^^^^^^^^^^^^^^^####^^^^^^^###^^^^^^^^^^^^^',
    ] },
    s_gang2: { gang:true, schiff:true, zeilen:[
      '##########################################',
      '        ####          #####              ',
      '        vvvv          #####              ',
      '                      #####              ',
      '                                         ',
      '                                         ',
      '   ###                         ####      ',
      '   ###        ###              ####      ',
      '^^^###^^^^^^^^###^^^^^^^^^^^^^^####^^^   ',
    ] },
    s_tunnel: { gang:true, schiff:true, zeilen:[
      '##############################################',
      '######          ######             ##########',
      '######          ######             ##########',
      '                ######                       ',
      '                                             ',
      '         ####                  ####          ',
      '         ####                  ####      ####',
      '         ####                  ####      ####',
      '^^^^^^^^^####^^^^^^^^^^^^^^^^^^####^^^^^^####',
    ] },
    s_schlange: { gang:true, schiff:true, zeilen:[
      '##################################################',
      '#####       ######       ######       ######      ',
      '#####       ######       ######       ######      ',
      '#####                                             ',
      '                                                  ',
      '                                                  ',
      '        ######       ######       ######       ###',
      '        ######       ######       ######       ###',
      '^^^^^^^^######^^^^^^^######^^^^^^^######^^^^^^^###',
    ] },
    s_nadeln: { gang:true, schiff:true, zeilen:[
      '##############################################',
      '      #          #       #            #      ',
      '      #          #       #            #      ',
      '      v          v       v            v      ',
      '                                             ',
      '            #         #          #           ',
      '            #         ^          ^           ',
      '            ^                                ',
      '^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^',
    ] },
    // narrow channel: 2–3 free blocks, changing height (list: length, free from y, free to y)
    s_eng: { gang:true, schiff:true, zeilen:kanal([
      [4, 1, 8], [8, 1, 4], [4, 1, 6], [8, 3, 6], [4, 3, 8], [8, 5, 8], [4, 2, 8], [8, 2, 5], [4, 1, 5], [8, 1, 3], [4, 1, 8],
    ]) },
    s_alt: { gang:true, zeilen:[
      '########################################################      ',
      '              ####             ###          ##  ####           ',
      '              vvvv             vvv          ##  ####           ',
      '                                                ####           ',
      '                                                               ',
      '                                                    C          ',
      '                                                               ',
      '        ##                ##          ###     ####             ',
      '   S    ##       ###      ##          ###     ####             ',
    ] },

    // ===== hard (cube) =====
    h_start:  { zeilen:['     ^^^     ^^^      ^  ^^   ^^^    '] },
    h_stufen: { zeilen:[
      '                     ###              ',
      '               ###   ###              ',
      '         ###   ###   ###              ',
      '         ###^^^###^^^###^^^^^    ^^   ',
    ] },
    h_ringkette: { zeilen:[
      '           o    o    o   o                  ',
      '                                                     ',
      '   .     ^^^^^^^^^^^^^^^^^^^^        ',
    ] },
    h_saeulen: { zeilen:[
      '   #    #    #    #          ',
      '   #^^^^#^^^^#^^^^#   ^^^    ',
    ] },
    h_ende:   { zeilen:['     ^^^      ^^      .^.      ^^^       '] },
    h_treppauf: { zeilen:[
      '                        ##        ',
      '                    ##  ##        ',
      '                ##  ##  ##        ',
      '            ##  ##  ##  ##        ',
      '        ##  ##  ##  ##  ##  ^^^   ',
      '    ##^^##^^##^^##^^##^^##^^^^^   ',
    ] },
  };

  // level = sequence of sections
  const lv = (def, namen) => Object.assign(def, { teile:namen.map(n => {
    if(!A[n]) throw new Error('Unbekannter Abschnitt: ' + n);
    return Object.assign({ name:n }, A[n]);
  }) });

  const LEVEL = [
    lv({ id:'erste-schritte', name:'Erste Schritte', stufe:1, farbe:'#2f6bff', bpm:128, ton:45 }, [
      'e_start', 'e_treppe', 'e_klein', 'e_einzeln', 'e_bloecke', 'e_saeulen', 'e_abwaerts', 'e_reihe',
      'e_plattform', 'e_luecken', 'e_einzeln', 'e_treppe', 'e_bloecke', 'e_klein', 'e_reihe', 'e_saeulen',
    ]),
    lv({ id:'sprungbrett', name:'Sprungbrett', stufe:2, farbe:'#16b06a', bpm:136, ton:43 }, [
      'e_start', 'm_pad', 'm_ring', 'e_treppe', 'm_saeulen', 'm_padturm', 'm_ringkette', 'e_luecken',
      'm_stufen', 'm_hohepfad', 'm_ringhoch', 'e_bloecke', 'm_mix', 'm_padturm', 'm_ring', 'e_reihe',
    ]),
    lv({ id:'kopfueber', name:'Kopfüber', stufe:3, farbe:'#a43cff', bpm:140, ton:41, hoehe:9 }, [
      'e_reihe', 'g_eins', 'm_pad', 'g_zwei', 'm_ring', 'g_bloecke', 'm_stufen', 'g_drei', 'e_luecken',
      'g_wechsel', 'e_reihe', 'g_vier', 'm_mix',
    ]),
    lv({ id:'duesenflug', name:'Düsenflug', stufe:4, farbe:'#ff4f9a', bpm:150, ton:40, hoehe:9 }, [
      'e_start', 's_rein', 's_gang1', 's_tunnel', 's_raus', 'm_dreier', 'm_ringkette',
      's_rein', 's_schlange', 's_eng', 's_nadeln', 's_raus', 'm_padturm', 'e_luecken', 's_alt', 'm_mix',
    ]),
    lv({ id:'unmoeglich', name:'Unmöglich', stufe:5, farbe:'#ff6a1f', bpm:160, ton:38, hoehe:9 }, [
      'h_start', 'h_stufen', 'h_ringkette', 'g_vier', 'h_saeulen', 's_alt', 'h_treppauf', 'g_wechsel',
      'm_dreier', 's_rein', 's_nadeln', 's_schlange', 's_raus', 'h_saeulen', 'g_drei', 'h_ende',
    ]),
  ];

  return { LEVEL, ABSCHNITTE:A };
});
