// Smooth scrolling and scroll-scrubbed scenes. Everything here is decoration:
// with reduced motion or without JavaScript the page is a plain, complete document.
(() => {
  const root = document.documentElement;
  const reduce = matchMedia('(prefers-reduced-motion: reduce)');
  if (reduce.matches) return;
  const $ = id => document.getElementById(id);
  const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v));
  const lerp = (a, b, t) => a + (b - a) * t;
  const ease = t => 1 - Math.pow(1 - clamp(t), 3);
  const inOut = t => { t = clamp(t); return t < .5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2; };
  // Progress of a tall section through the viewport: 0 when its top meets the
  // top of the screen, 1 when its bottom meets the bottom.
  const span = el => { const r = el.getBoundingClientRect(); return clamp(-r.top / Math.max(1, r.height - innerHeight)); };
  // Progress of an element entering: 0 when its top reaches the bottom of the screen.
  const enter = (el, len = 1) => { const r = el.getBoundingClientRect(); return clamp((innerHeight - r.top) / (innerHeight * len)); };

  // Smooth wheel scrolling. Touch keeps the native feel.
  let lenis = null;
  if (window.Lenis) {
    lenis = new Lenis({ lerp: 0.085, wheelMultiplier: 1, smoothWheel: true, anchors: { offset: 0 } });
    const raf = t => { lenis.raf(t); requestAnimationFrame(raf); };
    requestAnimationFrame(raf);
  }

  const hero = $('hero'), product = $('product'), dock = $('dock'), wordmark = document.querySelector('.wordmark');
  const words = (() => {
    const p = $('statement');
    p.innerHTML = p.textContent.trim().split(/\s+/).map(w => `<span class="w">${w}</span>`).join(' ');
    return [...p.querySelectorAll('.w')];
  })();
  const tour = $('tour'), drum = $('drum'), faces = [...drum.querySelectorAll('.face')];
  const items = [...document.querySelectorAll('#tour-list li')], caption = $('tour-caption');
  const flow = $('flow'), covers = [...document.querySelectorAll('#shelf li')], flowCaption = $('flow-caption');
  const eq = $('eq'), sleeve = $('sleeve');
  let step = -1, current = -1, spin = 0, last = performance.now();

  function radius() {
    const w = drum.getBoundingClientRect().width || 760;
    drum.style.setProperty('--r', `${Math.round((w / 2) / Math.tan(Math.PI / 5) + 28)}px`);
  }

  function frame(now) {
    const dt = Math.min(64, now - last); last = now;

    // Hero: the window floats tilted in front of the wordmark, then turns to
    // face you and grows while the wordmark recedes and the dock slips away.
    const h = inOut(span(hero) * 1.15);
    product.style.setProperty('--rx', `${lerp(10, 0, h)}deg`);
    product.style.setProperty('--ry', `${lerp(-16, 0, h)}deg`);
    product.style.setProperty('--rz', `${lerp(1.5, 0, h)}deg`);
    product.style.setProperty('--ps', lerp(1, innerWidth < 900 ? 1.12 : 1.9, h).toFixed(4));
    product.style.setProperty('--py', `${lerp(0, innerWidth < 900 ? -14 : -24, h)}vh`);
    wordmark.style.setProperty('--wm-s', lerp(1, .86, h).toFixed(4));
    wordmark.style.setProperty('--wm-o', lerp(1, .08, h).toFixed(3));
    product.querySelector('.floor').style.setProperty('--fo', (1 - h).toFixed(3));
    dock.style.setProperty('--dy', `${lerp(0, 40, clamp(h * 3))}px`);
    dock.style.setProperty('--do', (1 - clamp(h * 3)).toFixed(3));
    dock.style.pointerEvents = h > .2 ? 'none' : '';
    hero.style.setProperty('--ho', (1 - clamp(h * 2.5)).toFixed(3));

    // Statement: words light up as the reader's eye would reach them.
    const s = clamp((innerHeight * .78 - words[0].getBoundingClientRect().top) / (innerHeight * .55 + words[words.length - 1].getBoundingClientRect().top - words[0].getBoundingClientRect().top));
    const lit = Math.round(s * words.length);
    words.forEach((w, i) => w.classList.toggle('lit', i < lit));

    // Tour: hold on each screen, then turn the drum quickly to the next.
    const q = span(tour) * (faces.length - 1);
    const settled = Math.floor(q) + ease(clamp(((q % 1) - .3) / .45));
    drum.style.setProperty('--turn', `${-settled * 72}deg`);
    faces.forEach((f, i) => {
      const d = Math.abs(settled - i);
      f.style.setProperty('--lit', (1 - clamp(d) * .6).toFixed(3));
      f.style.setProperty('--seen', (1 - clamp(d) * .92).toFixed(3));
    });
    const st = Math.round(q);
    if (st !== step) {
      step = st;
      items.forEach((li, i) => li.classList.toggle('on', i === st));
      caption.textContent = items[st].querySelector('p').textContent;
    }

    // Cover flow: the centre sleeve faces you, the rest stand angled on the counter.
    const c = span(flow) * (covers.length - 1);
    covers.forEach((li, i) => {
      const d = i - c, a = Math.abs(d), side = Math.sign(d);
      const x = a < 1 ? d * 0.62 : side * (0.62 + (a - 1) * 0.2);
      const rot = -side * Math.min(1, a) * 62;
      const z = a < 1 ? lerp(140, 0, a) : -a * 6;
      li.style.transform = `translateX(${x * 100}%) translateZ(${z}px) rotateY(${rot}deg)`;
      li.style.zIndex = String(100 - Math.round(a * 2));
      li.style.opacity = a > 7 ? String(clamp(8 - a)) : '1';
    });
    const ci = clamp(Math.round(c), 0, covers.length - 1);
    if (ci !== current) {
      current = ci;
      flowCaption.innerHTML = `<b>${covers[ci].dataset.title}</b><span>${covers[ci].dataset.artist}</span>`;
    }

    // Equalizer screenshot turns to face you as it arrives.
    eq.style.setProperty('--eqr', `${lerp(14, 0, ease(enter(eq, .9)))}deg`);

    // The record slides out of its sleeve, then keeps spinning slowly.
    const out = ease(enter(sleeve, .8));
    sleeve.style.setProperty('--out', (out * (innerWidth < 900 ? .72 : 1.2)).toFixed(3));
    spin = (spin + dt * 0.012 * (0.3 + out * 2.2)) % 360;
    sleeve.style.setProperty('--spin', spin.toFixed(2));

    requestAnimationFrame(frame);
  }

  radius();
  addEventListener('resize', radius);
  reduce.addEventListener('change', () => location.reload());
  requestAnimationFrame(frame);
})();
