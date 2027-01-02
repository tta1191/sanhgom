(() => {
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const SITE = 'https://sanhgom.com';
  const PHONE_WA = '84974599323';
  const ZALO_URL = 'https://zalo.me/0974599323';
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

  /* ---- Nút Nhắn tin (điện thoại) ---- */
  const chatBox = $('#chatBox');
  const chatBtn = $('#chatBtn');
  const setChat = open => {
    chatBox.classList.toggle('open', open);
    chatBtn.setAttribute('aria-expanded', open);
    $('span', chatBtn).textContent = open ? 'Đóng' : 'Nhắn tin';
  };
  chatBtn.addEventListener('click', () => setChat(!chatBox.classList.contains('open')));
  document.addEventListener('click', e => {
    if (!chatBox.contains(e.target) || e.target.closest('.fl')) setChat(false);
  });
  document.addEventListener('keydown', e => {
    if (e.key === 'Escape' && chatBox.classList.contains('open')) { setChat(false); chatBtn.focus(); }
  });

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
      $('.cart-price', li).textContent = p.p ? `${p.d ? '' : 'Giá từ '}${fmt(p.p)}` : 'Liên hệ báo giá';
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
      return `${k + 1}. ${p.n}${p.m ? ` [${p.m}]` : ''}${i.opt ? `, ${i.opt}` : ''}${p.p ? ` (${p.d ? 'giá' : 'giá từ'} ${fmt(p.p)})` : ''} – SL: ${i.qty}\n   ${SITE}${p.u}`;
    });
    return 'Chào Sành Gốm, tôi muốn được tư vấn các sản phẩm sau:\n' + lines.join('\n') +
      (note ? `\nGhi chú: ${note}` : '');
  };

  const sendWa = msg => window.open(`https://wa.me/${PHONE_WA}?text=${encodeURIComponent(msg)}`, '_blank', 'noopener');
  const sendTg = msg => window.open(`https://t.me/+${PHONE_WA}?text=${encodeURIComponent(msg)}`, '_blank', 'noopener');
  // Zalo không điền sẵn được tin nhắn qua link, Messenger thì tùy máy → sao chép để khách dán vào khung chat
  const copyAndOpen = async (msg, app, url) => {
    let copied = false;
    try { await navigator.clipboard.writeText(msg); copied = true; } catch {
      try {
        const ta = document.createElement('textarea');
        ta.value = msg; document.body.appendChild(ta); ta.select();
        copied = document.execCommand('copy'); ta.remove();
      } catch {}
    }
    showToast(copied ? `Đã sao chép – hãy dán vào khung chat ${app}` : `Mở ${app} – vui lòng gõ tên sản phẩm bạn quan tâm`);
    setTimeout(() => window.open(url, '_blank', 'noopener'), 700);
  };
  const sendZalo = msg => copyAndOpen(msg, 'Zalo', ZALO_URL);
  const sendMs = msg => copyAndOpen(msg, 'Messenger', `https://m.me/sanhgom.battrang?text=${encodeURIComponent(msg)}`);

  $('#sendWa').addEventListener('click', () => sendWa(buildMessage(cart, noteEl.value.trim())));
  $('#sendTg').addEventListener('click', () => sendTg(buildMessage(cart, noteEl.value.trim())));
  $('#sendMs').addEventListener('click', () => sendMs(buildMessage(cart, noteEl.value.trim())));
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
    ({ wa: sendWa, tg: sendTg, ms: sendMs }[btn.dataset.ask] || sendZalo)(msg);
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

  /* ---- Danh mục trang chủ: mỗi lần bấm sang đúng một lượt ô đang thấy ---- */
  const catList = $('#catList');
  if (catList) {
    const prev = $('#catPrev'), next = $('#catNext');
    const o = () => catList.children[1].offsetLeft - catList.children[0].offsetLeft;
    const di = d => catList.scrollBy({
      left: d * Math.max(1, Math.floor((catList.clientWidth + 30) / o())) * o(),
      behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth'
    });
    const xet = () => {
      prev.disabled = catList.scrollLeft < 4;
      next.disabled = catList.scrollLeft + catList.clientWidth > catList.scrollWidth - 4;
    };
    prev.addEventListener('click', () => di(-1));
    next.addEventListener('click', () => di(1));
    catList.addEventListener('scroll', xet, { passive: true });
    addEventListener('resize', xet);
    xet();
  }

  /* ---- Khung đầu trang Facebook ở chân web: chỉ tải khi khách cuộn gần tới ---- */
  const fbFeed = $('#fbFeed');
  if (fbFeed && 'IntersectionObserver' in window) {
    const io = new IntersectionObserver(([e]) => {
      if (!e.isIntersecting) return;
      io.disconnect();
      const w = 340; /* CSS thu nhỏ lại cho vừa mảnh giấy */
      const q = new URLSearchParams({ href: fbFeed.dataset.page, tabs: '', width: w, height: 196, small_header: 'false', adapt_container_width: 'true', hide_cover: 'false', show_facepile: 'false', locale: 'vi_VN' });
      const f = document.createElement('iframe');
      Object.assign(f, { src: `https://www.facebook.com/plugins/page.php?${q}`, width: w, height: 196, title: 'Trang Facebook Sành Gốm' });
      f.allow = 'encrypted-media; picture-in-picture; web-share';
      fbFeed.appendChild(f);
    }, { rootMargin: '300px' });
    io.observe(fbFeed);
  }
  /* ---- Cửa hàng: nhóm, lọc & sắp xếp ---- */
  const grid = $('#shopGrid');
  if (grid) {
    const norm = s => (s || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/đ/g, 'd');
    const nodes = [...grid.children];
    const cards = nodes.filter(n => n.classList.contains('card'));
    const heads = nodes.filter(n => n.classList.contains('g-head'));
    cards.forEach(c => { c.dataset.key = norm(c.dataset.search); });
    const search = $('#shopSearch');
    const sort = $('#shopSort');
    const fMotif = $('#fMotif');
    const fPrice = $('#fPrice');
    const reset = $('#shopReset');
    const picks = $$('button[data-pick]');
    const fields = { q: search, hoa: fMotif, gia: fPrice, xep: sort };
    let group = '';

    const apply = (write = true) => {
      const words = norm(search.value.trim()).split(/\s+/).filter(Boolean);
      const motif = fMotif ? fMotif.value : '';
      const [lo, hi] = fPrice.value ? fPrice.value.split('-').map(Number) : [0, 0];
      const filtering = !!(words.length || motif || fPrice.value || group);
      const flat = !!sort.value;
      let shown = 0;
      const perGroup = {};
      cards.forEach(c => {
        const p = +c.dataset.price;
        const ok = words.every(w => c.dataset.key.includes(w)) && (!motif || c.dataset.motif === motif) &&
          (!group || c.dataset.g === group) && (!fPrice.value || (p > 0 && p >= lo && (!hi || p < hi)));
        if (ok) { shown++; perGroup[c.dataset.g] = (perGroup[c.dataset.g] || 0) + 1; }
        // Trang "tất cả" chỉ bày 8 mẫu đầu mỗi danh mục khi chưa lọc
        c.hidden = !ok || (!filtering && !flat && 'more' in c.dataset);
      });
      heads.forEach(h => {
        const n = perGroup[h.dataset.g] || 0;
        h.hidden = flat || !n;
        $('p', h).textContent = `${n} mẫu`;
      });
      const by = sort.value;
      const order = by ? [...cards].sort((a, b) =>
        by === 'asc' ? (+a.dataset.price || 9e12) - (+b.dataset.price || 9e12) :
        by === 'desc' ? (+b.dataset.price || 0) - (+a.dataset.price || 0) :
        $('h3', a).textContent.localeCompare($('h3', b).textContent, 'vi')) : nodes;
      order.forEach(n => grid.appendChild(n));
      picks.forEach(b => b.setAttribute('aria-pressed', b.dataset.pick === group));
      $('#shopCount').textContent = filtering ? `${shown} / ${grid.dataset.total} mẫu khớp` : `${grid.dataset.total} mẫu`;
      reset.hidden = !filtering;
      $('#shopEmpty').hidden = shown > 0;
      if (write) {
        const u = new URLSearchParams();
        if (group) u.set('nhom', group);
        Object.entries(fields).forEach(([k, el]) => { if (el && el.value.trim()) u.set(k, el.value.trim()); });
        history.replaceState(null, '', location.pathname + (u.size ? '?' + u : ''));
      }
    };

    const u0 = new URLSearchParams(location.search);
    group = picks.some(b => b.dataset.pick === u0.get('nhom')) ? u0.get('nhom') : '';
    Object.entries(fields).forEach(([k, el]) => {
      if (!el) return;
      if (u0.get(k)) el.value = u0.get(k);
      if (el.tagName === 'SELECT' && el.selectedIndex < 0) el.value = '';
      el.addEventListener(el === search ? 'input' : 'change', () => apply());
    });
    picks.forEach(b => b.addEventListener('click', () => { group = group === b.dataset.pick ? '' : b.dataset.pick; apply(); }));
    reset.addEventListener('click', () => {
      group = '';
      [search, fMotif, fPrice].forEach(el => { if (el) el.value = ''; });
      apply();
      search.focus({ preventScroll: true });
    });
    apply(false);
  }
  /* ---- Gallery (trang chi tiết) ---- */
  const gMain = $('#galleryMain');
  if (gMain) {
    const thumbs = $$('.thumb');
    const N = thumbs.length;
    const P = thumbs.filter(b => !b.dataset.video).length; // số ảnh, video xếp sau ảnh
    const box = $('.gallery-main');
    let cur = 0;
    const show = i => {
      cur = (i + N) % N;
      const b = thumbs[cur];
      // Video chỉ tải khi khách bấm xem
      const old = $('video', box);
      if (old) { old.pause(); old.remove(); }
      box.classList.toggle('is-video', !!b.dataset.video);
      if (b.dataset.video) {
        const v = document.createElement('video');
        Object.assign(v, { controls: true, playsInline: true, poster: b.dataset.src, src: b.dataset.video });
        v.setAttribute('aria-label', b.dataset.cap);
        box.prepend(v);
        v.play().catch(() => {});
      }
      gMain.src = b.dataset.src;
      gMain.alt = b.dataset.alt;
      $('#gCap').textContent = b.dataset.cap;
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
        if (N > 1 && e.target.tagName !== 'VIDEO' && Math.abs(dx) > 45) go(dx < 0 ? 1 : -1);
      });
    };
    swipe(box, d => show(cur + d));
    const gVideo = $('#gVideo');
    if (gVideo) gVideo.addEventListener('click', () => show(P));

    // Phóng to
    const lb = $('#lightbox');
    const lbShow = i => {
      show((i + P) % P);
      $('#lbImg').src = gMain.src;
      $('#lbImg').alt = gMain.alt;
      $('#lbCap').textContent = gMain.alt;
    };
    const lbOpen = i => { lbShow(i); if (!lb.open) lb.showModal(); };
    $('#gOpen').addEventListener('click', () => lbOpen(cur));
    $$('[data-zoom]').forEach(b => b.addEventListener('click', () => lbOpen(Number(b.dataset.zoom))));
    $$('[data-lb]').forEach(b => { b.hidden = P < 2; b.addEventListener('click', () => lbShow(cur + Number(b.dataset.lb))); });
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
