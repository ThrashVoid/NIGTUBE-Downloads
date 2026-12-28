// The two designs share one window: picking Mosaic lays the wall of covers over Afterglow
// cover by cover, starting from the song that plays. Without this script both pictures show.
(() => {
  const section = document.getElementById('looks'), stage = document.getElementById('looks-stage');
  const wallPicture = stage.querySelectorAll('img')[1];
  const buttons = [...section.querySelectorAll('button[data-look]')];
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  // The wall is seven covers wide; the last row is cut off by the window's edge.
  const COLUMNS = 7, SIZE = 1600 / COLUMNS, ROWS = Math.ceil(1000 / SIZE);
  const tiles = document.createElement('div');
  tiles.className = 'tiles';
  const cells = [];
  for (let row = 0; row < ROWS; row++) for (let column = 0; column < COLUMNS; column++) {
    const cell = document.createElement('i'), height = Math.min(SIZE, 1000 - row * SIZE);
    cell.style.left = `${column / COLUMNS * 100}%`;
    cell.style.top = `${row * SIZE / 10}%`;
    cell.style.width = `${100 / COLUMNS}%`;
    cell.style.height = `${height / 10}%`;
    cell.style.backgroundSize = `${COLUMNS * 100}% auto`;
    cell.style.backgroundPosition = `${column / (COLUMNS - 1) * 100}% ${row * SIZE / (1000 - height) * 100}%`;
    // The playing song covers columns 2 and 3 of rows 1 and 2.
    cells.push({ cell, away: Math.hypot(column - 2.5, row - 1.5) });
    tiles.append(cell);
  }
  stage.append(tiles);

  let look = 'afterglow', running = [], touched = false;
  const show = next => {
    if (next === look) return;
    look = next;
    const wall = next === 'mosaic';
    buttons.forEach(button => {
      const on = button.dataset.look === next;
      button.setAttribute('aria-pressed', String(on));
      button.parentElement.classList.toggle('on', on);
    });
    if (still.matches || !tiles.animate) { section.classList.toggle('mosaic', wall); return; }
    // A second press while covers are still landing turns them round where they are.
    const from = cells.map(({ cell }) => {
      const now = getComputedStyle(cell);
      return section.classList.contains('mosaic') ? { opacity: 1, transform: 'none' } : { opacity: now.opacity, transform: now.transform };
    });
    running.forEach(animation => animation.cancel());
    // The same file the picture itself uses on this screen.
    tiles.style.setProperty('--wall', `url("${wallPicture.currentSrc || wallPicture.src}")`);
    section.classList.remove('mosaic');
    const away = { opacity: 0, transform: 'scale(.72)' };
    running = cells.map(({ cell, away: distance }, index) => cell.animate(
      [!wall || Number(from[index].opacity) ? from[index] : away, wall ? { opacity: 1, transform: 'none' } : away],
      { duration: wall ? 420 : 300, delay: (wall ? distance : 5 - distance) * (wall ? 85 : 45), easing: 'cubic-bezier(.2,.7,.2,1)', fill: 'both' }));
    const mine = running;
    Promise.all(mine.map(animation => animation.finished)).then(() => {
      if (mine !== running) return;
      section.classList.toggle('mosaic', wall);
      mine.forEach(animation => animation.cancel());
      running = [];
    }, () => {});
  };

  section.classList.add('live');
  buttons.forEach(button => {
    button.disabled = false;
    button.addEventListener('click', () => { touched = true; show(button.dataset.look); });
  });

  // Shown once by itself, so nobody misses that there is a second design.
  if (still.matches) return;
  let timer = 0;
  const watch = new IntersectionObserver(([entry]) => {
    clearTimeout(timer);
    if (!entry.isIntersecting) return;
    timer = setTimeout(() => { watch.disconnect(); if (!touched) show('mosaic'); }, 1400);
  }, { threshold: .7 });
  watch.observe(stage);
})();
