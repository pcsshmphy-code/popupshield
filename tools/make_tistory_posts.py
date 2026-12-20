# 티스토리용 글(블로거 글과 다른 구성: Q&A·체크리스트) → docs/tistory/<slug>.html + posts.json
import os, json
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'docs', 'tistory'); os.makedirs(OUT, exist_ok=True)
BLOG = 'https://popupshield.blogspot.com/2026/12/'
FULL = {'ad-popup-causes': 'blog-post', 'chrome-notification-ads': 'achrome-notification-ads', 'remove-bundled-adware': 'blog-post_19',
        'task-scheduler-ads': 'blog-post_310', 'homepage-hijack': 'blog-post_800', 'managed-by-organization': 'blog-post_448',
        'extension-check': 'blog-post_743', 'ad-redirect-domains': 'blog-post_435', 'hosts-file': 'hosts', 'avoid-bundled-install': 'blog-post_471'}
DL = 'https://github.com/pcsshmphy-code/popupshield/releases/latest'
SITE = 'https://pcsshmphy-code.github.io/popupshield/'

BOX = 'background:#f4f7fb;border:1px solid #dbe3ee;border-radius:8px;padding:14px 16px;margin:18px 0;'
TIP = 'background:#fff8e6;border-left:4px solid #e3a400;padding:12px 14px;margin:18px 0;'

def footer(slug):
    return f'''
<p style="{BOX}">더 자세한 설명(표·예시 포함)은 <a href="{BLOG}{FULL[slug]}.html">이 글의 자세한 버전</a>에 정리해 두었습니다.</p>
<div style="background:#14284b;color:#fff;padding:16px 18px;border-radius:10px;margin:22px 0 6px;">
<b>광고팝업차단기 (무료 · Windows)</b><br>
위에서 설명한 항목을 한 번에 검사하고, 백업한 뒤 치료합니다. 설치가 필요 없고 기록을 밖으로 보내지 않습니다.<br><br>
<a href="{DL}" style="display:inline-block;background:#f5b301;color:#14284b;font-weight:bold;padding:8px 14px;border-radius:8px;text-decoration:none;">무료 다운로드</a>
&nbsp;<a href="{SITE}" style="color:#cfe0ff;">사용 방법</a>
</div>'''

P = []
def post(slug, title, tags, body):
    P.append({'slug': slug, 'title': title, 'tags': tags})
    open(os.path.join(OUT, slug + '.html'), 'w', encoding='utf-8').write(body.strip() + '\n' + footer(slug))

