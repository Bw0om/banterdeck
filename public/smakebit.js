/* Gjett året: spiller Apples 30-sekunders smakebit av ett spor. Brukes av TV-en og av verten på nett.
   mvSmakebit(spor, nr, feil): kalles hver gang rommet er nytt. Når `nr` øker, spilles sporet fra start;
   nytt spor eller ingen spor stopper lyden. Lydadressen hentes fersk fra Apple hver gang. */
(function () {
  var lyd = null, sist = null;
  function stopp() { if (lyd) { try { lyd.pause(); } catch (e) {} lyd = null; } }
  window.mvSmakebit = function (spor, nr, feil) {
    var naa = spor ? spor + ':' + (nr || 0) : '';
    // Første blikk på rommet: ikke start midt i en sang som allerede er spilt
    if (sist === null) { sist = naa; return; }
    if (naa === sist) return;
    sist = naa;
    stopp();
    if (!spor || !nr) return;
    fetch('https://itunes.apple.com/lookup?country=NO&id=' + encodeURIComponent(spor)).then(function (r) { return r.json(); }).then(function (j) {
      if (naa !== sist) return;
      var u = j && j.results && j.results[0] && j.results[0].previewUrl;
      if (!u) throw new Error('ingen smakebit');
      lyd = new Audio(u);
      var p = lyd.play(); if (p && p.catch) p.catch(function () { if (feil) feil('sperret'); });
    }).catch(function () { if (naa === sist && feil) feil('mangler'); });
  };
})();
