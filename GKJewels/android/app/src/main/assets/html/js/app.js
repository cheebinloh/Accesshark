/**
 * GK Jewels — Main App Logic
 * Handles routing, API calls, and page rendering.
 */
const App = (function () {

  // ===== Config (injected by native or loaded from file) =====
  let CONFIG = {
    api_base_url: 'https://your-api-server.com/api',
    app_name: 'GK Jewels',
  };

  // ===== Router =====
  const _history = ['home'];
  let _currentPage = 'home';

  // ===== Pages registry =====
  const _pages = {};

  function registerPage(name, renderFn) {
    _pages[name] = renderFn;
  }

  // ===== Init =====
  async function init() {
    // Load config from native bridge
    try {
      const cfg = await NativeBridge.getAppVersion();
      if (cfg && cfg.config) Object.assign(CONFIG, cfg.config);
    } catch (_) { /* use defaults */ }

    // Wire deep link handler
    NativeBridge.onDeepLink = handleDeepLink;

    // Wire push handler
    NativeBridge.onPushReceived = handlePushReceived;

    // Wire update progress
    NativeBridge.onUpdateProgress = handleUpdateProgress;

    // Check for deep link that launched the app
    try {
      const dlData = await NativeBridge.getDeepLinkData();
      if (dlData && dlData.route) {
        _currentPage = dlData.route;
        if (dlData.params) _history[0] = { page: dlData.route, params: dlData.params };
      }
    } catch (_) { /* no deep link */ }

    // Register all pages
    _registerPages();

    // Show app, hide splash
    await _navigate(_currentPage);
    _hideSplash();
  }

  // ===== Splash =====
  function _hideSplash() {
    const splash = document.getElementById('splash-screen');
    splash.style.opacity = '0';
    splash.style.transition = 'opacity 0.4s';
    setTimeout(() => splash.classList.add('hidden'), 400);
    document.getElementById('app').classList.remove('hidden');
  }

  // ===== Navigation =====
  async function navigate(page, params) {
    if (page === _currentPage && !params) return;
    _history.push({ page, params });
    _currentPage = page;
    await _navigate(page, params);
    _updateNav(page);
    _updateHeader(page);
  }

  function goBack() {
    if (_history.length <= 1) return;
    _history.pop();
    const prev = _history[_history.length - 1];
    const page = typeof prev === 'string' ? prev : prev.page;
    const params = typeof prev === 'object' ? prev.params : null;
    _currentPage = page;
    _navigate(page, params);
    _updateNav(page);
    _updateHeader(page);
  }

  async function _navigate(page, params) {
    const content = document.getElementById('page-content');
    content.innerHTML = _renderSkeleton();
    try {
      const renderFn = _pages[page];
      if (!renderFn) throw new Error('Page not found: ' + page);
      const html = await renderFn(params);
      content.innerHTML = html;
      _bindPageEvents(page);
    } catch (err) {
      content.innerHTML = _renderError(err.message);
    }
  }

  function _updateNav(page) {
    document.querySelectorAll('.nav-btn').forEach(btn => {
      btn.classList.toggle('active', btn.dataset.page === page);
    });
  }

  function _updateHeader(page) {
    const titles = { home: 'GK Jewels', catalogue: 'Catalogue', cart: 'Cart', profile: 'Profile' };
    document.getElementById('page-title').textContent = titles[page] || 'GK Jewels';
    const backBtn = document.getElementById('back-btn');
    backBtn.classList.toggle('hidden', _history.length <= 1);
  }

  function toggleMenu() {
    showToast('Menu coming soon');
  }

  // ===== Deep Link =====
  function handleDeepLink(data) {
    if (!data || !data.route) return;
    navigate(data.route, data.params);
  }

  // ===== Push Notifications =====
  function handlePushReceived(data) {
    if (!data) return;
    const msg = data.body || data.title || 'New notification';
    showToast(msg);
  }

  // ===== Update Progress =====
  function handleUpdateProgress(data) {
    const banner = document.getElementById('update-banner');
    const bar = document.getElementById('update-progress-bar');
    const text = document.getElementById('update-banner-text');

    if (data.done) {
      banner.classList.add('hidden');
      showToast('App content updated. Refreshing...');
      setTimeout(() => window.location.reload(), 1500);
      return;
    }
    banner.classList.remove('hidden');
    text.textContent = data.message || 'Updating app content...';
    bar.style.width = (data.percent || 0) + '%';
  }

  // ===== API Helper =====
  async function apiGet(path) {
    const res = await fetch(CONFIG.api_base_url + path, {
      headers: { 'Accept': 'application/json' },
    });
    if (!res.ok) throw new Error('API error: ' + res.status);
    return res.json();
  }

  async function apiPost(path, body) {
    const res = await fetch(CONFIG.api_base_url + path, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'Accept': 'application/json' },
      body: JSON.stringify(body),
    });
    if (!res.ok) throw new Error('API error: ' + res.status);
    return res.json();
  }

  // ===== Toast =====
  let _toastTimer = null;
  function showToast(msg, duration = 3000) {
    const el = document.getElementById('toast');
    el.textContent = msg;
    el.classList.remove('hidden');
    if (_toastTimer) clearTimeout(_toastTimer);
    _toastTimer = setTimeout(() => el.classList.add('hidden'), duration);
  }

  // ===== Skeletons & Errors =====
  function _renderSkeleton() {
    return `
      <div class="product-grid">
        ${Array(4).fill('').map(() => `
          <div class="product-card">
            <div class="skeleton skeleton-img"></div>
            <div class="product-info">
              <div class="skeleton skeleton-line"></div>
              <div class="skeleton skeleton-line short"></div>
            </div>
          </div>`).join('')}
      </div>`;
  }

  function _renderError(msg) {
    return `
      <div class="error-state">
        <div class="error-icon">&#9888;</div>
        <h3>Something went wrong</h3>
        <p>${msg || 'Unable to load content.'}</p>
        <button class="btn btn-secondary" onclick="App.navigate('${_currentPage}')">Retry</button>
      </div>`;
  }

  // ===== Page: Home =====
  async function _pageHome() {
    let featured = [];
    try {
      featured = await apiGet('/products/featured');
    } catch (_) {
      featured = _mockProducts();
    }
    return `
      <div class="hero-banner">
        <h2>Elegant Jewellery</h2>
        <p>Crafted with passion, worn with pride</p>
      </div>
      <p class="section-title">Featured</p>
      <div class="product-grid">
        ${featured.slice(0, 6).map(_renderProductCard).join('')}
      </div>`;
  }

  // ===== Page: Catalogue =====
  async function _pageCatalogue(params) {
    let products = [];
    const category = params && params.category ? params.category : null;
    try {
      const endpoint = category ? `/products?category=${category}` : '/products';
      products = await apiGet(endpoint);
    } catch (_) {
      products = _mockProducts(8);
    }
    return `
      <p class="section-title">${category ? category : 'All Products'}</p>
      <div class="product-grid">
        ${products.map(_renderProductCard).join('')}
      </div>`;
  }

  // ===== Page: Cart =====
  async function _pageCart() {
    const cartData = await _getCart();
    if (!cartData || cartData.length === 0) {
      return `
        <div class="error-state">
          <div class="error-icon">&#128722;</div>
          <h3>Your cart is empty</h3>
          <p>Browse our catalogue and add items you love.</p>
          <button class="btn btn-primary" onclick="App.navigate('catalogue')">Shop Now</button>
        </div>`;
    }
    const total = cartData.reduce((sum, item) => sum + (item.price * item.qty), 0);
    return `
      ${cartData.map(item => `
        <div class="card">
          <div style="display:flex;gap:12px;align-items:center">
            <div style="font-size:32px">${item.emoji || '💍'}</div>
            <div style="flex:1">
              <div class="card-title">${item.name}</div>
              <div class="card-subtitle">Qty: ${item.qty}</div>
            </div>
            <div style="color:var(--gold);font-weight:700">RM ${(item.price * item.qty).toFixed(2)}</div>
          </div>
        </div>`).join('')}
      <div class="card">
        <div style="display:flex;justify-content:space-between;font-size:18px;font-weight:700">
          <span>Total</span>
          <span style="color:var(--gold)">RM ${total.toFixed(2)}</span>
        </div>
      </div>
      <button class="btn btn-primary" onclick="App.checkout()">Proceed to Checkout</button>`;
  }

  // ===== Page: Profile =====
  async function _pageProfile() {
    return `
      <div class="card" style="text-align:center;padding:32px 16px">
        <div style="font-size:56px;margin-bottom:12px">&#128100;</div>
        <div class="card-title">Guest User</div>
        <div class="card-subtitle">Sign in to view your orders and wishlist</div>
      </div>
      <button class="btn btn-primary" style="margin-bottom:12px" onclick="App.showToast('Login coming soon')">Sign In</button>
      <button class="btn btn-secondary" onclick="App.showToast('Register coming soon')">Create Account</button>
      <div style="margin-top:24px">
        <div class="card" onclick="App.navigate('orders')" style="cursor:pointer;display:flex;justify-content:space-between;align-items:center">
          <span>My Orders</span><span>&#8250;</span>
        </div>
        <div class="card" onclick="App.navigate('wishlist')" style="cursor:pointer;display:flex;justify-content:space-between;align-items:center">
          <span>Wishlist</span><span>&#8250;</span>
        </div>
        <div class="card" onclick="App.showAppInfo()" style="cursor:pointer;display:flex;justify-content:space-between;align-items:center">
          <span>App Info</span><span>&#8250;</span>
        </div>
      </div>`;
  }

  // ===== Product helpers =====
  function _renderProductCard(p) {
    const emojis = ['💍','📿','💎','⌚','👑','🔮'];
    const emoji = p.emoji || emojis[Math.abs((p.id || 0) % emojis.length)];
    return `
      <div class="product-card" onclick="App.openProduct(${JSON.stringify(p.id)})">
        <div class="product-img">${p.image_url ? `<img src="${p.image_url}" alt="${p.name}" loading="lazy"/>` : emoji}</div>
        <div class="product-info">
          <div class="product-name">${p.name}</div>
          <div class="product-price">RM ${parseFloat(p.price || 0).toFixed(2)}</div>
        </div>
      </div>`;
  }

  function _mockProducts(count = 6) {
    const items = [
      { id: 1, name: 'Gold Ring', price: 450.00 },
      { id: 2, name: 'Diamond Necklace', price: 1200.00 },
      { id: 3, name: 'Pearl Bracelet', price: 320.00 },
      { id: 4, name: 'Emerald Earrings', price: 680.00 },
      { id: 5, name: 'Silver Chain', price: 180.00 },
      { id: 6, name: 'Ruby Pendant', price: 950.00 },
      { id: 7, name: 'Sapphire Ring', price: 780.00 },
      { id: 8, name: 'Gold Bangle', price: 560.00 },
    ];
    return items.slice(0, count);
  }

  // ===== Cart helpers =====
  async function _getCart() {
    try {
      const raw = await NativeBridge.storageGet('cart');
      return raw ? JSON.parse(raw) : [];
    } catch { return []; }
  }

  async function addToCart(product) {
    const cart = await _getCart();
    const existing = cart.find(i => i.id === product.id);
    if (existing) { existing.qty++; } else { cart.push({ ...product, qty: 1 }); }
    await NativeBridge.storageSet('cart', JSON.stringify(cart));
    _updateCartBadge(cart.length);
    showToast(product.name + ' added to cart');
  }

  function _updateCartBadge(count) {
    const badge = document.getElementById('cart-badge');
    badge.textContent = count;
    badge.classList.toggle('hidden', count === 0);
  }

  // ===== Actions =====
  async function openProduct(id) {
    navigate('product', { id });
  }

  async function checkout() {
    showToast('Checkout coming soon');
  }

  async function showAppInfo() {
    try {
      const info = await NativeBridge.getDeviceInfo();
      showToast(`v${info.app_version || '1.0.0'} | ${info.platform || 'Web'}`);
    } catch { showToast('GK Jewels v1.0.0'); }
  }

  // ===== Page events binding =====
  function _bindPageEvents() { /* event delegation handles clicks */ }

  // ===== Register all pages =====
  function _registerPages() {
    registerPage('home', _pageHome);
    registerPage('catalogue', _pageCatalogue);
    registerPage('cart', _pageCart);
    registerPage('profile', _pageProfile);
  }

  // ===== Public =====
  return {
    init,
    navigate,
    goBack,
    toggleMenu,
    openProduct,
    addToCart,
    checkout,
    showAppInfo,
    showToast,
    // Exposed for bridge events
    handleDeepLink,
    handlePushReceived,
    handleUpdateProgress,
  };
})();

// Auto-init when DOM is ready
if (document.readyState === 'loading') {
  document.addEventListener('DOMContentLoaded', () => App.init());
} else {
  App.init();
}
