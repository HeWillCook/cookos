// A working e1000 transmit ring. <div data-ring> holds the drawing; an optional
// [data-send] button and [data-say] line inside the same [data-ring-box] drive it.
document.querySelectorAll('[data-ring]').forEach((mount) => {
  const N = 16, C = 235, step = (2 * Math.PI) / N, start = -Math.PI / 2 - step / 2;
  const box = mount.closest('[data-ring-box]') ?? mount, btn = box.querySelector('[data-send]'), say = box.querySelector('[data-say]');
  const pt = (r, a) => [C + r * Math.cos(a), C + r * Math.sin(a)].map((v) => v.toFixed(1)).join(' ');
  let g = '';
  for (let i = 0; i < N; i++) {
    const a = start + i * step + .018, b = start + (i + 1) * step - .018, [x, y] = pt(168, (a + b) / 2).split(' ');
    g += `<path class="slot" d="M${pt(136, a)}A136 136 0 0 1 ${pt(136, b)}L${pt(200, b)}A200 200 0 0 0 ${pt(200, a)}z"/><text class="num" x="${x}" y="${y}">${i}</text>`;
  }
  mount.innerHTML = `<svg class="ring-svg" viewBox="0 0 470 470" role="img" aria-label="Ring of 16 slots. The driver adds packets at the tail and the card sends them from the head.">${g}
    <g class="hand"><path d="M235 107l-9 15h18z" fill="#4f8dff"/></g><g class="hand"><path d="M235 24l-9-15h18z" fill="#e84438"/></g>
    <text class="read" x="235" y="222" fill="#4f8dff"></text><text class="read" x="235" y="254" fill="#e84438"></text></svg>`;
  const slots = [...mount.querySelectorAll('.slot')], [headHand, tailHand] = mount.querySelectorAll('.hand'), [headText, tailText] = mount.querySelectorAll('.read');
  const frames = ['an ARP request, 42 bytes', 'a ping, 98 bytes', 'a full frame, 1,514 bytes'];
  let head = 13, tail = 13, sent = 0, timer = null;
  const tell = (t) => say && (say.textContent = t);
  function draw() {
    headHand.style.transform = `rotate(${head * 22.5}deg)`; tailHand.style.transform = `rotate(${tail * 22.5}deg)`;
    headText.textContent = 'Head ' + (head % N); tailText.textContent = 'Tail ' + (tail % N);
  }
  function send() {
    if (tail - head === N - 1) return tell('The ring is full. The driver waits for the card to catch up.');
    slots[tail % N].classList.add('queued');
    tell(`The driver put ${frames[sent++ % 3]}, in slot ${tail % N} and moved the tail.`);
    tail++; draw(); timer ??= setTimeout(transmit, 1500);
  }
  function transmit() {
    const s = slots[head % N];
    s.classList.replace('queued', 'sending');
    setTimeout(() => {
      s.classList.remove('sending');
      tell(`The card sent slot ${head % N} and moved the head.`);
      head++; draw(); timer = head < tail ? setTimeout(transmit, 700) : null;
    }, 380);
  }
  btn?.addEventListener('click', send);
  // Start with four packets waiting so the ring reads at a glance.
  for (let i = 0; i < 4; i++) slots[tail++ % N].classList.add('queued');
  draw();
});
document.addEventListener('click', (e) => e.target.closest('a[href="#"]') && e.preventDefault());
