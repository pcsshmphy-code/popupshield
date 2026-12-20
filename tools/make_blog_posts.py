# Convert web/guides/*.html into Blogger-ready post bodies (docs/blog/<slug>.html + posts.json)
import re, json, os, html, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = os.path.join(ROOT, 'web', 'guides'); OUT = os.path.join(ROOT, 'docs', 'blog')
BLOG = sys.argv[1] if len(sys.argv) > 1 else 'https://popupshield.blogspot.com/2026/12/'
SITE = 'https://pcsshmphy-code.github.io/popupshield/'
DL = 'https://github.com/pcsshmphy-code/popupshield/releases/latest'
ORDER = ['ad-popup-causes','chrome-notification-ads','remove-bundled-adware','task-scheduler-ads','homepage-hijack',
         'managed-by-organization','extension-check','ad-redirect-domains','hosts-file','avoid-bundled-install']
LABELS = {'ad-popup-causes':['광고 창','크롬','엣지'],'chrome-notification-ads':['알림 광고','크롬'],
          'remove-bundled-adware':['광고 프로그램','제거'],'task-scheduler-ads':['작업 스케줄러','광고 프로그램'],
          'homepage-hijack':['시작 페이지','크롬'],'managed-by-organization':['크롬 정책','크롬'],
          'extension-check':['확장 프로그램','크롬'],'ad-redirect-domains':['광고 중계 주소'],
          'hosts-file':['hosts 파일','차단'],'avoid-bundled-install':['끼워 설치','예방']}
S = {
 'note': 'background:#eef4ff;border-left:4px solid #2f6fdf;padding:12px 16px;margin:16px 0;border-radius:6px;',
 'note warn': 'background:#fff6e5;border-left:4px solid #e39b00;padding:12px 16px;margin:16px 0;border-radius:6px;',
 'note ok': 'background:#eaf8ef;border-left:4px solid #1f9d55;padding:12px 16px;margin:16px 0;border-radius:6px;',
 'toc': 'background:#f6f7f9;border:1px solid #e2e5ea;padding:12px 16px;margin:16px 0;border-radius:6px;',
}
TBL = 'border-collapse:collapse;width:100%;margin:16px 0;'
CELL = 'border:1px solid #d9dde3;padding:8px 10px;vertical-align:top;text-align:left;'
TH = CELL + 'background:#f0f2f5;'
CODE = 'background:#f2f3f5;padding:1px 5px;border-radius:4px;font-family:Consolas,monospace;font-size:0.92em;'
KBD = 'border:1px solid #c9ced6;border-bottom-width:2px;padding:0 5px;border-radius:4px;font-family:Consolas,monospace;font-size:0.9em;'
# 실제 게시된 주소가 슬러그와 다른 글(블로거가 첫 게시 때 정한 주소를 바꾸지 못함)
ACTUAL = {'ad-popup-causes': 'blog-post', 'chrome-notification-ads': 'achrome-notification-ads', 'remove-bundled-adware': 'blog-post_19', 'task-scheduler-ads': 'blog-post_310', 'homepage-hijack': 'blog-post_800', 'managed-by-organization': 'blog-post_448', 'extension-check': 'blog-post_743', 'ad-redirect-domains': 'blog-post_435', 'hosts-file': 'hosts', 'avoid-bundled-install': 'blog-post_471'}
posts = []
for slug in ORDER:
    src = open(os.path.join(G, slug + '.html'), encoding='utf-8').read()
    title = html.unescape(re.search(r'<h1>(.*?)</h1>', src, re.S).group(1).strip())
    desc = html.unescape(re.search(r'<meta name="description" content="([^"]*)"', src).group(1))
    body = re.search(r'<p class="meta">.*?</p>(.*)</article>', src, re.S).group(1)
    body = re.sub(r'\s*<div class="ad-slot"[^>]*></div>', '', body)
    for cls, st in sorted(S.items(), key=lambda kv: -len(kv[0])):
        body = body.replace(f'<div class="{cls}">', f'<div style="{st}">')
    body = body.replace('<table>', f'<table style="{TBL}">').replace('<th>', f'<th style="{TH}">').replace('<td>', f'<td style="{CELL}">')
    body = body.replace('<code>', f'<code style="{CODE}">').replace('<kbd>', f'<kbd style="{KBD}">')
    def link(m):
        h = m.group(1)
        if h.startswith('#') or h.startswith('http'): return f'href="{h}"'
        if h in ('../', './', ''): return f'href="{SITE}"' if h == '../' else 'href="/"'
        if h == '../privacy.html': return f'href="{SITE}privacy.html"'
        mm = re.match(r'([a-z0-9\-]+)\.html(#.*)?$', h)
        if mm and mm.group(1) in ORDER: return f'href="{BLOG}{ACTUAL.get(mm.group(1), mm.group(1))}.html{mm.group(2) or ""}"'
        raise SystemExit(f'unknown link {h} in {slug}')
    body = re.sub(r'href="([^"]*)"', link, body)
    left = re.findall(r'class="[^"]*"', body)
    if left: raise SystemExit(f'leftover class {left} in {slug}')
    body = body.strip() + f'''

<div style="background:#14284b;color:#fff;padding:18px 20px;margin:28px 0 8px;border-radius:10px;">
<b style="font-size:1.1em;">광고팝업차단기 — 무료 Windows 도구</b><br>
광고 창을 띄우는 프로그램·알림·예약 작업·바로가기 변조를 한 번에 검사하고, 백업한 뒤 치료합니다. 설치가 필요 없고 기록을 밖으로 보내지 않습니다.<br><br>
<a href="{DL}" style="display:inline-block;background:#f5b301;color:#14284b;font-weight:bold;padding:9px 16px;border-radius:8px;text-decoration:none;">무료 다운로드</a>
&nbsp;<a href="{SITE}" style="color:#cfe0ff;">사용 방법 보기</a>
</div>'''
    open(os.path.join(OUT, slug + '.html'), 'w', encoding='utf-8').write(body)
    posts.append({'slug': slug, 'title': title, 'description': desc, 'labels': ['해결 가이드'] + LABELS[slug]})
json.dump(posts, open(os.path.join(OUT, 'posts.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('\n'.join(f"{p['slug']}: {p['title']} ({len(open(os.path.join(OUT, p['slug']+'.html'),encoding='utf-8').read())}B)" for p in posts))
