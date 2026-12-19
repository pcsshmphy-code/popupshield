// 광고팝업차단기 Windows 앱 (2단계: 단일 실행 파일)
// 검사·치료 엔진(PopupShield.ps1)은 exe 안에 리소스로 들어 있다. 실행 시 %LOCALAPPDATA%\PopupShield에 풀고,
// powershell.exe를 따로 띄우지 않고 앱 프로세스 안의 PowerShell 런스페이스에서 실행한다. 결과는 -JsonOut으로 받는다.
// C# 5 / .NET Framework 4.x (Windows 10·11 기본 탑재) — 별도 런타임 설치 없이 실행된다.
using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Management.Automation;
using System.Management.Automation.Runspaces;
using System.Reflection;
using System.Security.Principal;
using System.Text;
using System.Threading.Tasks;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace PopupShield
{
    public class Finding
    {
        public string Key, Category, Severity, SeverityLabel, Title, Detail, Advice, FixType, FixLabel, Result;
        public bool Recommended, NeedsAdmin;
    }

    public class MainForm : Form
    {
        readonly string enginePath;
        readonly string dataRoot = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "PopupShield");
        readonly bool isAdmin;
        string lastReport, startupError;

        ListView list;
        TextBox detail, log;
        Label status, summary;
        FlowLayoutPanel buttons;
        Button btnScan, btnFix, btnAll, btnProtect, btnGuard, btnState, btnRestore, btnOff, btnReport, btnElevate;
        ProgressBar busy;

        public MainForm()
        {
            isAdmin = new WindowsPrincipal(WindowsIdentity.GetCurrent()).IsInRole(WindowsBuiltInRole.Administrator);
            enginePath = EnsureEngine();

            Text = "광고팝업차단기";
            try { Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath); } catch { Icon = SystemIcons.Shield; }
            Font = new Font("Malgun Gothic", 9.5f);
            ClientSize = new Size(1100, 720);
            MinimumSize = new Size(820, 560);
            StartPosition = FormStartPosition.CenterScreen;
            BackColor = Color.FromArgb(246, 248, 251);

            // 머리 띠
            var header = new Panel { Dock = DockStyle.Top, Height = 64, BackColor = Color.FromArgb(31, 59, 99) };
            var title = new Label { Text = "광고팝업차단기", ForeColor = Color.White, Font = new Font("Malgun Gothic", 15f, FontStyle.Bold), AutoSize = true, Location = new Point(18, 8) };
            status = new Label { ForeColor = Color.FromArgb(214, 226, 243), AutoSize = true, Location = new Point(20, 38) };
            header.Controls.Add(title); header.Controls.Add(status);

            // 버튼 줄
            buttons = new FlowLayoutPanel { Dock = DockStyle.Top, Height = 52, Padding = new Padding(12, 10, 12, 4), WrapContents = false, AutoScroll = true };
            btnScan    = MakeButton("검사", "아무것도 바꾸지 않고 광고 원인을 찾습니다.", (s, e) => RunScan());
            btnFix     = MakeButton("선택 항목 치료", "체크한 항목만 백업 후 치료합니다.", (s, e) => RunFixSelected());
            btnAll     = MakeButton("원클릭 전체 조치", "검사·권장 치료·보호·실시간 감시를 한 번에 합니다.", (s, e) => RunAll());
            btnProtect = MakeButton("보호 켜기", "알림 광고·광고 중계 주소 차단 등 재발 방지 설정을 켭니다.", (s, e) => RunSimple("보호 켜기", "Protect"));
            btnGuard   = MakeButton("실시간 감시", "로그온할 때마다 광고 창·광고 프로그램을 감시합니다.", (s, e) => RunSimple("실시간 감시 설치", "InstallGuard"));
            btnState   = MakeButton("상태", "보호·감시 상태를 확인합니다.", (s, e) => RunSimple("상태 확인", "Status"));
            btnRestore = MakeButton("되돌리기", "치료한 항목을 원래대로 돌립니다.", (s, e) => RunRestore());
            btnOff     = MakeButton("보호 끄기", "이 프로그램이 바꾼 정책·hosts를 되돌리고 감시를 끕니다.", (s, e) => RunOff());
            btnReport  = MakeButton("보고서", "마지막 검사 보고서를 엽니다.", (s, e) => OpenReport());
            btnElevate = MakeButton("관리자로 실행", "hosts·모든 사용자 항목까지 치료하려면 관리자 권한이 필요합니다.", (s, e) => Elevate());
            btnAll.BackColor = Color.FromArgb(240, 180, 41); btnAll.Font = new Font(Font, FontStyle.Bold);
            if (isAdmin) btnElevate.Visible = false;

            summary = new Label { Dock = DockStyle.Top, Height = 30, Padding = new Padding(16, 6, 0, 0), Text = "[검사]를 눌러 시작하세요. 처음이라면 [원클릭 전체 조치]를 권장합니다." };

            // 결과 목록
            list = new ListView { Dock = DockStyle.Fill, View = View.Details, CheckBoxes = true, FullRowSelect = true, HideSelection = false, BorderStyle = BorderStyle.None };
            list.Columns.Add("등급", 64); list.Columns.Add("분류", 130); list.Columns.Add("내용", 520); list.Columns.Add("조치", 280);
            list.SelectedIndexChanged += (s, e) => ShowDetail();
            list.ItemChecked += (s, e) => UpdateFixButton();

            detail = new TextBox { Dock = DockStyle.Fill, Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Vertical, BorderStyle = BorderStyle.None, BackColor = Color.White };
            log = new TextBox { Dock = DockStyle.Fill, Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Both, WordWrap = false, BorderStyle = BorderStyle.None, BackColor = Color.FromArgb(29, 36, 51), ForeColor = Color.FromArgb(220, 226, 236), Font = new Font("Consolas", 9f) };

            var tabs = new TabControl { Dock = DockStyle.Fill };
            var t1 = new TabPage("선택한 항목 자세히"); t1.Controls.Add(detail);
            var t2 = new TabPage("진행 기록"); t2.Controls.Add(log);
            tabs.TabPages.Add(t1); tabs.TabPages.Add(t2);

            var split = new SplitContainer { Dock = DockStyle.Fill, Orientation = Orientation.Horizontal, SplitterDistance = 380 };
            split.Panel1.Controls.Add(list); split.Panel2.Controls.Add(tabs);

            busy = new ProgressBar { Dock = DockStyle.Bottom, Height = 6, Style = ProgressBarStyle.Marquee, Visible = false };

            Controls.Add(split); Controls.Add(summary); Controls.Add(buttons); Controls.Add(header); Controls.Add(busy);
            Load += (s, e) => { split.SplitterDistance = (int)(split.Height * 0.6); };

            status.Text = (isAdmin ? "관리자 권한으로 실행 중" : "일반 권한으로 실행 중 — hosts 차단·모든 사용자 항목 치료는 [관리자로 실행] 필요")
                + (enginePath == null ? "   ⚠ 검사 엔진을 준비하지 못함: " + startupError : "");
            UpdateFixButton();
        }

        Button MakeButton(string text, string tip, EventHandler click)
        {
            var b = new Button { Text = text, AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink, MinimumSize = new Size(0, 32), Margin = new Padding(0, 0, 6, 0), FlatStyle = FlatStyle.System, Padding = new Padding(8, 0, 8, 0) };
            b.Click += click;
            new ToolTip().SetToolTip(b, tip);
            buttons.Controls.Add(b);
            return b;
        }

        // exe에 들어 있는 엔진을 %LOCALAPPDATA%\PopupShield\PopupShield.ps1로 풀어 둔다(내용이 같으면 그대로).
        // 실시간 감시(예약 작업)도 이 파일을 쓰므로 앱과 감시가 항상 같은 버전이 된다.
        string EnsureEngine()
        {
            try
            {
                byte[] bytes;
                using (var s = Assembly.GetExecutingAssembly().GetManifestResourceStream("PopupShield.Engine.ps1"))
                {
                    if (s == null) { startupError = "exe에 엔진 리소스가 없음"; return null; }
                    var ms = new MemoryStream(); s.CopyTo(ms); bytes = ms.ToArray();
                }
                Directory.CreateDirectory(dataRoot);
                string target = Path.Combine(dataRoot, "PopupShield.ps1");
                if (!File.Exists(target) || !File.ReadAllBytes(target).SequenceEqual(bytes)) File.WriteAllBytes(target, bytes);
                // exe 옆에 사용자가 고친 예외·차단 목록이 있으면 엔진 폴더로 복사
                foreach (var f in new[] { "allowlist.txt", "notify_allow.txt", "block_domains.txt" })
                {
                    string src = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, f);
                    if (File.Exists(src)) File.Copy(src, Path.Combine(dataRoot, f), true);
                }
                return target;
            }
            catch (Exception ex) { startupError = ex.Message; return null; }
        }

        // ───────── 엔진 실행 (앱 프로세스 안의 PowerShell 런스페이스) ─────────
        // kv: 매개변수 이름, 값 쌍. 값이 null이면 스위치 매개변수.
        async Task RunEngine(string caption, params object[] kv)
        {
            if (enginePath == null) { MessageBox.Show(this, "검사 엔진을 준비하지 못했습니다: " + startupError, Text); return; }
            SetBusy(true, caption);
            Log("\r\n■ " + caption + "  (" + DateTime.Now.ToString("HH:mm:ss") + ")\r\n");
            await Task.Run(() =>
            {
                try
                {
                    using (var rs = RunspaceFactory.CreateRunspace(InitialSessionState.CreateDefault()))
                    {
                        rs.ApartmentState = System.Threading.ApartmentState.STA;   // 엔진이 WScript.Shell COM을 씀
                        rs.Open();
                        using (var ps = PowerShell.Create())
                        {
                            ps.Runspace = rs;
                            // 이 앱 프로세스 안에서만 스크립트 실행 허용(시스템 정책은 바꾸지 않음)
                            ps.AddCommand("Set-ExecutionPolicy").AddParameter("Scope", "Process").AddParameter("ExecutionPolicy", "Bypass").AddParameter("Force");
                            ps.Invoke();
                            ps.Commands.Clear();

                            ps.AddCommand(enginePath);
                            for (int i = 0; i + 1 < kv.Length; i += 2)
                            {
                                if (kv[i + 1] == null) ps.AddParameter((string)kv[i]);
                                else ps.AddParameter((string)kv[i], kv[i + 1]);
                            }
                            ps.AddParameter("NoOpen");
                            ps.Streams.Information.DataAdded += (s, e) => Log(Convert.ToString(((PSDataCollection<InformationRecord>)s)[e.Index].MessageData) + "\r\n");
                            ps.Streams.Warning.DataAdded += (s, e) => Log("주의: " + ((PSDataCollection<WarningRecord>)s)[e.Index].Message + "\r\n");
                            ps.Streams.Error.DataAdded += (s, e) => Log("! " + ((PSDataCollection<ErrorRecord>)s)[e.Index].ToString() + "\r\n");
                            ps.Invoke();
                        }
                    }
                }
                catch (Exception ex) { Log("실행 실패: " + ex.Message + "\r\n"); }
            });
            SetBusy(false, null);
        }

        void SetBusy(bool on, string caption)
        {
            busy.Visible = on;
            foreach (Control c in buttons.Controls) c.Enabled = !on;
            list.Enabled = !on;
            if (on) summary.Text = caption + " 중입니다… (보통 10~30초)";
            else UpdateFixButton();
            UseWaitCursor = on;
        }

        void Log(string s)
        {
            if (log.InvokeRequired) { log.BeginInvoke(new Action<string>(Log), s); return; }
            log.AppendText(s);
        }

        string NewJsonPath() { return Path.Combine(Path.GetTempPath(), "PopupShield_" + Guid.NewGuid().ToString("N") + ".json"); }

        // ───────── 동작 ─────────
        async void RunScan()
        {
            string json = NewJsonPath();
            await RunEngine("검사", "Mode", "Scan", "JsonOut", json);
            LoadResults(json, "검사 완료");
        }

        async void RunFixSelected()
        {
            var keys = list.CheckedItems.Cast<ListViewItem>().Select(i => ((Finding)i.Tag).Key).ToList();
            if (keys.Count == 0) return;
            var names = list.CheckedItems.Cast<ListViewItem>().Select(i => "• " + ((Finding)i.Tag).Title).Take(12);
            if (MessageBox.Show(this, "다음 " + keys.Count + "개 항목을 치료합니다. 모두 백업되며 [되돌리기]로 복원할 수 있습니다.\r\n\r\n" + string.Join("\r\n", names), "치료 확인",
                    MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;
            string keyFile = Path.Combine(Path.GetTempPath(), "PopupShield_keys_" + Guid.NewGuid().ToString("N") + ".txt");
            File.WriteAllLines(keyFile, keys, new UTF8Encoding(false));
            string json = NewJsonPath();
            await RunEngine("선택 항목 치료", "Mode", "Clean", "FixKeyFile", keyFile, "JsonOut", json);
            TryDelete(keyFile);
            LoadResults(json, "치료 완료 — 브라우저를 모두 닫았다가 다시 여세요");
        }

        async void RunAll()
        {
            if (MessageBox.Show(this, "검사 → 권장 항목 치료 → 보호 켜기 → 실시간 감시 설치를 한 번에 진행합니다.\r\n치료한 항목은 모두 백업되어 되돌릴 수 있습니다.", "원클릭 전체 조치",
                    MessageBoxButtons.OKCancel, MessageBoxIcon.Information) != DialogResult.OK) return;
            string json = NewJsonPath();
            await RunEngine("원클릭 전체 조치", "Mode", "All", "Auto", null, "JsonOut", json);
            LoadResults(json, "완료 — 브라우저를 모두 닫았다가 다시 여세요");
        }

        async void RunSimple(string caption, string mode)
        {
            await RunEngine(caption, "Mode", mode);
            summary.Text = caption + " 완료 — 자세한 내용은 [진행 기록] 탭을 보세요.";
            ShowLogTab();
        }

        async void RunOff()
        {
            if (MessageBox.Show(this, "이 프로그램이 켠 브라우저 정책·hosts 차단을 되돌리고 실시간 감시를 끕니다. 계속할까요?", "보호 끄기",
                    MessageBoxButtons.OKCancel, MessageBoxIcon.Warning) != DialogResult.OK) return;
            await RunEngine("보호 끄기", "Mode", "Unprotect");
            await RunEngine("실시간 감시 제거", "Mode", "RemoveGuard");
            summary.Text = "보호를 껐습니다. 브라우저를 다시 열면 적용됩니다.";
            ShowLogTab();
        }

        async void RunRestore()
        {
            string q = Path.Combine(dataRoot, "Quarantine");
            var sessions = Directory.Exists(q)
                ? new DirectoryInfo(q).GetDirectories().Where(d => !d.Name.EndsWith("_restored") && File.Exists(Path.Combine(d.FullName, "manifest.json")))
                    .OrderByDescending(d => d.Name).ToList()
                : new List<DirectoryInfo>();
            if (sessions.Count == 0) { MessageBox.Show(this, "되돌릴 치료 기록이 없습니다.", "되돌리기"); return; }
            string id = PickSession(sessions);
            if (id == null) return;
            await RunEngine("되돌리기", "Mode", "Restore", "RestoreId", id);
            summary.Text = "되돌리기 완료 — [검사]로 현재 상태를 다시 확인하세요.";
            ShowLogTab();
        }

        string PickSession(List<DirectoryInfo> sessions)
        {
            var ser = new JavaScriptSerializer();
            using (var dlg = new Form { Text = "되돌릴 치료 기록 선택", ClientSize = new Size(620, 360), StartPosition = FormStartPosition.CenterParent, Font = Font, MinimizeBox = false, MaximizeBox = false })
            {
                var lb = new ListBox { Dock = DockStyle.Fill, IntegralHeight = false };
                foreach (var d in sessions)
                {
                    int n = 0; string first = "";
                    try
                    {
                        var arr = ser.DeserializeObject(File.ReadAllText(Path.Combine(d.FullName, "manifest.json"), Encoding.UTF8)) as object[];
                        if (arr != null) { n = arr.Length; var f0 = arr.Length > 0 ? arr[0] as Dictionary<string, object> : null; if (f0 != null && f0.ContainsKey("Desc")) first = Convert.ToString(f0["Desc"]); }
                    }
                    catch { }
                    lb.Items.Add(new KeyValuePair<string, string>(d.Name, d.Name + "   (" + n + "개)   " + first));
                }
                lb.DisplayMember = "Value"; lb.SelectedIndex = 0;
                var ok = new Button { Text = "되돌리기", Dock = DockStyle.Bottom, Height = 36, DialogResult = DialogResult.OK };
                dlg.Controls.Add(lb); dlg.Controls.Add(ok); dlg.AcceptButton = ok;
                if (dlg.ShowDialog(this) != DialogResult.OK || lb.SelectedItem == null) return null;
                return ((KeyValuePair<string, string>)lb.SelectedItem).Key;
            }
        }

        void OpenReport()
        {
            string r = lastReport;
            if (string.IsNullOrEmpty(r) || !File.Exists(r))
            {
                string dir = Path.Combine(dataRoot, "Reports");
                if (Directory.Exists(dir)) r = new DirectoryInfo(dir).GetFiles("*.html").OrderByDescending(f => f.LastWriteTime).Select(f => f.FullName).FirstOrDefault();
            }
            if (r == null) { MessageBox.Show(this, "아직 보고서가 없습니다. [검사]를 먼저 실행하세요.", Text); return; }
            Process.Start(new ProcessStartInfo(r) { UseShellExecute = true });
        }

        void Elevate()
        {
            try
            {
                Process.Start(new ProcessStartInfo(Application.ExecutablePath) { UseShellExecute = true, Verb = "runas" });
                Close();
            }
            catch { /* 사용자가 UAC에서 '아니요'를 누름 */ }
        }

        // ───────── 결과 표시 ─────────
        void LoadResults(string json, string doneText)
        {
            if (!File.Exists(json)) { summary.Text = "결과를 받지 못했습니다 — [진행 기록] 탭을 확인하세요."; ShowLogTab(); return; }
            Dictionary<string, object> root;
            try { root = (Dictionary<string, object>)new JavaScriptSerializer { MaxJsonLength = int.MaxValue }.DeserializeObject(File.ReadAllText(json, Encoding.UTF8)); }
            catch (Exception ex) { summary.Text = "결과를 읽지 못했습니다: " + ex.Message; return; }
            finally { TryDelete(json); }

            lastReport = Str(root, "Report");
            var items = new List<Finding>();
            var arr = root.ContainsKey("Findings") ? root["Findings"] as object[] : null;
            if (arr != null)
                foreach (var o in arr.OfType<Dictionary<string, object>>())
                    items.Add(new Finding
                    {
                        Key = Str(o, "Key"), Category = Str(o, "Category"), Severity = Str(o, "Severity"), SeverityLabel = Str(o, "SeverityLabel"),
                        Title = Str(o, "Title"), Detail = Str(o, "Detail"), Advice = Str(o, "Advice"), FixType = Str(o, "FixType"),
                        FixLabel = Str(o, "FixLabel"), Result = Str(o, "Result"), Recommended = Bool(o, "Recommended"), NeedsAdmin = Bool(o, "NeedsAdmin")
                    });

            list.BeginUpdate(); list.Items.Clear();
            foreach (var f in items)
            {
                string action = !string.IsNullOrEmpty(f.Result) ? f.Result
                    : !string.IsNullOrEmpty(f.FixType) ? f.FixLabel + (f.Recommended ? " (권장)" : "") + (f.NeedsAdmin && !isAdmin ? " · 관리자 필요" : "")
                    : "안내 참고";
                var it = new ListViewItem(new[] { f.SeverityLabel, f.Category, f.Title, action }) { Tag = f };
                it.UseItemStyleForSubItems = false;
                it.SubItems[0].ForeColor = SevColor(f.Severity);
                it.SubItems[0].Font = new Font(list.Font, FontStyle.Bold);
                if (f.Result == "조치 완료") it.SubItems[3].ForeColor = Color.FromArgb(24, 128, 56);
                bool canFix = !string.IsNullOrEmpty(f.FixType) && string.IsNullOrEmpty(f.Result) && !(f.NeedsAdmin && !isAdmin);
                it.Checked = canFix && f.Recommended;
                if (!canFix) it.ForeColor = Color.Gray;
                list.Items.Add(it);
            }
            list.EndUpdate();

            int high = items.Count(f => f.Severity == "High"), mid = items.Count(f => f.Severity == "Medium");
            summary.Text = doneText + "   ·   위험 " + high + " · 주의 " + mid + " · 전체 " + items.Count
                + (items.Any(f => f.NeedsAdmin && !isAdmin && string.IsNullOrEmpty(f.Result)) ? "   ·   일부 항목은 [관리자로 실행] 후 치료할 수 있습니다" : "");
            var notes = root.ContainsKey("Notes") ? root["Notes"] as object[] : null;
            if (notes != null && notes.Length > 0) Log(string.Join("\r\n", notes.Select(Convert.ToString)) + "\r\n");
            if (list.Items.Count > 0) list.Items[0].Selected = true;
            UpdateFixButton();
        }

        void ShowDetail()
        {
            if (list.SelectedItems.Count == 0) { detail.Text = ""; return; }
            var f = (Finding)list.SelectedItems[0].Tag;
            var sb = new StringBuilder();
            sb.AppendLine("[" + f.SeverityLabel + "] " + f.Title).AppendLine();
            sb.AppendLine((f.Detail ?? "").Replace("\n", "\r\n")).AppendLine();
            if (!string.IsNullOrEmpty(f.Advice)) sb.AppendLine("💡 " + f.Advice);
            if (!string.IsNullOrEmpty(f.FixType)) sb.AppendLine("조치: " + f.FixLabel + (f.NeedsAdmin ? " (관리자 권한 필요)" : ""));
            if (!string.IsNullOrEmpty(f.Result)) sb.AppendLine("결과: " + f.Result);
            detail.Text = sb.ToString();
        }

        void UpdateFixButton()
        {
            // 치료할 수 없는 항목(안내용·관리자 필요)은 체크를 풀어 둔다
            foreach (ListViewItem it in list.CheckedItems.Cast<ListViewItem>().ToList())
            {
                var f = (Finding)it.Tag;
                if (string.IsNullOrEmpty(f.FixType) || !string.IsNullOrEmpty(f.Result) || (f.NeedsAdmin && !isAdmin)) it.Checked = false;
            }
            int n = list.CheckedItems.Count;
            btnFix.Text = n > 0 ? "선택 항목 치료 (" + n + ")" : "선택 항목 치료";
            btnFix.Enabled = n > 0 && !busy.Visible;
        }

        void ShowLogTab()
        {
            var tabs = log.Parent.Parent as TabControl;
            if (tabs != null) tabs.SelectedIndex = 1;
        }

        static Color SevColor(string s)
        {
            switch (s)
            {
                case "High": return Color.FromArgb(197, 34, 31);
                case "Medium": return Color.FromArgb(178, 106, 0);
                case "Low": return Color.FromArgb(26, 115, 232);
                default: return Color.Gray;
            }
        }
        static string Str(Dictionary<string, object> d, string k) { object v; return d.TryGetValue(k, out v) && v != null ? Convert.ToString(v) : null; }
        static bool Bool(Dictionary<string, object> d, string k) { object v; return d.TryGetValue(k, out v) && v is bool && (bool)v; }
        static void TryDelete(string p) { try { File.Delete(p); } catch { } }
    }

    static class Program
    {
        [STAThread]
        static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.Run(new MainForm());
        }
    }
}