post('ad-popup-causes', '광고 창이 계속 뜰 때 원인부터 찾는 체크리스트 (크롬·엣지)', ['광고창', '팝업광고', '크롬', '엣지', '컴퓨터광고'], f'''
<p>광고 창을 없애려면 <b>어디서 나오는 광고인지</b>부터 알아야 합니다. 아래 질문에 차례로 답해 보면 원인이 좁혀집니다. 해당하는 번호의 해결법만 따라 하면 됩니다.</p>

<h2>질문 1. 특정 사이트에서 첫 클릭 때만 새 탭이 열리나요?</h2>
<p>그렇다면 PC 문제가 아니라 <b>그 사이트가 붙인 광고</b>입니다. 사이트를 피하거나 광고 차단 확장(uBlock Origin Lite 등)을 쓰면 됩니다. 치료할 것은 없습니다.</p>

<h2>질문 2. 화면 오른쪽 아래에 알림처럼 뜨나요?</h2>
<p>예전에 어떤 사이트에서 '허용'을 누른 <b>브라우저 알림</b>입니다. 크롬이라면 <code>chrome://settings/content/notifications</code>에서 모르는 사이트를 지우세요.</p>

<h2>질문 3. 보고 있던 쇼핑몰·공공 사이트와 관련된 광고 탭이 저절로 열리나요?</h2>
<p>무료 프로그램을 깔 때 함께 들어온 <b>광고 프로그램</b>일 가능성이 큽니다. 웹사이트는 다른 탭에서 무엇을 보는지 알 수 없지만, PC 프로그램은 알 수 있기 때문입니다.</p>
<ul>
<li>설정 → 앱 → 설치된 앱 → <b>설치 날짜순 정렬</b></li>
<li>설치한 기억이 없는 날씨·온도·바탕화면 도우미 류를 제거</li>
</ul>

<h2>질문 4. 브라우저를 켜지도 않았는데 광고가 열리나요?</h2>
<p>프로그램은 지웠어도 <b>작업 스케줄러의 예약 작업</b>이나 <b>시작 앱</b>이 남은 경우입니다. 작업 관리자(<kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>Esc</kbd>) → 시작 앱 탭부터 보세요.</p>

<h2>질문 5. 크롬을 켜면 항상 이상한 페이지가 먼저 뜨나요?</h2>
<p>시작 페이지 설정, 크롬 바로가기, 또는 크롬 정책이 바뀐 것입니다. 주소창에 <code>chrome://policy</code>를 입력해 직접 넣은 적 없는 항목이 있는지 확인하세요.</p>

<h2>질문 6. 모든 사이트에 같은 광고가 덧붙어 보이나요?</h2>
<p><b>확장 프로그램</b>을 의심하세요. 시크릿 창(<kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>N</kbd>)에서는 광고가 안 보인다면 거의 확실합니다.</p>

<div style="{TIP}"><b>팁.</b> 광고 탭이 열리는 순간 주소창을 보면 <code>/ad/cpc_open.php</code> 같은 중계 주소가 잠깐 지나갑니다. 이런 주소가 보이면 3번(광고 프로그램) 쪽입니다.</div>
''')

post('chrome-notification-ads', '윈도우 오른쪽 아래 "바이러스 발견" 광고 알림, 3분 만에 없애기', ['광고알림', '푸시알림', '크롬알림', '바이러스알림', '엣지'], f'''
<p>"바이러스 5개가 발견되었습니다", "당첨을 축하합니다" 같은 알림이 작업 표시줄 위로 계속 올라온다면 겁먹지 않아도 됩니다. 대부분은 실제 바이러스가 아니라 <b>브라우저 알림 권한</b>을 이용한 광고입니다.</p>

<h2>Q. 왜 브라우저를 닫아도 뜨나요?</h2>
<p>한 번 '허용'을 받은 사이트는 브라우저가 백그라운드에 있는 동안 언제든 알림을 보낼 수 있습니다. 알림 아래쪽에 작게 적힌 <b>사이트 주소</b>가 범인입니다.</p>

<h2>3분 해결 체크리스트</h2>
<ol>
<li><b>크롬</b>: 주소창에 <code>chrome://settings/content/notifications</code> 입력 → '알림을 보낼 수 있음'에서 모르는 사이트 삭제</li>
<li><b>엣지</b>: <code>edge://settings/content/notifications</code> → 허용 목록에서 모르는 사이트 제거</li>
<li><b>웨일</b>: <code>whale://settings/content/notifications</code> → 같은 방법으로 삭제</li>
<li>새 요청이 아예 안 뜨게 하려면 기본값을 '알림을 보낼 수 없음'으로 바꾸고, 메일처럼 꼭 필요한 사이트만 예외로 허용</li>
</ol>

<h2>Q. 어떤 문구에 속기 쉬운가요?</h2>
<ul>
<li>"로봇이 아니면 허용을 누르세요"</li>
<li>"영상을 보려면 허용을 누르세요"</li>
<li>"다운로드를 계속하려면 허용"</li>
</ul>
<p>정상적인 사이트는 내용을 보여 주는 조건으로 알림 허용을 요구하지 않습니다. 이런 문구가 나오면 창을 닫으세요.</p>

<div style="{TIP}"><b>참고.</b> 알림을 지웠는데도 광고 '탭'이 열린다면 알림 문제가 아닙니다. 광고 프로그램이나 예약 작업을 확인해야 합니다.</div>
''')

