# 가이드 원문을 블로그 글로 지정: web/guides/<slug>.html 의 canonical 을 블로그 주소로 바꾸고 블로그 링크를 덧붙인다
import re, os, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
BLOG = 'https://popupshield.blogspot.com/2026/12/'
src = open(os.path.join(ROOT, 'tools', 'make_blog_posts.py'), encoding='utf-8').read()
ACTUAL = eval(re.search(r'ACTUAL = (\{.*?\})', src, re.S).group(1))
for slug, real in ACTUAL.items():
    p = os.path.join(ROOT, 'web', 'guides', slug + '.html'); t = open(p, encoding='utf-8').read()
    url = f'{BLOG}{real}.html'
    n = re.sub(r'<link rel="canonical"[^>]*>', f'<link rel="canonical" href="{url}">', t)
    if 'data-blog-link' not in n:
        n = n.replace('<p class="meta">', f'<p class="meta" data-blog-link>이 글은 <a href="{url}">블로그</a>에도 실려 있습니다 · ', 1)
    if n != t: open(p, 'w', encoding='utf-8').write(n); print('updated', slug, '->', url)
