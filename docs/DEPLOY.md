# 광고팝업차단기 출시 순서

웹사이트를 공개하고, 광고 수익을 붙이고, 프로그램을 믿고 받을 수 있게 만드는 순서입니다. 계정을 만들거나 결제하는 단계는 직접 하셔야 합니다. 각 단계 옆에 예상 비용과 시간을 적었습니다. 서비스 화면과 가격은 바뀔 수 있으니 진행할 때 각 사이트의 안내를 확인하세요.

## 가장 빠른 길: GitHub 무료 출시 (비용 0원, 명령 한 줄)

도메인·가입 없이 바로 공개하는 방법입니다. 이 PC의 git에 저장된 GitHub 로그인을 써서 저장소(소스), Releases(zip), GitHub Pages(웹사이트)를 한 번에 만듭니다.
```
powershell -ExecutionPolicy Bypass -File tools\publish_github.ps1
```
- 사이트 주소: `https://pcsshmphy-code.github.io/popupshield/` (설정은 `configure_site.ps1`로 이미 넣어 둠). 문의는 GitHub 이슈 게시판으로 받습니다.
- 버전을 올린 뒤 같은 명령을 다시 실행하면 사이트와 새 Release가 함께 갱신됩니다.
- 한계: `github.io` 주소에서는 AdSense를 신청할 수 없습니다. 광고 수익을 붙일 때 아래 1~4단계(도메인 → 연결 → AdSense)를 진행하세요. GitHub Pages에도 사용자 지정 도메인을 연결할 수 있어 Cloudflare로 옮기지 않아도 됩니다.

## 0. 올리기 전 준비 (10분)

1. 배포 파일을 최신으로 만듭니다.
   ```
   app\build.bat
   powershell -ExecutionPolicy Bypass -File tools\make_release.ps1
   ```
2. 도메인과 문의 메일을 사이트 전체에 한 번에 넣습니다(표준 주소, sitemap, robots, 개인정보처리방침 연락처). 개인 메일보다 새로 만든 문의 전용 메일을 권합니다.
   ```
   powershell -ExecutionPolicy Bypass -File tools\configure_site.ps1 -Domain adpopup.kr -Contact help@adpopup.kr
   ```
   여러 번 실행해도 안전합니다. 끝에 남은 자리표시가 있으면 알려 줍니다.

## 1. 도메인 사기 (1~3만 원/년, 10분)

AdSense는 **직접 소유한 도메인**에서만 신청할 수 있습니다. `*.pages.dev`나 `*.github.io` 같은 무료 주소로는 신청할 수 없으므로 도메인이 필요합니다.
- 국내: 가비아, 후이즈 등 (`.kr`, `.com`)
- 해외: Cloudflare Registrar (원가 판매, 다음 단계와 연결이 쉬움)
- 이름은 검색어가 들어간 짧은 것이 유리합니다. 예: 광고창제거, adpopup, popupshield

## 2. 웹사이트 올리기 — Cloudflare Pages (무료, 20분)

git을 몰라도 되는 **폴더 직접 업로드** 방식입니다.
1. Cloudflare 계정을 만들고 대시보드에서 **Workers & Pages → 만들기 → Pages → 에셋 업로드(Direct Upload)**를 고릅니다.
2. 프로젝트 이름을 정하고 `web` 폴더를 통째로 끌어다 놓은 뒤 **배포**를 누릅니다. `프로젝트이름.pages.dev` 주소로 바로 열립니다.
3. **사용자 지정 도메인**에서 1번에서 산 도메인을 연결합니다. 도메인을 다른 곳에서 샀다면 그곳의 DNS 설정에 Cloudflare가 알려 주는 값을 넣습니다.
4. 이후 수정할 때는 같은 화면에서 **새 배포 만들기 → web 폴더 다시 업로드**를 합니다.

**명령 한 줄로 올리기(추천)**: Node.js가 설치되어 있으면 `tools\deploy_site.bat`을 실행합니다. 처음 한 번은 브라우저가 열려 Cloudflare 로그인을 요청합니다(직접 로그인). 그다음부터는 같은 명령으로 바로 다시 올라갑니다. 프로젝트 이름을 바꾸려면 `tools\deploy_site.bat 원하는이름`.

대안: GitHub Pages도 무료입니다. 저장소에 `web` 폴더 내용을 올리고 Settings → Pages에서 켜면 됩니다. git을 쓰신다면 이쪽도 좋습니다.

> 다운로드 zip(약 100 KB)도 같은 사이트에서 함께 제공됩니다. 소스 공개를 원하면 GitHub 저장소를 만들고 **Releases**에 zip과 `docs\RELEASE_NOTES_1.1.0.md` 내용을 올리세요. 라이선스는 `LICENSE`(MIT)로 준비해 두었습니다. 오픈소스로 공개하면 SignPath Foundation의 무료 코드 서명을 신청할 수 있습니다(5번 참고).

## 3. 검색에 나오게 하기 (무료, 30분)