post('remove-bundled-adware', '나도 모르게 깔린 광고 프로그램, 이렇게 찾아서 지우세요', ['광고프로그램', '애드웨어', '프로그램제거', '광고창', '윈도우'], f'''
<p>설치한 기억이 없는 날씨·온도 표시, 바탕화면 도우미, 검색 도우미가 보인다면 무료 프로그램을 깔 때 <b>함께 설치된 광고 프로그램</b>일 수 있습니다. 설치 화면에서 '동의'를 받은 형태라 백신이 그냥 지나치는 경우가 많습니다.</p>

<h2>이런 점이 보이면 의심하세요</h2>
<ul>
<li>설치 위치가 <code>Program Files</code>가 아니라 사용자 폴더(<code>AppData</code>)</li>
<li>같은 날 같은 시각에 여러 개가 한꺼번에 설치됨</li>
<li>컴퓨터를 켤 때마다 저절로 실행됨</li>
<li>보던 사이트와 관련된 광고 탭이 열림</li>
</ul>

<h2>지우는 순서 (5단계)</h2>
<ol>
<li><b>설정 → 앱 → 설치된 앱</b>에서 설치 날짜순으로 정렬하고, 기억에 없는 프로그램을 제거합니다.</li>
<li><b>작업 관리자 → 시작 앱</b>에서 남은 항목을 '사용 안 함'으로 바꿉니다.</li>
<li><b>작업 스케줄러</b>에서 지운 프로그램 이름이 들어간 작업을 삭제합니다.</li>
<li>파일 탐색기 주소창에 <code>%LOCALAPPDATA%</code>, <code>%APPDATA%</code>를 입력해 남은 폴더를 지웁니다. '사용 중'이면 재부팅 후 다시.</li>
<li><code>chrome://policy</code>에서 직접 넣은 적 없는 팝업 허용·시작 페이지 정책이 있는지 봅니다.</li>
</ol>

<div style="{TIP}"><b>주의.</b> 은행·공공기관 보안 프로그램(공동인증서, 키보드 보안 등)도 사용자 폴더와 시작 앱에 들어 있습니다. 이름이 낯설다고 모두 지우지 말고, 제조사가 금융·보안 회사라면 그대로 두세요.</div>

<h2>다시 안 깔리게 하려면</h2>
<p>Windows 보안 → 앱 및 브라우저 컨트롤 → 평판 기반 보호 → <b>잠재적으로 원치 않는 앱 차단</b>을 켜 두면, Windows가 광고형 설치 파일을 막아 줍니다.</p>
''')

post('task-scheduler-ads', '부팅할 때마다 광고 사이트가 열린다면? 예약 작업 확인법', ['작업스케줄러', '부팅광고', '광고창', '시작프로그램', '윈도우'], f'''
<p>컴퓨터를 켜자마자, 또는 10분·30분마다 같은 광고 사이트가 열린다면 Windows <b>작업 스케줄러</b>에 광고를 여는 예약 작업이 들어 있을 가능성이 큽니다. 광고 프로그램을 지운 뒤에도 이 작업만 남아 있는 경우가 흔합니다.</p>

<h2>Q. 작업 스케줄러는 어디 있나요?</h2>
<p>시작 메뉴에서 "작업 스케줄러"를 검색하거나, <kbd>Win</kbd>+<kbd>R</kbd> → <code>taskschd.msc</code>를 입력합니다. 왼쪽의 <b>작업 스케줄러 라이브러리</b>를 누르면 목록이 나옵니다.</p>

<h2>Q. 어떤 작업이 수상한가요?</h2>
<p>이름보다 <b>'동작' 탭</b>을 보세요. 이름은 Update처럼 평범하게 지을 수 있지만, 하는 일은 숨기기 어렵습니다.</p>
<ul>
<li>크롬·엣지 실행 파일 뒤에 <code>http://</code> 주소가 붙어 있음</li>
<li><code>cmd /c start http…</code>, <code>mshta</code>, <code>wscript</code>, <code>powershell -enc</code></li>
<li>실행 파일이 <code>AppData</code>나 <code>Temp</code> 폴더에 있음</li>
<li>트리거가 "로그온할 때" 또는 "몇 분마다 반복"</li>
</ul>

<h2>안전하게 정리하는 법</h2>
<ol>
<li>작업을 오른쪽 클릭 → <b>내보내기</b>로 백업 파일을 저장합니다.</li>
<li><b>사용 안 함</b>으로 먼저 바꾸고 광고가 멈추는지 봅니다.</li>
<li>멈췄다면 <b>삭제</b>합니다.</li>
</ol>

<div style="{TIP}"><b>지우면 안 되는 것.</b> Microsoft, Google 업데이트, 백신, 프린터, 한글·오피스, 금융 보안 프로그램의 작업. 잘 모르겠으면 삭제 대신 '사용 안 함'으로만 두세요.</div>
''')

