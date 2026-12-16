/* Gjett året: spiller Apples 30-sekunders smakebit av ett spor. Brukes av TV-en, av verten på nett og av dem som er med over nett.
   mvSmakebit(spor, nr, feil): kalles hver gang rommet er nytt. Når `nr` øker, spilles sporet fra start;
   nytt spor eller ingen spor stopper lyden. Lydadressen hentes fersk fra Apple hver gang.
   Telefoner slipper ikke ut lyd som starter uten et trykk. Den som er med over nett, har derfor en avspiller som ble låst
   opp da de trykket (window.mvLydEl, se rom.js). Sangen spilles i den, og mvSmakebitIgjen() spiller den siste sangen på nytt
   rett i et trykk. */
(function () {
  var lyd = null, sist = null, sisteUrl = '';
  function stopp() { if (lyd) { try { lyd.pause(); } catch (e) {} lyd = null; } }
  function spill(u, feil) {
    var el = window.mvLydEl;
    if (el) { el.src = u; try { el.currentTime = 0; } catch (e) {} lyd = el; }
    else lyd = new Audio(u);
    var p = lyd.play(); if (p && p.catch) p.catch(function () { if (feil) feil('sperret'); });
  }
  window.mvSmakebitIgjen = function () { if (sisteUrl) spill(sisteUrl); };
  window.mvSmakebit = function (spor, nr, feil) {
    var naa = spor ? spor + ':' + (nr || 0) : '';
    // Første blikk på rommet: ikke start midt i en sang som allerede er spilt
    if (sist === null) { sist = naa; return; }
    if (naa === sist) return;
    sist = naa;
    stopp();
    if (!spor || !nr) return;
    // Apple svarer ikke nettlesere direkte (ingen CORS), så adressen hentes via vår egen server (src/pages/api/smakebit.ts)
    // Over nett får du ikke sporet (fasiten kunne slås opp): «r:KODE:…» ber serveren om sangen som spilles i rommet nå
    var rom = typeof spor === 'string' && spor.indexOf('r:') === 0 ? spor.split(':')[1] : '';
    // Ett nytt forsøk etter et lite øyeblikk før vi gir opp (da hopper verten til en annen sang)
    (function hent(forsok) {
      fetch(rom ? '/api/smakebit?rom=' + encodeURIComponent(rom) : '/api/smakebit?id=' + encodeURIComponent(spor), { headers: rom ? window.mvSmakebitHoder || {} : {} }).then(function (r) { return r.json(); }).then(function (j) {
        if (naa !== sist) return;
        var u = j && j.url;
        if (!u) throw new Error('ingen smakebit');
        sisteUrl = u;
        spill(u, feil);
      }).catch(function () {
        if (naa !== sist) return;
        if (!forsok) setTimeout(function () { if (naa === sist) hent(1); }, 1500);
        else if (feil) feil('mangler');
      });
    })(0);
  };
})();