한국 검색 유입은 네이버 비중이 크므로 두 곳 모두 등록합니다.
소유 확인을 'HTML 태그' 방식으로 할 때는 태그의 content 값만 넣고 다시 올리면 됩니다: `tools\configure_site.ps1 -GoogleVerify 값 -NaverVerify 값` → `tools\deploy_site.bat`.
1. **Google Search Console**: 도메인을 추가하고 소유 확인(DNS 레코드 또는 HTML 태그)을 한 뒤, **Sitemaps**에 `sitemap.xml`을 제출합니다.
2. **네이버 서치어드바이저**: 사이트를 등록하고 소유 확인(HTML 태그 또는 파일)을 한 뒤, **요청 → 사이트맵 제출**에 `sitemap.xml`을 제출합니다.
3. 등록 후 검색에 반영되기까지 보통 몇 주가 걸립니다.

## 4. 광고 붙이기 — Google AdSense (무료, 심사 수일~수주)

1. AdSense에 가입하고 사이트(도메인)를 추가합니다.
2. 사이트 연결 단계에서 받은 ca-pub 번호를 넣고 다시 올립니다. ads.txt, 모든 페이지의 AdSense 코드가 한 번에 들어갑니다.
   ```
   powershell -ExecutionPolicy Bypass -File tools\configure_site.ps1 -AdsenseClient ca-pub-본인번호
   tools\deploy_site.bat
   ```
3. 승인 전에는 광고 단위를 만들 수 없습니다. 승인 메일을 받으면 **광고 → 광고 단위 기준 → 디스플레이 광고**에서 반응형 광고 단위를 하나 만들고 슬롯 번호를 받아 넣습니다. 모든 페이지의 광고 자리에 광고가 나옵니다.
   ```
   powershell -ExecutionPolicy Bypass -File tools\configure_site.ps1 -AdsenseClient ca-pub-본인번호 -AdsenseSlot 슬롯번호
   tools\deploy_site.bat
   ```
4. 심사에서 떨어지는 흔한 이유는 "콘텐츠 부족"입니다. 가이드 글은 지금 10편입니다. 떨어지면 글을 더 늘리고 2~4주 뒤 다시 신청하세요.

**지켜야 할 원칙**: 다운로드 버튼 근처에는 광고를 두지 않습니다(이미 그렇게 배치함). 팝업·전면 광고·알림 권한 요청은 쓰지 않습니다. 광고 차단 도구 사이트가 광고로 사용자를 괴롭히면 신뢰를 잃습니다.

## 5. 프로그램을 믿고 받게 하기

새로 배포된 exe는 다운로드한 사람에게 Windows의 **"Windows의 PC 보호"(SmartScreen)** 경고가 뜹니다. 백신이 hosts 수정이나 프로세스 종료 같은 동작을 오탐할 수도 있습니다.

| 방법 | 비용 | 효과 |
|---|---|---|
| **백신사 오탐 신고(배포 직후 필수)** | 무료 | Microsoft Security Intelligence 사이트의 파일 제출(Submit a file)에 "오탐(incorrectly detected)"으로 제출합니다. 안랩·이스트시큐리티에도 오탐 신고 창구가 있습니다. |
| **코드 서명 인증서(OV)** | 연 수십만 원 | 게시자 이름이 표시되고, 다운로드가 쌓이면 SmartScreen 경고가 사라집니다. 요즘은 인증서를 USB 토큰이나 클라우드 서명으로만 발급하므로 발급 방식도 확인하세요. |
| **Microsoft Store 등록** | 개인 개발자 등록비는 최근 무료로 바뀐 것으로 알려짐(확인 필요) | Store에서 받으면 SmartScreen 경고가 없습니다. 다만 이 앱은 관리자 권한(hosts 수정)이 필요하므로 Store 정책상 MSIX 포장이 가능한지, 일반 설치 파일(exe/msi) 등록이 나은지 따져 봐야 합니다. |

권장 순서: 먼저 **오탐 신고만 하고 무료로 공개** → 다운로드가 생기면 **코드 서명** → 수요가 확인되면 **Store**.

## 6. 법적·운영상 주의

- **업체 이름 표기**: 가이드 글과 앱은 관찰된 사실(설치 위치, 자동 실행 방식)만 적고 "광고 프로그램" 같은 중립적인 표현을 씁니다. 업체가 정정을 요청하면 근거를 확인한 뒤 빠르게 반영하세요. 판정 기준을 공개하는 페이지를 하나 두면 분쟁 대응에 도움이 됩니다.
- **개인정보**: 프로그램은 방문 기록을 PC 안에서만 읽습니다. 이 원칙을 바꾸는 기능(통계 전송, 업데이트 확인 등)을 넣으면 개인정보처리방침을 먼저 고쳐야 합니다.
- **소속 기관**: 기관 이메일이나 장비로 운영하거나 수익을 내는 경우 소속 기관의 겸직·영리활동 규정을 확인하세요.

## 버전을 올릴 때마다

1. `PopupShield.ps1`의 `$Script:Version`을 올립니다.
2. `app\build.bat`을 실행합니다(엔진이 exe에 다시 들어감).
3. `tools\make_release.ps1`을 실행합니다(zip, 해시, 다운로드 페이지 갱신).
4. `tools\deploy_site.bat`으로 `web` 폴더를 다시 올립니다.
5. 새 exe로 오탐 신고를 다시 합니다(파일이 바뀌면 평판이 새로 시작됨).
