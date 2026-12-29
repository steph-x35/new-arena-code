(() => {
  const button = document.querySelector('.menu-toggle');
  const menu = document.getElementById('mobile-menu');
  if (!button || !menu) return;
  const setOpen = (open) => {
    button.setAttribute('aria-expanded', String(open));
    button.setAttribute('aria-label', open ? 'Chiudi menu' : 'Apri menu');
    menu.hidden = !open;
  };
  button.addEventListener('click', () => setOpen(button.getAttribute('aria-expanded') !== 'true'));
  menu.addEventListener('click', (event) => { if (event.target.closest('a')) setOpen(false); });
  document.addEventListener('click', (event) => { if (!event.target.closest('.nav-shell')) setOpen(false); });
  document.addEventListener('keydown', (event) => { if (event.key === 'Escape' && !menu.hidden) { setOpen(false); button.focus(); } });
  window.matchMedia('(min-width: 701px)').addEventListener('change', (event) => { if (event.matches) setOpen(false); });
})();
