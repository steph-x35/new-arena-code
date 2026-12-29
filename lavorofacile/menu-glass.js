(() => {
  const menus = [...document.querySelectorAll('.glass-tools')];
  document.addEventListener('click', event => {
    menus.forEach(menu => { if (!menu.contains(event.target)) menu.open = false; });
  });
  document.addEventListener('keydown', event => {
    if (event.key !== 'Escape') return;
    menus.forEach(menu => { if (menu.open) menu.open = false; });
  });
  document.querySelectorAll('.menu-toggle,.lf-toggle').forEach(button => {
    button.addEventListener('click', () => { menus.forEach(menu => { menu.open = false; }); });
  });
})();
