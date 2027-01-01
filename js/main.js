(() => {
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const SITE = 'https://sanhgom.com';
  const PHONE_WA = '84979788069';
  const ZALO_URL = 'https://zalo.me/0979788069';
  const PRODUCTS = window.SG_PRODUCTS || {};
  const fmt = n => n ? Number(n).toLocaleString('vi-VN') + '₫' : '';
  const page = document.body.dataset.page;

  /* ---- Mobile menu ---- */
  const toggle = $('#menuToggle');
  const nav = $('#sideNav');
  toggle.addEventListener('click', () => {
    const open = nav.classList.toggle('open');
    toggle.setAttribute('aria-expanded', open);
  });
  $$('a', nav).forEach(a => a.addEventListener('click', () => {
    nav.classList.remove('open');
    toggle.setAttribute('aria-expanded', 'false');
  }));

  /* ---- Active nav link on scroll (trang chủ) ---- */
  if (page === 'home') {
    const links = $$('a[data-spy]', nav).filter(a => document.getElementById(a.dataset.spy));
    const spy = new IntersectionObserver(entries => {
      entries.forEach(e => {
        if (!e.isIntersecting) return;
        links.forEach(a => a.classList.toggle('active', a.dataset.spy === e.target.id));
      });
    }, { rootMargin: '-45% 0px -50% 0px' });
    links.forEach(a => spy.observe(document.getElementById(a.dataset.spy)));
  }

  /* ---- Storage ---- */
  const store = {
    get(k, d) { try { return JSON.parse(localStorage.getItem(k)) ?? d; } catch { return d; } },
    set(k, v) { try { localStorage.setItem(k, JSON.stringify(v)); } catch {} }
  };

  /* ---- Toast ---- */
  const toast = $('#toast');
  let tId;
  const showToast = msg => {
    toast.textContent = msg;
    toast.classList.add('show');
    clearTimeout(tId);
    tId = setTimeout(() => toast.classList.remove('show'), 2600);
  };

  /* ---- Cart (giỏ tư vấn) ---- */
  let cart = store.get('sg-cart2', []).filter(i => PRODUCTS[i.id] && i.qty > 0);
  const drawer = $('#cartDrawer');
  const overlay = $('#cartOverlay');
  const itemsEl = $('#cartItems');
  const noteEl = $('#cartNote');
  noteEl.value = store.get('sg-note', '');

  const save = () => store.set('sg-cart2', cart);
  const totalQty = () => cart.reduce((s, i) => s + i.qty, 0);

  const renderCounts = (bump) => {
    const n = totalQty();
    ['#cartCount'].forEach(sel => {
      const el = $(sel);
      el.textContent = n;
      el.dataset.n = n;
      if (bump) { el.classList.add('bump'); setTimeout(() => el.classList.remove('bump'), 250); }
    });
    $$('.add[data-id]').forEach(btn => {
      const inCart = cart.some(i => i.id === btn.dataset.id);
      btn.classList.toggle('in-cart', inCart);
      $('span', btn).textContent = inCart
        ? (btn.dataset.labelIn || 'Đã thêm vào giỏ ✓')
        : (btn.dataset.label || 'Thêm vào giỏ');
    });
  };

  const renderCart = () => {
    itemsEl.innerHTML = '';
    cart.forEach(item => {
      const p = PRODUCTS[item.id];
      const li = document.createElement('li');
      li.className = 'cart-item';
      li.innerHTML = `
        <a href="${p.u}" tabindex="-1"><img src="${p.i}" alt="" width="64" height="64"></a>
        <div>
          <h3><a href="${p.u}"></a></h3>
          <p class="cart-opt"></p>
          <p class="cart-price"></p>
          <div class="qty">
            <button type="button" data-act="dec" aria-label="Giảm số lượng">−</button>
            <span>${item.qty}</span>
            <button type="button" data-act="inc" aria-label="Tăng số lượng">+</button>
          </div>
        </div>
        <button class="remove" type="button" data-act="rm">Xóa</button>`;
      $('h3 a', li).textContent = p.n;
      $('.cart-opt', li).textContent = [p.m && 'Mã ' + p.m, item.opt].filter(Boolean).join(' · ');
      $('.cart-price', li).textContent = p.p ? `Giá từ ${fmt(p.p)}` : 'Liên hệ báo giá';
      li.addEventListener('click', e => {
        const act = e.target.closest('button')?.dataset.act;
        if (!act) return;
        if (act === 'inc') item.qty++;
        if (act === 'dec') item.qty--;
        if (act === 'rm' || item.qty < 1) cart = cart.filter(i => i !== item);
        save(); renderCart(); renderCounts();
      });
      itemsEl.appendChild(li);
    });
    const empty = !cart.length;
    $('#cartEmpty').hidden = !empty;
    $('#cartFoot').hidden = empty;
    itemsEl.hidden = empty;
  };

  const openCart = () => {
    renderCart();
    drawer.classList.add('open');
    drawer.setAttribute('aria-hidden', 'false');
    overlay.hidden = false;
    document.body.style.overflow = 'hidden';
    setTimeout(() => $('#cartClose').focus(), 50);
  };
  const closeCart = () => {
    drawer.classList.remove('open');
    drawer.setAttribute('aria-hidden', 'true');
    overlay.hidden = true;
    document.body.style.overflow = '';
  };
  $('#cartBtn').addEventListener('click', openCart);
  $('#cartClose').addEventListener('click', closeCart);
  overlay.addEventListener('click', closeCart);
  document.addEventListener('keydown', e => { if (e.key === 'Escape' && drawer.classList.contains('open')) closeCart(); });
  noteEl.addEventListener('input', () => store.set('sg-note', noteEl.value));
  $('#cartClear').addEventListener('click', () => { cart = []; save(); renderCart(); renderCounts(); });

  const buildMessage = (items, note) => {
    const lines = items.map((i, k) => {
      const p = PRODUCTS[i.id];
      return `${k + 1}. ${p.n}${p.m ? ` [${p.m}]` : ''}${i.opt ? `, ${i.opt}` : ''}${p.p ? ` (giá từ ${fmt(p.p)})` : ''} – SL: ${i.qty}\n   ${SITE}${p.u}`;
    });
    return 'Chào Sành Gốm, tôi muốn được tư vấn các sản phẩm sau:\n' + lines.join('\n') +
      (note ? `\nGhi chú: ${note}` : '');
  };

  const sendWa = msg => window.open(`https://wa.me/${PHONE_WA}?text=${encodeURIComponent(msg)}`, '_blank', 'noopener');
  const sendZalo = async msg => {
    // Zalo không hỗ trợ điền sẵn tin nhắn qua link → sao chép để khách dán vào khung chat
    let copied = false;
    try { await navigator.clipboard.writeText(msg); copied = true; } catch {
      try {
        const ta = document.createElement('textarea');
        ta.value = msg; document.body.appendChild(ta); ta.select();
        copied = document.execCommand('copy'); ta.remove();
      } catch {}
    }
    showToast(copied ? 'Đã sao chép – hãy dán vào khung chat Zalo' : 'Mở Zalo – vui lòng gõ tên sản phẩm bạn quan tâm');
    setTimeout(() => window.open(ZALO_URL, '_blank', 'noopener'), 700);
  };

  $('#sendWa').addEventListener('click', () => sendWa(buildMessage(cart, noteEl.value.trim())));
  $('#sendZalo').addEventListener('click', () => sendZalo(buildMessage(cart, noteEl.value.trim())));

  const qtyOf = sel => {
    const el = sel && $(sel);
    const n = el ? parseInt(el.value, 10) : 1;
    return Math.min(99, Math.max(1, n || 1));
  };

  // Lựa chọn trên trang chi tiết (kiểu hũ trà, dáng ấm…)
  const optOf = () => $$('.pd-opt').map(f => `${f.dataset.name}: ${$('input:checked', f)?.value || ''}`).join('; ');

  $$('.add[data-id]').forEach(btn => btn.addEventListener('click', () => {
    const id = btn.dataset.id;
    if (!PRODUCTS[id]) return;
    const n = qtyOf(btn.dataset.qty);
    const opt = btn.dataset.qty ? optOf() : '';
    const found = btn.dataset.qty ? cart.find(i => i.id === id && (i.opt || '') === opt) : cart.find(i => i.id === id);
    if (found && !btn.dataset.qty) { openCart(); return; }
    if (found) found.qty += n; else cart.push(opt ? { id, qty: n, opt } : { id, qty: n });
    save(); renderCounts(true);
    showToast(found ? `Đã cập nhật số lượng “${PRODUCTS[id].n}”` : `Đã thêm “${PRODUCTS[id].n}” vào giỏ`);
  }));

  // Hỏi nhanh 1 sản phẩm (trang chi tiết)
  $$('[data-ask]').forEach(btn => btn.addEventListener('click', () => {
    const msg = buildMessage([{ id: btn.dataset.id, qty: qtyOf('#qty'), opt: optOf() }], '');
    btn.dataset.ask === 'wa' ? sendWa(msg) : sendZalo(msg);
  }));

  // Bộ tăng giảm số lượng
  $$('.stepper').forEach(st => {
    const input = $('input', st);
    $$('button[data-step]', st).forEach(b => b.addEventListener('click', () => {
      input.value = Math.min(99, Math.max(1, (parseInt(input.value, 10) || 1) + Number(b.dataset.step)));
    }));
    input.addEventListener('change', () => { input.value = qtyOf('#' + input.id); });
  });

  /* ---- Favourites ---- */
  const favs = store.get('sg-fav', []);
  $$('.fav[data-id]').forEach(fav => {
    const id = fav.dataset.id;
    if (favs.includes(id)) { fav.classList.add('on'); fav.textContent = '♥'; }
    fav.addEventListener('click', () => {
      const list = store.get('sg-fav', []);
      const on = fav.classList.toggle('on');
      fav.textContent = on ? '♥' : '♡';
      store.set('sg-fav', on ? [...new Set([...list, id])] : list.filter(x => x !== id));
    });
  });
  renderCounts();

  /* ---- Carousel arrows (trang chủ) ---- */
  const track = $('#track');
  if (track) {
    const step = () => ($('.card', track)?.offsetWidth || 260) + 22;
    $('#prevBtn').addEventListener('click', () => track.scrollBy({ left: -step(), behavior: 'smooth' }));
    $('#nextBtn').addEventListener('click', () => track.scrollBy({ left: step(), behavior: 'smooth' }));
  }

  /* ---- Cửa hàng: tìm kiếm & sắp xếp ---- */
  const grid = $('#shopGrid');
  if (grid) {
    const norm = s => (s || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, '').replace(/đ/g, 'd');
    const cards = $$('.card', grid);
    cards.forEach((c, i) => { c.dataset.order = i; c.dataset.key = norm(c.dataset.search); });
    const search = $('#shopSearch');
    const sort = $('#shopSort');
    const count = $('#shopCount');
    const empty = $('#shopEmpty');
    let motif = '';
    const apply = () => {
      const words = norm(search.value.trim()).split(/\s+/).filter(Boolean);
      let shown = 0;
      cards.forEach(c => {
        const ok = words.every(w => c.dataset.key.includes(w)) && (!motif || c.dataset.motif === motif);
        c.hidden = !ok;
        if (ok) shown++;
      });
      const by = sort.value;
      const sorted = [...cards].sort((a, b) =>
        by === 'asc' ? (+a.dataset.price || 9e12) - (+b.dataset.price || 9e12) :
        by === 'desc' ? (+b.dataset.price || 0) - (+a.dataset.price || 0) :
        by === 'name' ? $('h3', a).textContent.localeCompare($('h3', b).textContent, 'vi') :
        a.dataset.order - b.dataset.order);
      sorted.forEach(c => grid.appendChild(c));
      count.textContent = `${shown} sản phẩm` + (words.length ? ` cho “${search.value.trim()}”` : '');
      empty.hidden = shown > 0;
    };
    const q = new URLSearchParams(location.search).get('q');
    if (q) search.value = q;
    const chips = $$('.motifs .chip');
    chips.forEach(b => b.addEventListener('click', () => {
      motif = b.dataset.motif;
      chips.forEach(x => { x.classList.toggle('is-on', x === b); x.setAttribute('aria-pressed', x === b); });
      apply();
    }));
    search.addEventListener('input', apply);
    sort.addEventListener('change', apply);
    if (q) apply();
  }

  /* ---- Gallery (trang chi tiết) ---- */
  const gMain = $('#galleryMain');
  if (gMain) {
    const thumbs = $$('.thumb');
    const N = thumbs.length;
    let cur = 0;
    const show = i => {
      cur = (i + N) % N;
      const b = thumbs[cur];
      gMain.src = b.dataset.src;
      gMain.alt = b.dataset.alt;
      thumbs.forEach((x, k) => x.classList.toggle('is-on', k === cur));
      const strip = b.parentElement;
      strip.scrollTo({ top: b.offsetTop - strip.clientHeight / 2 + b.offsetHeight / 2, left: b.offsetLeft - strip.clientWidth / 2 + b.offsetWidth / 2, behavior: 'smooth' });
      if ($('#gCount')) $('#gCount').textContent = `${cur + 1} / ${N}`;
    };
    thumbs.forEach((b, i) => b.addEventListener('click', () => show(i)));
    $$('[data-g]').forEach(b => b.addEventListener('click', () => show(cur + Number(b.dataset.g))));
    $$('.pd-opt input[data-img]').forEach(r => r.addEventListener('change', () => show(Number(r.dataset.img) - 1)));

    // Vuốt ngang trên điện thoại
    const swipe = (el, go) => {
      let x0 = null;
      el.addEventListener('touchstart', e => { x0 = e.touches[0].clientX; }, { passive: true });
      el.addEventListener('touchend', e => {
        const dx = e.changedTouches[0].clientX - x0;
        if (N > 1 && Math.abs(dx) > 45) go(dx < 0 ? 1 : -1);
      });
    };
    swipe($('.gallery-main'), d => show(cur + d));

    // Phóng to
    const lb = $('#lightbox');
    const lbShow = i => {
      show(i);
      $('#lbImg').src = gMain.src;
      $('#lbImg').alt = gMain.alt;
      $('#lbCap').textContent = gMain.alt;
    };
    const lbOpen = i => { lbShow(i); if (!lb.open) lb.showModal(); };
    $('#gOpen').addEventListener('click', () => lbOpen(cur));
    $$('[data-zoom]').forEach(b => b.addEventListener('click', () => lbOpen(Number(b.dataset.zoom))));
    $$('[data-lb]').forEach(b => { b.hidden = N < 2; b.addEventListener('click', () => lbShow(cur + Number(b.dataset.lb))); });
    $('#lbClose').addEventListener('click', () => lb.close());
    lb.addEventListener('click', e => { if (e.target === lb) lb.close(); });
    lb.addEventListener('keydown', e => {
      if (e.key === 'ArrowLeft') lbShow(cur - 1);
      if (e.key === 'ArrowRight') lbShow(cur + 1);
    });
    swipe(lb, d => lbShow(cur + d));
  }
  $('#year').textContent = new Date().getFullYear();
})();