post('homepage-hijack', '크롬 시작 페이지가 자꾸 바뀔 때 묻고 답하기', ['크롬시작페이지', '검색엔진변경', '브라우저하이재커', '크롬설정', '크롬'], f'''
<p>크롬을 켤 때마다 모르는 검색 사이트가 열리거나, 검색하면 낯선 사이트를 한 번 거쳐 결과가 나온다면 시작 페이지나 기본 검색엔진이 바뀐 것입니다. 자주 받는 질문 순서로 정리했습니다.</p>

<h2>Q1. 설정에서 바꾸면 되지 않나요?</h2>
<p>먼저 해 보세요. <code>chrome://settings/onStartup</code>에서 모르는 주소를 지우고 '새 탭 페이지 열기'를 고릅니다. 검색엔진은 <code>chrome://settings/searchEngines</code>에서 바꿉니다. 이걸로 끝나면 다행이고, <b>다시 돌아온다면</b> 아래 원인이 있습니다.</p>

<h2>Q2. 설정 화면에 "확장 프로그램에서 제어합니다"라고 나와요</h2>
<p>그 확장이 설정을 붙잡고 있는 것입니다. <code>chrome://extensions</code>에서 해당 확장을 삭제하세요.</p>

<h2>Q3. 설정이 회색으로 잠겨서 바꿀 수가 없어요</h2>
<p><b>크롬 정책</b>으로 강제된 상태입니다. <code>chrome://policy</code>에서 <code>HomepageLocation</code>, <code>RestoreOnStartupURLs</code>, <code>DefaultSearchProviderSearchURL</code> 같은 항목을 확인하세요. 회사·학교 PC가 아닌데 이런 값이 있다면 광고 프로그램이 넣은 것입니다.</p>

<h2>Q4. 바탕화면 아이콘으로 켤 때만 이상해요</h2>
<p>바로가기가 변조된 경우입니다. 아이콘 오른쪽 클릭 → 속성 → <b>대상</b> 칸이 <code>chrome.exe"</code>로 끝나야 정상입니다. 뒤에 주소가 붙어 있으면 지우세요. 작업 표시줄 아이콘은 고정을 풀었다가 다시 고정하는 것이 가장 쉽습니다.</p>

<h2>Q5. 초기화하면 다 해결되나요?</h2>
<p><code>chrome://settings/reset</code>은 시작 페이지·검색엔진·확장 상태를 되돌립니다(즐겨찾기·비밀번호는 유지). 다만 <b>정책(Q3)과 바로가기(Q4)는 초기화로 고쳐지지 않으니</b> 따로 확인해야 합니다.</p>
''')

