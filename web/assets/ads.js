/*
  광고 설정 — Google AdSense 승인을 받은 뒤 아래 값만 채우면 모든 페이지의 광고 자리(.ad-slot)에 광고가 나옵니다.
  비워 두면 광고 자리는 화면에 보이지 않습니다.

  원칙(이 사이트의 신뢰가 곧 수익입니다):
  - 다운로드 버튼 바로 옆·위에는 광고를 두지 않습니다(가짜 다운로드 버튼으로 오인 → AdSense 정책 위반 소지).
  - 팝업·전면 광고·알림 권한 요청은 쓰지 않습니다. 광고 차단 도구 사이트가 그러면 끝입니다.
*/
(function () {
  var ADSENSE_CLIENT = '';          // 예: 'ca-pub-0000000000000000'
  var DEFAULT_SLOT = '';            // 예: '1234567890' (반응형 디스플레이 광고 단위)

  if (!ADSENSE_CLIENT) return;
  var s = document.createElement('script');
  s.async = true;
  s.src = 'https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=' + ADSENSE_CLIENT;
  s.crossOrigin = 'anonymous';
  document.head.appendChild(s);

  document.querySelectorAll('.ad-slot').forEach(function (box) {
    var slot = box.getAttribute('data-slot') || DEFAULT_SLOT;
    if (!slot) return;
    box.innerHTML = '<span class="ad-label">광고</span>' +
      '<ins class="adsbygoogle" style="display:block" data-ad-client="' + ADSENSE_CLIENT +
      '" data-ad-slot="' + slot + '" data-ad-format="auto" data-full-width-responsive="true"></ins>';
    (window.adsbygoogle = window.adsbygoogle || []).push({});
  });
})();
