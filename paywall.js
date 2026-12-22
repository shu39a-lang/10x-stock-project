/* v1.3 アプリ内購入(iPhoneアプリの中だけで動く。ウェブ版では何もしない)
   ダウンロード無料 → 14日間無料で全部使える → そのあと1000円の買い切り */
(function () {
  var C = window.Capacitor;
  if (!C || !C.isNativePlatform || !C.isNativePlatform()) return;
  var Store = C.registerPlugin ? C.registerPlugin('TenxStore') : (C.Plugins && C.Plugins.TenxStore);
  if (!Store) return;

  var state = null, busy = false, en = false;
  var T = function (ja, e) { return en ? e : ja; };

  var css = document.createElement('style');
  css.textContent =
    '#tenxPay{position:fixed;inset:0;z-index:2147483000;background:rgba(3,8,20,.96);display:none;' +
    'align-items:center;justify-content:center;padding:24px;font-family:-apple-system,"Hiragino Sans",sans-serif}' +
    '#tenxPay .box{width:100%;max-width:420px;background:#0b1730;border:2px solid #f7c948;border-radius:22px;' +
    'padding:26px 20px;color:#fff;text-align:center;box-shadow:0 0 30px rgba(247,201,72,.25)}' +
    '#tenxPay h2{margin:0 0 6px;font-size:24px;color:#f7c948;letter-spacing:.02em}' +
    '#tenxPay .sub{font-size:15px;line-height:1.6;color:#cfd8ea;margin:10px 0 18px}' +
    '#tenxPay ul{list-style:none;padding:0;margin:0 0 18px;text-align:left;font-size:15px;line-height:1.9}' +
    '#tenxPay button{display:block;width:100%;border:0;border-radius:16px;font-size:18px;font-weight:800;' +
    'padding:16px;margin:10px 0;color:#fff;background:linear-gradient(90deg,#b0102e,#1d3f8f)}' +
    '#tenxPay button.sec{background:transparent;border:1.5px solid #4a5a7a;font-size:15px;padding:12px;color:#cfd8ea}' +
    '#tenxPay button:disabled{opacity:.5}' +
    '#tenxPay .msg{min-height:20px;font-size:14px;color:#ffb3b3;margin-top:6px}' +
    '#tenxPay .note{font-size:12px;color:#8a97b2;line-height:1.6;margin-top:8px}' +
    '#tenxPay .note a{color:#8fb4ff}' +
    '#tenxTrial{position:fixed;left:50%;transform:translateX(-50%);top:calc(env(safe-area-inset-top,0px) + 6px);' +
    'z-index:2147482000;background:#0b1730;border:1.5px solid #f7c948;color:#f7c948;font-size:13px;font-weight:700;' +
    'padding:5px 14px;border-radius:999px;display:none;font-family:-apple-system,"Hiragino Sans",sans-serif}';
  document.head.appendChild(css);

  var wrap = document.createElement('div');
  wrap.id = 'tenxPay';
  wrap.innerHTML = '<div class="box"><h2 id="tpTitle"></h2><div class="sub" id="tpSub"></div><ul id="tpList"></ul>' +
    '<button id="tpMain"></button><button class="sec" id="tpRestore"></button>' +
    '<div class="msg" id="tpMsg"></div><div class="note" id="tpNote"></div></div>';
  var pill = document.createElement('div');
  pill.id = 'tenxTrial';

  function $(id) { return document.getElementById(id); }

  function render() {
    if (!state) return;
    en = !!state.english;
    var plan = state.plan;
    pill.style.display = 'none';
    if (plan === 'unlocked') { wrap.style.display = 'none'; return; }
    if (plan === 'trial') {
      wrap.style.display = 'none';
      pill.textContent = T('無料体験中 あと' + state.daysLeft + '日', 'Free trial: ' + state.daysLeft + (state.daysLeft === 1 ? ' day' : ' days') + ' left');
      pill.style.display = 'block';
      clearTimeout(render.t);
      render.t = setTimeout(function () { pill.style.display = 'none'; }, 6000);
      return;
    }
    var price = state.price || T('1,000円', '¥1,000');
    var first = plan === 'notStarted';
    $('tpTitle').textContent = first ? T('14日間 無料で使えます', 'Free for 14 days')
                                     : T('無料体験は終わりました', 'Your free trial has ended');
    $('tpSub').textContent = first
      ? T('すべての機能を14日間、無料でお試しいただけます。期間が終わっても自動で請求されることはありません。',
          'Try every feature free for 14 days. You will not be charged automatically when the trial ends.')
      : T('続けて使うには、買い切り(1回だけのお支払い)でご購入ください。',
          'To keep using the app, please make a one-time purchase.');
    var items = en
      ? ['Japan & US stock rankings', 'Short / mid / long-term scores', 'Analyze any stock by code', 'Favorites & holdings']
      : ['日本株・米国株のランキング', '短期・中期・長期のスコア', '銘柄コードで分析', 'お気に入り・保有株'];
    $('tpList').innerHTML = items.map(function (s) { return '<li>✓ ' + s + '</li>'; }).join('');
    $('tpMain').textContent = first ? T('無料体験を始める', 'Start free trial')
                                    : T('買い切りで購入 ' + price, 'Buy once ' + price);
    $('tpRestore').textContent = T('購入を復元', 'Restore purchase');
    $('tpNote').innerHTML = (first
      ? T('無料体験のあとは ' + price + ' の買い切りです(月額ではありません)。', 'After the trial: ' + price + ' one-time purchase (not a subscription).')
      : T('買い切りなので、月々の支払いはありません。', 'One-time purchase. No monthly fees.')) +
      '<br><a href="terms.html">' + T('利用規約', 'Terms of Use') + '</a> ・ <a href="privacy.html">' + T('プライバシーポリシー', 'Privacy Policy') + '</a>';
    wrap.style.display = 'flex';
  }

  function setBusy(b) { busy = b; $('tpMain').disabled = b; $('tpRestore').disabled = b; }

  function apply(r) {
    state = r || state;
    $('tpMsg').textContent = (r && r.message) || '';
    render();
  }

  function refresh() {
    Store.status().then(apply).catch(function () {});
  }

  function init() {
    document.body.appendChild(wrap);
    document.body.appendChild(pill);
    $('tpMain').addEventListener('click', function () {
      if (busy || !state) return;
      setBusy(true);
      $('tpMsg').textContent = '';
      var p = state.plan === 'notStarted' ? Store.startTrial() : Store.buy();
      p.then(apply).catch(function () {}).then(function () { setBusy(false); });
    });
    $('tpRestore').addEventListener('click', function () {
      if (busy) return;
      setBusy(true);
      Store.restore().then(apply).catch(function () {}).then(function () { setBusy(false); });
    });
    refresh();
    document.addEventListener('visibilitychange', function () { if (!document.hidden) refresh(); });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})();
