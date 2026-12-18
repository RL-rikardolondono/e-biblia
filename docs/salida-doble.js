/* SkyNet Genesis · Salir de la app solo con DOBLE toque de «atrás» (18 dic 2026)
   Igual en todas las apps. El primer «atrás» en la pantalla principal muestra
   «Toque atrás otra vez para salir»; solo un segundo «atrás» antes de 2,5 s cierra la app.
   Si la app ya usa el historial para cerrar ventanas o volver, eso sigue igual. */
(function () {
  if (window.__sgSalida) return; window.__sgSalida = 1;
  try {
    // Solo en la página de entrada: si se llegó desde otra página de la misma app, «atrás» vuelve a ella como siempre
    if (document.referrer && new URL(document.referrer).origin === location.origin) return;
  } catch (e) {}
  var H = history, MARCA = '__sgBase', GUARDA = '__sgGuarda', ESPERA = 2500;
  var conMarca = function (st, k) { var o = {}; if (st && typeof st === 'object') for (var p in st) o[p] = st[p]; o[k] = 1; return o; };
  var esBase = function () { return !!(H.state && H.state[MARCA]); };
  // Si la app reemplaza el estado de la entrada base, la marca se conserva
  var rep = H.replaceState.bind(H);
  H.replaceState = function (st, t, u) { return esBase() ? rep(conMarca(st, MARCA), t, u) : rep(st, t, u); };
  function avisar(txt) {
    var d = document.getElementById('sgSalidaAviso');
    if (!d) {
      d = document.createElement('div'); d.id = 'sgSalidaAviso'; d.setAttribute('role', 'status');
      d.style.cssText = 'position:fixed;left:50%;bottom:calc(96px + env(safe-area-inset-bottom));transform:translateX(-50%);z-index:2147483647;' +
        'background:rgba(20,24,33,.94);color:#fff;font:500 14px/1.3 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;padding:10px 18px;' +
        'border-radius:22px;box-shadow:0 6px 20px rgba(0,0,0,.35);pointer-events:none;opacity:0;transition:opacity .2s;max-width:86vw;text-align:center';
      (document.body || document.documentElement).appendChild(d);
    }
    d.textContent = txt; d.style.opacity = '1';
    clearTimeout(d._t); d._t = setTimeout(function () { d.style.opacity = '0'; }, ESPERA - 300);
  }
  var reponer = null;
  function ponerGuarda() { if (esBase()) H.pushState(conMarca(null, GUARDA), ''); }
  function iniciar() {
    if (!(H.state && (H.state[MARCA] || H.state[GUARDA]))) rep(conMarca(H.state, MARCA), '');
    ponerGuarda();
  }
  window.addEventListener('popstate', function () {
    if (!esBase()) return;            // la app está cerrando una ventana o volviendo: no se toca
    if (reponer) return;              // ya se avisó: el siguiente «atrás» cierra la app
    avisar('Toque «atrás» otra vez para salir');
    reponer = setTimeout(function () { reponer = null; ponerGuarda(); }, ESPERA);
  });
  // Al volver a la app (por ejemplo desde otra app del teléfono) se vuelve a proteger
  window.addEventListener('pageshow', function () { if (esBase() && !reponer) ponerGuarda(); });
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', iniciar); else iniciar();
})();
