// Scroll-linked 3D motion. Everything here is decoration: without it (or with
// reduced motion) the page is a plain, complete document.
(() => {
  const root = document.documentElement;
  const still = matchMedia('(prefers-reduced-motion: reduce)');
  const bar = document.querySelector('.bar');
  const stage = document.getElementById('stage');
  const win = document.getElementById('window');
  const tour = document.getElementById('tour');
  const drum = document.getElementById('drum');
  const items = [...document.querySelectorAll('#tour-list li')];
  const caption = document.getElementById('tour-caption');
  const faces = [...drum.querySelectorAll('.face')];
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
  const ease = t => 1 - Math.pow(1 - t, 3);
  let tiltX = 0, tiltY = 0, active = -1, queued = false;

  function radius() {
    // Faces sit on a pentagonal drum: apothem = half width / tan(36deg).
    const w = drum.getBoundingClientRect().width || 760;
    drum.style.setProperty('--r', `${Math.round((w / 2) / Math.tan(Math.PI / 5) + 24)}px`);
  }

  function frame() {
    queued = false;
    const vh = innerHeight;
    bar.classList.toggle('scrolled', scrollY > 8);
    if (still.matches) return;

    // Hero: the window lies back on the desk and stands up as you scroll,
    // while the valve glow behind it warms.
    const r = stage.getBoundingClientRect();
    const p = ease(clamp((vh - r.top) / (vh * 0.9)));
    win.style.setProperty('--rx', `${(1 - p) * 34 + tiltX}deg`);
    win.style.setProperty('--ry', `${tiltY}deg`);
    win.style.setProperty('--s', (0.84 + p * 0.16).toFixed(4));
    stage.style.setProperty('--warm', p.toFixed(3));

    // Tour: scrolling through the tall track turns the drum one face per step.
    const t = tour.getBoundingClientRect();
    const span = t.height - vh;
    const q = clamp(-t.top / span) * (faces.length - 1);
    const step = Math.round(q);
    // Hold on each face for a moment, then turn quickly to the next.
    const f = q - Math.floor(q);
    const settled = Math.floor(q) + ease(clamp((f - 0.25) / 0.5));
    drum.style.setProperty('--turn', `${-settled * 72}deg`);
    faces.forEach((face, i) => {
      const d = Math.abs(settled - i);
      face.style.setProperty('--lit', (1 - clamp(d) * 0.55).toFixed(3));
      face.style.setProperty('--seen', (1 - clamp(d) * 0.9).toFixed(3));
    });
    if (step !== active) {
      active = step;
      items.forEach((li, i) => li.classList.toggle('on', i === step));
      caption.textContent = items[step].querySelector('p').textContent;
    }
  }
  const request = () => { if (!queued) { queued = true; requestAnimationFrame(frame); } };

  function apply() {
    root.classList.toggle('still', still.matches);
    if (still.matches) {
      win.style.cssText = '';
      drum.style.removeProperty('--turn');
    } else radius();
    request();
  }

  addEventListener('scroll', request, { passive: true });
  addEventListener('resize', () => { radius(); request(); });
  still.addEventListener('change', apply);
  // A slight lean towards the pointer, only on devices with a fine pointer.
  if (matchMedia('(pointer: fine)').matches) {
    stage.addEventListener('pointermove', e => {
      const b = stage.getBoundingClientRect();
      tiltY = ((e.clientX - b.left) / b.width - 0.5) * 6;
      tiltX = -((e.clientY - b.top) / b.height - 0.5) * 4;
      request();
    });
    stage.addEventListener('pointerleave', () => { tiltX = tiltY = 0; request(); });
  }
  apply();
})();