post('managed-by-organization', '개인 PC인데 "조직에서 관리" 문구가 뜬다면 확인할 것', ['조직에서관리하는브라우저', '크롬정책', '크롬', '레지스트리', '광고프로그램'], f'''
<p>회사나 학교 PC도 아닌데 크롬에 <b>"조직에서 관리하는 브라우저입니다"</b>가 보이면 놀랄 수 있습니다. 이 문구는 PC에 크롬 정책이 하나라도 있으면 나타납니다. 중요한 것은 <b>어떤 정책이 들어 있는지</b>입니다.</p>

<h2>1단계. 무엇이 들어 있는지 보기</h2>
<p>주소창에 <code>chrome://policy</code>를 입력하면 정책 이름과 값이 나옵니다.</p>

<h2>2단계. 괜찮은 것과 수상한 것 구분하기</h2>
<ul>
<li><b>대체로 정상</b>: Adobe·Google 문서 확장 자동 설치, 백신이나 보안 도구가 넣은 알림 차단·주소 차단</li>
<li><b>의심</b>: <code>PopupsAllowedForUrls</code>에 모르는 사이트(팝업 광고를 열어 두려는 것)</li>
<li><b>의심</b>: 시작 페이지·검색 관련 정책에 모르는 주소</li>
<li><b>의심</b>: <code>ExtensionInstallForcelist</code>에 모르는 확장(지워도 다시 깔림)</li>
</ul>

<h2>3단계. 수상한 정책 지우기</h2>
<ol>
<li><kbd>Win</kbd>+<kbd>R</kbd> → <code>regedit</code></li>
<li><code>HKEY_CURRENT_USER\\Software\\Policies\\Google\\Chrome</code>과 <code>HKEY_LOCAL_MACHINE\\SOFTWARE\\Policies\\Google\\Chrome</code>을 엽니다.</li>
<li>지우기 전에 키를 오른쪽 클릭 → <b>내보내기</b>로 백업합니다.</li>
<li>수상한 값만 삭제하고, 크롬을 다시 연 뒤 <code>chrome://policy</code>에서 '정책 새로고침'을 누릅니다.</li>
</ol>

<div style="{TIP}"><b>주의.</b> 회사·학교 PC라면 직접 지우지 말고 전산 담당자에게 물어보세요. 지웠는데 다시 생긴다면 정책을 넣는 프로그램이 아직 남아 있는 것이니 그 프로그램부터 찾아야 합니다.</div>
''')

post('extension-check', '크롬 확장 프로그램이 광고를 넣는지 확인하는 5단계', ['크롬확장프로그램', '광고확장', '크롬', '광고제거', '시크릿창'], f'''
<p>모든 사이트에 같은 배너가 보이거나 검색 결과에 낯선 쇼핑 링크가 끼어든다면, 확장 프로그램이 페이지를 고치고 있을 수 있습니다. 처음엔 멀쩡하던 확장이 주인이 바뀐 뒤 광고를 넣기 시작하는 일도 있습니다.</p>

<h2>1단계. 시크릿 창으로 비교</h2>
<p><kbd>Ctrl</kbd>+<kbd>Shift</kbd>+<kbd>N</kbd>로 시크릿 창을 열어 같은 사이트를 봅니다. 시크릿 창에서는 확장이 기본으로 꺼지므로, 여기서 광고가 없으면 확장이 원인입니다.</p>

<h2>2단계. 확장 목록 열기</h2>
<p>주소창에 <code>chrome://extensions</code>를 입력하고 각 확장의 '세부정보'를 엽니다.</p>

<h2>3단계. 위험 신호 찾기</h2>
<ul>
<li>"모든 웹사이트의 데이터 읽기 및 변경" 권한인데 광고 차단·번역처럼 꼭 필요한 확장이 아님</li>
<li>'관리자가 설치함' 표시가 있거나 삭제 버튼이 없음</li>
<li>웹 스토어가 아닌 곳에서 설치됨</li>
<li>설치한 기억이 없음, '쿠폰·최저가', '이미지 다운로더', 'PDF 변환' 같은 이름</li>
</ul>

<h2>4단계. 하나씩 꺼 보기</h2>
<p>의심 확장의 스위치를 끄고 광고가 사라지는지 봅니다. 사라지면 그 확장이 범인이니 <b>삭제</b>합니다.</p>

<h2>5단계. 다시 깔린다면 정책 확인</h2>
<p>지워도 다시 생기면 다른 프로그램이 강제로 설치하는 것입니다. <code>chrome://policy</code>에서 <code>ExtensionInstallForcelist</code>를 확인하세요.</p>
''')

