/* Gjett året: spiller Apples 30-sekunders smakebit av ett spor. Brukes av TV-en, av verten på nett og av dem som er med over nett.
   mvSmakebit(spor, nr, feil): kalles hver gang rommet er nytt. Når `nr` øker, spilles sporet fra start;
   nytt spor eller ingen spor stopper lyden. Lydadressen slås opp én gang per sang.
   mvSmakebitKlar(spor, nr, neste): henter en sang før den skal spilles (den som venter på «Spill sangen», eller den neste
   i bingo og Seks minutter), så den starter uten pause.
   Telefoner slipper ikke ut lyd som starter uten et trykk. Den som er med over nett, har derfor en avspiller som ble låst
   opp da de trykket (window.mvLydEl, se rom.js). Sangen spilles i den, og mvSmakebitIgjen() spiller den siste sangen på nytt
   rett i et trykk. */
(function () {
  var lyd = null, sist = null, sisteUrl = '', lofter = {}, varm = null;
  function stopp() { if (lyd) { try { lyd.pause(); } catch (e) {} lyd = null; } }
  function spill(u, feil) {
    var el = window.mvLydEl;
    if (el) { el.src = u; try { el.currentTime = 0; } catch (e) {} lyd = el; }
    else if (varm && varm.u === u) { lyd = varm.el; try { lyd.currentTime = 0; } catch (e) {} }
    else lyd = new Audio(u);
    var p = lyd.play(); if (p && p.catch) p.catch(function () { if (feil) feil('sperret'); });
  }
  /* Lydadressen til én sang: ett oppslag per sang, delt mellom forhåndshenting og avspilling.
     Apple svarer ikke nettlesere direkte (ingen CORS), så adressen hentes via vår egen server (src/pages/api/smakebit.ts).
     Over nett får du ikke sporet (fasiten kunne slås opp): «r:KODE:…» ber serveren om sangen i rommet. Med `nr` svarer
     serveren bare hvis det fortsatt er den sangen vi tror (rommet kan ha gått videre mens vi spurte). */
  function adresse(spor, nr, neste) {
    var n = String(spor);
    if (!lofter[n]) {
      var rom = n.indexOf('r:') === 0 ? n.split(':')[1] : '';
      var sti = rom ? '/api/smakebit?rom=' + encodeURIComponent(rom) + (nr ? '&nr=' + nr : '') + (neste ? '&neste=1' : '') : '/api/smakebit?id=' + encodeURIComponent(n);
      lofter[n] = fetch(sti, { headers: rom ? window.mvSmakebitHoder || {} : {} }).then(function (r) { return r.json(); }).then(function (j) {
        if (!j || !j.url) throw new Error('ingen smakebit');
        return j.url;
      });
      lofter[n].catch(function () { delete lofter[n]; });
    }
    return lofter[n];
  }
  var forsokt = {};
  window.mvSmakebitKlar = function (spor, nr, neste) {
    var n = String(spor || '');
    if (!n || forsokt[n]) return;
    forsokt[n] = 1;
    adresse(spor, nr, neste).then(function (u) {
      // Spilles den alt, trengs ingen ekstra avspiller
      if (u === sisteUrl && lyd) return;
      var a = new Audio(); a.preload = 'auto'; a.src = u; varm = { u: u, el: a };
    }).catch(function () {});
  };
  window.mvSmakebitIgjen = function () { if (sisteUrl) spill(sisteUrl); };
  window.mvSmakebit = function (spor, nr, feil) {
    var naa = spor ? spor + ':' + (nr || 0) : '';
    // Første blikk på rommet: ikke start midt i en sang som allerede er spilt
    if (sist === null) { sist = naa; return; }
    if (naa === sist) return;
    sist = naa;
    stopp();
    if (!spor || !nr) return;
    // Ett nytt forsøk etter et lite øyeblikk før vi gir opp (da hopper verten til en annen sang)
    (function hent(forsok) {
      adresse(spor).then(function (u) {
        if (naa !== sist) return;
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
