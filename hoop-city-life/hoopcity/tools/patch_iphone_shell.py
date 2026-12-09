"""Patch only the experimental exported HTML, never the Android/Windows app."""
from pathlib import Path
import sys

page = Path(sys.argv[1])
text = page.read_text()
marker = '<script src="index.js"></script>'
assert marker in text
bootstrap = '''<style>
#iphone-recovery {display:none;position:fixed;inset:0;z-index:10000;background:#111621;color:#fff;align-items:center;justify-content:center;font:17px/1.5 system-ui,sans-serif;padding:24px;text-align:center}
#iphone-recovery div {max-width:520px} #iphone-recovery button {border:0;border-radius:12px;background:#ef832c;color:#10141e;font-weight:700;padding:15px 24px;font-size:17px}
</style>
<div id="iphone-recovery" role="alert"><div><h2>La grafica si è interrotta</h2><p>Apri la prova direttamente in Safari, chiudi le altre schede e riprova. I salvataggi non vengono cancellati.</p><button type="button" onclick="location.reload()">Riprova</button> <button type="button" onclick="location.search='?quality=light'">Prova leggera</button></div></div>
<script>
// Keep native iPhone 2x resolution where possible. The optional light mode
// reduces the drawing buffer only when the player needs a lower-memory retry.
if (/iPhone|iPad|iPod/.test(navigator.userAgent)) {
  const nativeRatio = window.devicePixelRatio || 1;
  const lightweight = new URLSearchParams(location.search).get('quality') === 'light';
  const pixelRatio = Math.min(nativeRatio, lightweight ? 1.25 : 2);
  try { Object.defineProperty(window, 'devicePixelRatio', { configurable:true, get:()=>pixelRatio }); } catch (_) {}
}
const originalAlert = window.alert.bind(window);
window.alert = function(message) {
  if (String(message).includes('WebGL context lost')) {
    document.getElementById('iphone-recovery').style.display='flex';
  } else originalAlert(message);
};
document.getElementById('canvas').addEventListener('webglcontextlost', function () {
  document.getElementById('iphone-recovery').style.display='flex';
});
</script>
'''
page.write_text(text.replace(marker, bootstrap + marker, 1))