post('ad-redirect-domains', '광고 창 주소에 utm_source가 보인다면: 광고 경로 읽는 법', ['광고주소', 'utm_source', '광고창원인', '모비온', '광고중계'], f'''
<p>저절로 열린 광고 탭의 주소를 자세히 보면 광고가 <b>어떤 경로로</b> 왔는지 알 수 있습니다. 광고는 보통 '중계 주소'를 한 번 거쳐 광고주 사이트로 넘어가기 때문입니다.</p>

<h2>Q. 주소 끝의 utm_ 값은 무엇인가요?</h2>
<p>광고주가 방문 경로를 집계하려고 붙인 꼬리표입니다. 예를 들어 <code>utm_source=mobon</code>이면 모비온 광고 네트워크를 거쳐 들어왔다는 뜻입니다. 꼬리표만으로는 광고가 사이트에서 왔는지 PC 프로그램에서 왔는지 알 수 없습니다.</p>

<h2>Q. 그럼 무엇을 보면 구별되나요?</h2>
<p>중계 주소 안에 아래 값이 들어 있는지 보세요.</p>
<ul>
<li><code>domain=</code> 뒤에 <b>내가 보던 사이트 주소</b></li>
<li><code>browser=</code> 뒤에 <b>브라우저 종류</b></li>
<li><code>guid=</code> 뒤에 <b>설치 식별값</b></li>
</ul>
<p>예: <code>…/ad/cpc_open.php?domain=…&amp;browser=chrome&amp;guid=…</code><br>
웹사이트는 내가 다른 탭에서 무엇을 보는지 알 수 없습니다. 그런데 주소에 그 정보가 들어 있다면, <b>PC에 설치된 프로그램이 연 광고</b>라는 강한 증거입니다.</p>

<h2>방문 기록으로 확인하는 법</h2>
<ol>
<li><kbd>Ctrl</kbd>+<kbd>H</kbd>로 방문 기록을 엽니다.</li>
<li>검색 칸에 <code>cpc_open</code>, <code>icover</code>, <code>servlet/drc</code>를 차례로 넣어 봅니다.</li>
<li>내가 PC를 쓰지 않은 시각에도 기록이 많다면 광고 프로그램을 의심합니다.</li>
</ol>

<div style="{TIP}"><b>응급처치.</b> 중계 주소를 막으면 광고 탭이 열려도 광고 사이트까지 가지 못합니다. 하지만 중계 주소는 바뀔 수 있으니, 원인 프로그램을 지우는 것이 먼저입니다.</div>
''')

post('hosts-file', 'hosts 파일, 일반 사용자도 안전하게 확인하는 방법', ['hosts파일', '파밍', '윈도우', '보안', '사이트접속오류'], f'''
<p>hosts 파일은 "이 주소는 이 서버로 연결하라"를 PC 안에서 정해 두는 작은 메모장 파일입니다. 인터넷 주소록(DNS)보다 먼저 쓰이기 때문에, 누군가 이 파일을 고치면 <b>주소를 정확히 입력해도 가짜 사이트로</b> 연결될 수 있습니다.</p>

<h2>이럴 때 확인해 보세요</h2>
<ul>
<li>은행·포털 화면이 평소와 조금 다르고, 보안카드 번호 전체 같은 이상한 정보를 요구함</li>
<li>백신이나 Windows 업데이트 사이트만 열리지 않음</li>
<li>특정 사이트만 계속 접속이 안 됨</li>
</ul>

<h2>여는 방법</h2>
<ol>
<li>시작 메뉴에서 <b>메모장</b>을 오른쪽 클릭 → <b>관리자 권한으로 실행</b></li>
<li>파일 → 열기 → <code>C:\\Windows\\System32\\drivers\\etc\\hosts</code> (파일 형식: 모든 파일)</li>
</ol>

<h2>정상과 이상 구별</h2>
<ul>
<li><b>정상</b>: <code>#</code>으로 시작하는 설명 줄, <code>127.0.0.1 localhost</code></li>
<li><b>해 없음</b>: <code>0.0.0.0 광고주소</code> (광고 차단 도구가 넣는 차단 줄)</li>
<li><b>매우 위험</b>: 은행·포털·메일 주소를 모르는 IP로 연결하는 줄 → 바로 지우고, 그동안 금융 정보를 입력했다면 은행에 신고</li>
<li><b>위험</b>: 백신·업데이트 주소를 막는 줄</li>
</ul>

<h2>되돌리는 법</h2>
<ol>
<li>파일을 바탕화면에 <code>hosts.bak</code>으로 복사해 백업합니다.</li>
<li>의심 줄을 지우거나 앞에 <code>#</code>을 붙이고 저장합니다.</li>
<li>명령 프롬프트에서 <code>ipconfig /flushdns</code>를 실행합니다.</li>
</ol>
<div style="{TIP}">저장이 안 되면 메모장을 관리자 권한으로 열지 않은 것입니다. 고쳤는데 다시 바뀐다면 PC에 hosts를 고치는 프로그램이 남아 있으니 전체 검사가 필요합니다.</div>
''')

post('avoid-bundled-install', '무료 프로그램 설치 화면에서 꼭 확인할 4곳', ['무료프로그램', '끼워설치', '광고프로그램예방', '설치주의', '윈도우보안'], f'''
<p>광고 프로그램은 대부분 사용자가 직접 찾아 깐 것이 아닙니다. 동영상 플레이어, 압축 프로그램, PDF 변환기 같은 무료 프로그램을 설치할 때 <b>슬쩍 같이 들어옵니다</b>. 설치 화면 네 곳만 확인하면 대부분 막을 수 있습니다.</p>

<h2>① 받는 곳: 공식 사이트인가?</h2>
<p>검색 결과 맨 위 '광고' 링크나 자료실 사이트는 원래 설치 파일을 자체 설치 도우미로 감싸 다른 프로그램을 끼워 넣기도 합니다. <b>프로그램 이름 + 공식</b>으로 검색해 제작사 사이트에서 받으세요.</p>

<h2>② 설치 방식: '빠른 설치'를 누르려고 하나?</h2>
<p>'빠른 설치(권장)' 대신 <b>'사용자 지정 설치'</b>를 고르세요. 추가 프로그램 체크박스는 대개 사용자 지정 화면에만 보입니다.</p>

<h2>③ 작은 글씨: 이런 문구가 있나?</h2>
<ul>
<li>"○○도 함께 설치합니다", "추천 프로그램", "제휴 프로그램"</li>
<li>"시작 페이지를 ○○로 설정", "기본 검색을 ○○로 변경"</li>
<li>미리 체크된 동의 상자</li>
<li>'다음'처럼 생긴 <b>거부(Decline)</b> 버튼 — 눌러도 원래 프로그램 설치는 계속됩니다</li>
</ul>

<h2>④ 설치 직후: 같은 시각에 깔린 게 있나?</h2>
<p>설치가 끝나면 설정 → 앱 → 설치된 앱을 <b>설치 날짜순</b>으로 정렬해 보세요. 방금 깐 것 말고 같은 시각에 들어온 프로그램이 있으면 바로 지웁니다.</p>

<div style="{TIP}"><b>한 번만 켜 두면 좋은 설정.</b> Windows 보안 → 앱 및 브라우저 컨트롤 → 평판 기반 보호 → <b>잠재적으로 원치 않는 앱 차단</b>(앱 차단·다운로드 차단 모두 체크).</div>
''')

json.dump(P, open(os.path.join(OUT, 'posts.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
for p in P: print(p['slug'], len(open(os.path.join(OUT, p['slug'] + '.html'), encoding='utf-8').read()), p['title'])
