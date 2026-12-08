using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Win32;

public sealed class SetupWindow : Form
{
    private const string GrokBotDownload = "https://grok.com/bot/download";

    private Color background = Color.FromArgb(23, 22, 42);
    private Color card = Color.FromArgb(38, 37, 64);
    private Color indigo = Color.FromArgb(49, 44, 94);
    private Color ink = Color.FromArgb(245, 246, 251);
    private Color muted = Color.FromArgb(203, 203, 224);
    private Color teal = Color.FromArgb(82, 222, 200);
    private Color accent = Color.FromArgb(248, 215, 77);
    private Color accentInk = Color.FromArgb(23, 22, 42);
    private Color border = Color.FromArgb(105, 101, 155);

    private static readonly string[] RunModes = { "hardware", "full", "apps", "utilities", "hardware-vlc", "drivers", "repair", "privacy" };
    private static readonly string[] ModeNames = { "Hardware scan only", "Full PC setup", "Choose apps", "VLC, 7-Zip and HWiNFO",
        "Hardware scan + VLC", "Driver review", "Repair Windows", "Privacy and debloat" };
    private static readonly string[] ModeDetails = {
        "Read device specs, controllers and installed drivers. This does not change the PC.",
        "Creates a restore point when it can, then checks updates, scans with Defender, applies preferences and installs the gaming bundle. Speccy is not included.",
        "Check the list, then run. Only checked apps are installed. Nothing starts checked. If none are checked, app install is skipped.",
        "Creates a restore point when it can, then installs or updates VLC, 7-Zip and HWiNFO.",
        "Creates a restore point when it can, scans hardware, and installs or updates VLC.",
        "Searches Windows Update for matching drivers, then lets you review the list. This does not install drivers.",
        "Creates a restore point when it can, then runs DISM with local sources and checks protected files.",
        "Creates a restore point when it can, then applies privacy defaults, your selected tweaks and optional app removal."
    };
    private static readonly string[] TweakIds = { "extensions","hidden","dark","endtask","verbose","classic","copilot","gamemode","fullscreen","mouse" };
    private static readonly string[,] AppChoices = {
        { "Steam", "Game launcher", "Valve.Steam" },
        { "Epic Games Launcher", "Game launcher", "EpicGames.EpicGamesLauncher" },
        { "Discord", "Voice and chat", "Discord.Discord" },
        { "Minecraft Launcher", "Official launcher via Microsoft Store", "9PGW18NPBZV5" },
        { "Prism Launcher", "Minecraft Java modpacks and instances", "PrismLauncher.PrismLauncher" },
        { "Vortex", "Nexus Mods manager for supported games", "NexusMods.Vortex" },
        { "OBS Studio", "Recording and streaming", "OBSProject.OBSStudio" },
        { "Firefox", "Web browser", "Mozilla.Firefox" },
        { "Spotify", "Music and podcasts", "Spotify.Spotify" },
        { "LibreOffice", "Documents, spreadsheets and slides", "TheDocumentFoundation.LibreOffice" },
        { "Notepad++", "Plain text and configuration files", "Notepad++.Notepad++" },
        { "VLC", "Media player", "VideoLAN.VLC" },
        { "7-Zip", "Compressed files", "7zip.7zip" },
        { "HWiNFO", "Hardware monitoring", "REALiX.HWiNFO" },
        { "Bitwarden", "Password manager", "Bitwarden.Bitwarden" },
        { "Tailscale", "Private network", "Tailscale.Tailscale" },
        { "NVDA", "Screen reader. Installs only if you check it", "NVAccess.NVDA" }
    };
    private static readonly string[] TweakNames = { "Show file extensions","Show hidden files and folders","Use Windows dark mode",
        "Add End Task to the taskbar","Show detailed startup and shutdown messages","Try the classic right-click menu",
        "Disable Windows Copilot and remove the optional Store app","Disable Game Mode","Disable fullscreen optimizations preference",
        "Disable mouse acceleration" };
    private static readonly Regex Ansi = new Regex(@"\[[0-?]*[ -/]*[@-~]");
    private static readonly Regex ProgressLine = new Regex(
        @"^\[[#-]{10}\]\s+(\d{1,3})%\s+ETA\s+(\d{2}:\d{2}:\d{2})\s+(.*)$");

    private readonly string batchPath;
    private readonly string powershellPath;
    private readonly string bundleDigest;
    private readonly ProgressTrack track;
    private readonly ConcurrentQueue<string> output = new ConcurrentQueue<string>();
    private readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
    private readonly LiveLabel status = new LiveLabel();
    private readonly LiveLabel percent = new LiveLabel();
    private readonly LiveLabel eta = new LiveLabel();
    private readonly LiveLabel pcSpecs = new LiveLabel();
    private readonly LiveLabel temperatures = new LiveLabel();
    private readonly LiveLabel modeDetail = new LiveLabel();
    private readonly RichTextBox log = new RichTextBox();
    private readonly ComboBox mode = new ComboBox();
    private readonly Button start = new Button();
    private readonly Button report = new Button();
    private readonly Button review = new Button();
    private readonly Button undo = new Button();
    private readonly Button preview = new Button();
    private readonly Button options = new Button();
    private readonly Button sensors = new Button();
    private readonly Button csv = new Button();
    private readonly Button contrast = new Button();
    private readonly Button grok = new Button();
    private readonly HashSet<string> tweaks = new HashSet<string>();
    private Process worker;
    private WorkerLog elevatedLog;
    private Process overview;
    private string overviewPath;
    private string runFolder;
    private string reportPath;
    private string driverPath;
    private string undoPath;
    private string undoDigest;
    private string sensorPath;
    private string sensorHelp = "HWiNFO waiting for live data";
    private readonly Panel appPicker = new Panel();
    private readonly CheckedListBox appList = new CheckedListBox();
    private readonly ComboBox appGroup = new ComboBox();
    private readonly CheckBox protectBox = new CheckBox();
    private readonly List<string> pickerIds = new List<string>();
    private readonly List<string> pickerGroups = new List<string>();
    private string userReportPath;
    private bool reportOffered;
    private string runningMode;
    private bool ranCurrentMode;
    private bool workerStarted;
    private bool overviewStarted;
    private bool contrastOn;
    private bool liveDashboard = true;
    private int announcedBucket = -1;
    private int completed;
    private int closedStreams;
    private DateTime lastSensorRead;
    private DateTime lastProgressAt;
    private DateTime? workerExitedAt;

    public static void Run(string batchPath, string powershellPath, string bundleDigest)
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException);
        Application.ThreadException += delegate(object sender, ThreadExceptionEventArgs args) {
            CrashLog.Write(args.Exception);
        };
        AppDomain.CurrentDomain.UnhandledException += delegate(object sender, UnhandledExceptionEventArgs args) {
            CrashLog.Write(args.ExceptionObject as Exception);
        };
        Application.Run(new SetupWindow(batchPath, powershellPath, bundleDigest));
    }

    internal SetupWindow(string batchPath, string powershellPath, string bundleDigest)
    {
        this.batchPath = batchPath;
        this.powershellPath = powershellPath;
        this.bundleDigest = bundleDigest;
        track = new ProgressTrack(teal, indigo);
        SuspendLayout();
        AutoScaleMode = AutoScaleMode.None;
        Font = new Font("Segoe UI", 12F);
        AutoScaleDimensions = new SizeF(96F, 96F);
        AutoScaleMode = AutoScaleMode.Dpi;
        Text = "PC Ready Kit";
        AccessibleName = "PC Ready Kit";
        AccessibleDescription = "Set up. Tune up. Game on. by COGI Industries. Gaming PC setup and repair for Windows.";
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(960, 680);
        ForeColor = ink;
        BackColor = background;

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 6, Tag = "plain" };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 112F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 156F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 132F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 92F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 112F));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        Controls.Add(layout);

        var header = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 4, Margin = Padding.Empty,
            Padding = new Padding(16, 6, 16, 2), BackColor = indigo, Tag = "header"
        };
        header.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        header.RowStyles.Add(new RowStyle(SizeType.Percent, 34F));
        header.RowStyles.Add(new RowStyle(SizeType.Percent, 22F));
        header.RowStyles.Add(new RowStyle(SizeType.Percent, 22F));
        header.RowStyles.Add(new RowStyle(SizeType.Percent, 22F));
        header.Controls.Add(new Label {
            Text = "PC Ready Kit", Dock = DockStyle.Fill, Margin = Padding.Empty,
            ForeColor = ink, Font = new Font(Font.FontFamily, 20F, FontStyle.Bold),
            AccessibleName = "PC Ready Kit"
        }, 0, 0);
        header.Controls.Add(new Label {
            Text = "Set up. Tune up. Game on.", Dock = DockStyle.Fill, Margin = Padding.Empty,
            ForeColor = muted, Tag = "muted", AccessibleName = "Set up. Tune up. Game on."
        }, 0, 1);
        header.Controls.Add(new Label {
            Text = "by COGI Industries", Dock = DockStyle.Fill, Margin = Padding.Empty,
            ForeColor = muted, Tag = "muted", AccessibleName = "by COGI Industries"
        }, 0, 2);
        header.Controls.Add(new Label {
            Text = "Gaming PC setup and repair for Windows", Dock = DockStyle.Fill, Margin = Padding.Empty,
            ForeColor = muted, Tag = "muted", AccessibleName = "Gaming PC setup and repair for Windows"
        }, 0, 3);
        layout.Controls.Add(header, 0, 0);

        var dashboard = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 2,
            Margin = new Padding(12, 8, 12, 4), Padding = new Padding(10, 6, 8, 4),
            BackColor = card, Tag = "card"
        };
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 300F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.Absolute, 52F));
        pcSpecs.Dock = DockStyle.Fill;
        pcSpecs.AutoEllipsis = true;
        pcSpecs.AccessibleDescription = "CPU, graphics, motherboard and memory reported by Windows.";
        pcSpecs.SetText("Reading Windows hardware information...", "Reading Windows hardware information...", false);
        dashboard.Controls.Add(pcSpecs, 0, 0);
        temperatures.Tag = "accent";
        temperatures.Dock = DockStyle.Fill;
        temperatures.AutoEllipsis = false;
        temperatures.AutoSize = false;
        temperatures.AccessibleDescription = "CPU and GPU temperatures when a sensor feed is connected.";
        temperatures.SetText(sensorHelp, sensorHelp, false);
        dashboard.Controls.Add(temperatures, 1, 0);
        var sensorButtons = new FlowLayoutPanel {
            Dock = DockStyle.Fill, WrapContents = false, Margin = Padding.Empty, Tag = "card"
        };
        sensorButtons.Controls.Add(AddButton(sensors, "Install / connect &HWiNFO", "Install or connect HWiNFO",
            "Installs HWiNFO if needed and reads its shared memory sensor feed.", ConnectMonitor));
        sensorButtons.Controls.Add(AddButton(csv, "Use CS&V log", "Use CSV log",
            "Reads temperatures from an HWiNFO CSV log on a local drive.", ConnectSensors));
        sensors.TabIndex = 0;
        csv.TabIndex = 1;
        dashboard.Controls.Add(sensorButtons, 0, 1);
        dashboard.SetColumnSpan(sensorButtons, 2);
        layout.Controls.Add(dashboard, 0, 1);

        var modePanel = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2,
            Padding = new Padding(12, 0, 12, 0), Margin = Padding.Empty, Tag = "plain"
        };
        modePanel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        modePanel.RowStyles.Add(new RowStyle(SizeType.Absolute, 96F));
        modePanel.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        var actionRow = new FlowLayoutPanel {
            Dock = DockStyle.Fill, WrapContents = true, Margin = Padding.Empty,
            Padding = new Padding(0, 4, 0, 0)
        };
        var modeLabel = new Label {
            Text = "Run &mode", AutoSize = false, Size = new Size(112, 36),
            Margin = new Padding(0, 8, 6, 0), TextAlign = ContentAlignment.MiddleLeft,
            UseMnemonic = true, TabIndex = 2
        };
        actionRow.Controls.Add(modeLabel);
        mode.Width = 236;
        mode.Margin = new Padding(0, 6, 8, 0);
        mode.DropDownStyle = ComboBoxStyle.DropDownList;
        mode.BackColor = card;
        mode.ForeColor = ink;
        mode.AccessibleName = "Run mode";
        mode.TabIndex = 3;
        mode.Items.AddRange(ModeNames);
        actionRow.Controls.Add(mode);
        actionRow.Controls.Add(AddButton(options, "Windows &tweaks", "Windows tweaks",
            "Choose optional Windows tweaks for Full PC setup or Privacy and debloat.", delegate { ChooseTweaks(); }));
        options.TabIndex = 4;
        actionRow.Controls.Add(AddButton(preview, "&Preview changes", "Preview changes",
            "Shows privacy and Windows preference changes without applying them.", delegate { StartSetup("preview", ""); }));
        preview.TabIndex = 5;
        actionRow.Controls.Add(AddButton(contrast, "Hi&gh contrast", "High contrast",
            "Switches this window to high contrast black, white and yellow.", ToggleContrast));
        contrast.TabIndex = 6;
        modePanel.Controls.Add(actionRow, 0, 0);
        modeDetail.Dock = DockStyle.Fill;
        modeDetail.Tag = "muted";
        modeDetail.AutoEllipsis = true;
        modeDetail.AccessibleDescription = "What the selected run mode does.";
        modePanel.Controls.Add(modeDetail, 0, 1);
        layout.Controls.Add(modePanel, 0, 2);

        var progressCard = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 3,
            Margin = new Padding(12, 4, 12, 4), Padding = new Padding(10, 4, 10, 4),
            BackColor = card, Tag = "card"
        };
        progressCard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 42F));
        progressCard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 58F));
        progressCard.RowStyles.Add(new RowStyle(SizeType.Absolute, 32F));
        progressCard.RowStyles.Add(new RowStyle(SizeType.Absolute, 22F));
        progressCard.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        percent.Dock = DockStyle.Fill;
        percent.Font = new Font(Font.FontFamily, 16F, FontStyle.Bold);
        percent.Tag = "accent";
        percent.AccessibleDescription = "Setup progress percent";
        eta.Dock = DockStyle.Fill;
        eta.Tag = "muted";
        eta.TextAlign = ContentAlignment.MiddleRight;
        eta.AccessibleDescription = "Estimated time remaining";
        status.Dock = DockStyle.Fill;
        status.TextAlign = ContentAlignment.MiddleLeft;
        status.AutoEllipsis = true;
        status.AccessibleRole = AccessibleRole.StatusBar;
        status.AccessibleDescription = "Current setup status. Screen readers are notified when this changes.";
        track.Dock = DockStyle.Fill;
        track.Margin = Padding.Empty;
        track.TabIndex = 7;
        progressCard.Controls.Add(percent, 0, 0);
        progressCard.Controls.Add(eta, 1, 0);
        progressCard.Controls.Add(track, 0, 1);
        progressCard.SetColumnSpan(track, 2);
        progressCard.Controls.Add(status, 0, 2);
        progressCard.SetColumnSpan(status, 2);
        layout.Controls.Add(progressCard, 0, 3);

        var buttons = new FlowLayoutPanel {
            Dock = DockStyle.Fill, WrapContents = true, AutoScroll = true,
            Padding = new Padding(12, 4, 8, 4), Margin = Padding.Empty
        };
        AddButton(start, "&Run", "Run", "Runs the selected mode.", RunSelectedMode);
        start.TabIndex = 8;
        AddButton(report, "&Open report", "Open report", "Opens the setup report in Notepad.", OpenReport).Enabled = false;
        report.TabIndex = 9;
        AddButton(review, "Review &drivers", "Review drivers",
            "Opens matching Windows Update drivers so you can choose which to install.", ReviewDrivers).Enabled = false;
        review.TabIndex = 10;
        AddButton(undo, "&Undo settings", "Undo settings",
            "Restores registry values from the most recent backup.", UndoSettings).Enabled = false;
        undo.TabIndex = 11;
        var updates = AddButton(new Button(), "&Windows Update", "Windows Update",
            "Opens Windows Update settings.", delegate { OpenCommand("ms-settings:windowsupdate", ""); });
        updates.TabIndex = 12;
        var controllers = AddButton(new Button(), "Game &Controllers", "Game Controllers",
            "Opens the Game Controllers control panel.", delegate {
                OpenCommand(Path.Combine(Environment.SystemDirectory, "control.exe"), "joy.cpl");
            });
        controllers.TabIndex = 13;
        AddButton(grok, "Gro&k Bot", "Grok Bot",
            "Opens " + GrokBotDownload + " in the browser. Setup does not install Grok Bot.", OpenGrokBot);
        grok.TabIndex = 14;
        buttons.Controls.AddRange(new Control[] { start, report, review, undo, updates, controllers, grok });
        layout.Controls.Add(buttons, 0, 4);

        BuildAppPicker();
        var workArea = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2,
            Margin = new Padding(12, 0, 12, 8)
        };
        workArea.RowStyles.Add(new RowStyle(SizeType.Absolute, 44F));
        workArea.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        protectBox.Text = "Turn on System Protection for C: if it is off";
        protectBox.Dock = DockStyle.Fill;
        protectBox.AccessibleName = "Turn on System Protection for drive C if it is off";
        protectBox.AccessibleDescription = "Unchecked. When checked, a setup that changes this PC may turn System Protection on for drive C before creating a restore point.";
        protectBox.TabIndex = 16;
        workArea.Controls.Add(protectBox, 0, 0);
        var body = new Panel { Dock = DockStyle.Fill };
        log.Dock = DockStyle.Fill;
        log.Margin = Padding.Empty;
        log.ReadOnly = true;
        log.DetectUrls = false;
        log.BorderStyle = BorderStyle.None;
        log.BackColor = card;
        log.ForeColor = ink;
        log.Font = new Font("Consolas", 12F);
        log.ScrollBars = RichTextBoxScrollBars.Vertical;
        log.AccessibleName = "Setup log";
        log.AccessibleDescription = "Setup output. Move here to read lines written during a run.";
        log.TabIndex = 15;
        log.TabStop = true;
        appPicker.Dock = DockStyle.Fill;
        appPicker.Visible = false;
        body.Controls.Add(log);
        body.Controls.Add(appPicker);
        workArea.Controls.Add(body, 0, 1);
        layout.Controls.Add(workArea, 0, 5);

        mode.SelectedIndexChanged += delegate {
            if (mode.SelectedIndex < 0) { return; }
            var detail = ModeDetails[mode.SelectedIndex];
            modeDetail.SetText(detail, detail, true);
            mode.AccessibleDescription = detail;
            start.AccessibleDescription = "Runs " + ModeNames[mode.SelectedIndex] + ". " + detail;
            ranCurrentMode = false;
            UpdateRunLabel();
            ShowAppPicker(RunModes[mode.SelectedIndex] == "apps" && !workerStarted);
        };
        mode.SelectedIndex = 0;

        timer.Interval = 150;
        timer.Tick += delegate { OnTimer(); };
        Shown += delegate {
            if (liveDashboard) { BeginOverview(); }
            if (!IsDisposed) { timer.Start(); }
        };
        FormClosing += delegate(object sender, FormClosingEventArgs e) {
            if (workerStarted && worker != null && e.CloseReason == CloseReason.UserClosing)
            {
                e.Cancel = true;
                status.SetText("Setup is still running. Keep this window open.",
                    "Setup is still running. Keep this window open.", true);
            }
        };
        FormClosed += delegate { SystemEvents.UserPreferenceChanged -= SystemPreferenceChanged; };
        SystemEvents.UserPreferenceChanged += SystemPreferenceChanged;
        log.Text = "Choose a run mode and click Run.";
        ShowProgress(0, "Waiting to start", "");
        MinimumSize = SizeFromClientSize(ClientSize);
        ResumeLayout(true);
        ApplyTheme();
    }

    protected override void Dispose(bool disposing)
    {
        if (disposing)
        {
            SystemEvents.UserPreferenceChanged -= SystemPreferenceChanged;
            timer.Stop();
            ReleaseProcess(ref worker, ref workerStarted, false);
            ReleaseProcess(ref overview, ref overviewStarted, false);
            timer.Dispose();
        }
        base.Dispose(disposing);
    }

    private void OnTimer()
    {
        try
        {
            if (workerStarted) { UpdateSetup(); }
            UpdateDashboard();
        }
        catch (InvalidOperationException)
        {
            timer.Stop();
            workerStarted = false;
            overviewStarted = false;
            ShowProgress(completed, "PC Ready Kit lost track of a Windows process. See the log.", "ETA unavailable");
            log.AppendText("A Windows process was already closed." + Environment.NewLine);
        }
    }

    private static bool TryReadProcess(Process process, out bool exited, out int exitCode)
    {
        exited = false;
        exitCode = 0;
        if (process == null) { return false; }
        try
        {
            exited = process.HasExited;
            if (exited) { exitCode = process.ExitCode; }
            return true;
        }
        catch (InvalidOperationException) { return false; }
        catch (Win32Exception) { return false; }
    }

    private void ReleaseProcess(ref Process process, ref bool started, bool restartTimer)
    {
        timer.Stop();
        var current = process;
        process = null;
        started = false;
        if (current != null)
        {
            try { current.Dispose(); }
            catch (InvalidOperationException) { }
            catch (Win32Exception) { }
        }
        if (restartTimer && !IsDisposed) { timer.Start(); }
    }

    private void SystemPreferenceChanged(object sender, UserPreferenceChangedEventArgs e)
    {
        if (e.Category != UserPreferenceCategory.Accessibility && e.Category != UserPreferenceCategory.Color) { return; }
        if (IsDisposed || !IsHandleCreated) { return; }
        try { BeginInvoke(new Action(ApplyTheme)); }
        catch (InvalidOperationException) { }
    }

    private bool ContrastActive()
    {
        return contrastOn || SystemInformation.HighContrast;
    }

    private void ApplyTheme()
    {
        var system = SystemInformation.HighContrast;
        var on = ContrastActive();
        if (system)
        {
            background = SystemColors.Window;
            card = SystemColors.Window;
            indigo = SystemColors.Control;
            ink = SystemColors.WindowText;
            muted = SystemColors.WindowText;
            teal = SystemColors.Highlight;
            accent = SystemColors.Highlight;
            accentInk = SystemColors.HighlightText;
            border = SystemColors.WindowFrame;
        }
        else if (on)
        {
            background = Color.Black;
            card = Color.Black;
            indigo = Color.Black;
            ink = Color.White;
            muted = Color.White;
            teal = Color.Yellow;
            accent = Color.Yellow;
            accentInk = Color.Black;
            border = Color.White;
        }
        else
        {
            background = Color.FromArgb(23, 22, 42);
            card = Color.FromArgb(38, 37, 64);
            indigo = Color.FromArgb(49, 44, 94);
            ink = Color.FromArgb(245, 246, 251);
            muted = Color.FromArgb(203, 203, 224);
            teal = Color.FromArgb(82, 222, 200);
            accent = Color.FromArgb(248, 215, 77);
            accentInk = Color.FromArgb(23, 22, 42);
            border = Color.FromArgb(105, 101, 155);
        }
        BackColor = background;
        ForeColor = ink;
        ApplyToChildren(this);
        track.BackColor = card;
        track.SetColors(teal, on ? border : indigo);
        UpdateContrastLabel();
        Invalidate(true);
    }

    private void ApplyToChildren(Control parent)
    {
        foreach (Control child in parent.Controls)
        {
            var tag = child.Tag as string;
            if (child is Button) { PaintButton((Button)child); }
            else if (child is ComboBox || child is RichTextBox)
            {
                child.BackColor = card;
                child.ForeColor = ink;
            }
            else if (child is Label)
            {
                child.BackColor = Color.Transparent;
                if (tag == "accent") { child.ForeColor = teal; }
                else if (tag == "muted") { child.ForeColor = muted; }
                else { child.ForeColor = ink; }
            }
            else if (child is TableLayoutPanel || child is FlowLayoutPanel)
            {
                if (tag == "header") { child.BackColor = ContrastActive() ? background : indigo; }
                else if (tag == "card") { child.BackColor = card; }
                else { child.BackColor = background; }
            }
            ApplyToChildren(child);
        }
    }

    private void PaintButton(Button button)
    {
        var emphasize = ReferenceEquals(button, start);
        var contrastTheme = ContrastActive();
        button.FlatStyle = FlatStyle.Flat;
        button.UseVisualStyleBackColor = false;
        if (emphasize)
        {
            button.BackColor = accent;
            button.ForeColor = accentInk;
        }
        else if (contrastTheme && SystemInformation.HighContrast)
        {
            button.BackColor = SystemColors.Control;
            button.ForeColor = SystemColors.ControlText;
        }
        else if (contrastTheme)
        {
            button.BackColor = Color.Black;
            button.ForeColor = Color.White;
        }
        else
        {
            button.BackColor = indigo;
            button.ForeColor = ink;
        }
        button.FlatAppearance.BorderColor = border;
        button.FlatAppearance.BorderSize = contrastTheme ? 2 : 1;
    }

    private void UpdateContrastLabel()
    {
        if (contrastOn && !SystemInformation.HighContrast)
        {
            contrast.Text = "&Standard colors";
            contrast.AccessibleName = "Standard colors";
            contrast.AccessibleDescription = "Switches this window back to the standard colors.";
        }
        else
        {
            contrast.Text = "Hi&gh contrast";
            contrast.AccessibleName = "High contrast";
            contrast.AccessibleDescription = SystemInformation.HighContrast
                ? "Windows high contrast is on. This window uses those system colors."
                : "Switches this window to high contrast black, white and yellow.";
        }
    }

    private void ToggleContrast()
    {
        if (SystemInformation.HighContrast)
        {
            contrastOn = false;
            ApplyTheme();
            status.SetText("Windows high contrast is on. This window is using those colors.",
                "Windows high contrast is on. This window is using those colors.", true);
            return;
        }
        contrastOn = !contrastOn;
        ApplyTheme();
        var message = contrastOn ? "High contrast colors on." : "Standard colors on.";
        status.SetText(message, message, true);
    }

    private Button AddButton(Button button, string label, string accessibleName, string description, Action run)
    {
        button.Text = label;
        button.AccessibleName = accessibleName;
        button.AccessibleDescription = description;
        button.AccessibleRole = AccessibleRole.PushButton;
        button.AutoSize = true;
        button.AutoSizeMode = AutoSizeMode.GrowAndShrink;
        button.MinimumSize = new Size(0, 36);
        button.Padding = new Padding(10, 4, 10, 4);
        button.Margin = new Padding(0, 4, 8, 4);
        button.UseMnemonic = true;
        button.Click += delegate { run(); };
        PaintButton(button);
        return button;
    }

    private void BuildAppPicker()
    {
        string[][] options = {
            new[] { "Browsers", "Firefox", "Mozilla.Firefox" },
            new[] { "Browsers", "Brave", "Brave.Brave" },
            new[] { "Browsers", "Chrome", "Google.Chrome" },
            new[] { "Chat", "Discord", "Discord.Discord" },
            new[] { "Game launchers", "Steam", "Valve.Steam" },
            new[] { "Game launchers", "Epic Games", "EpicGames.EpicGamesLauncher" },
            new[] { "Game launchers", "GOG Galaxy", "GOG.Galaxy" },
            new[] { "Game launchers", "Ubisoft Connect", "Ubisoft.Connect" },
            new[] { "Game launchers", "EA app", "ElectronicArts.EADesktop" },
            new[] { "Game launchers", "Battle.net", "Blizzard.BattleNet" },
            new[] { "Media and tools", "OBS Studio", "OBSProject.OBSStudio" },
            new[] { "Media and tools", "VLC", "VideoLAN.VLC" },
            new[] { "Media and tools", "7-Zip", "7zip.7zip" },
            new[] { "Media and tools", "HWiNFO", "REALiX.HWiNFO" },
            new[] { "Media and tools", "Malwarebytes", "Malwarebytes.Malwarebytes" },
            new[] { "Optional", "Optional: download Speccy (Piriform) for a detailed hardware view", "speccy" },
            new[] { "Optional", "Bitwarden", "Bitwarden.Bitwarden" },
            new[] { "Optional", "Tailscale", "Tailscale.Tailscale" },
            new[] { "Optional", "NVDA", "NVAccess.NVDA" }
        };
        appPicker.BackColor = card;
        appList.Dock = DockStyle.Fill;
        appList.CheckOnClick = true;
        appList.IntegralHeight = false;
        appList.BackColor = card;
        appList.ForeColor = ink;
        appList.AccessibleName = "Choose apps";
        appList.AccessibleDescription = "All apps start unchecked. Space checks the focused app. Run installs only the checked apps.";
        appList.TabIndex = 20;
        var seen = new List<string>();
        for (var i = 0; i < options.Length; i++)
        {
            if (!seen.Contains(options[i][0])) { seen.Add(options[i][0]); }
            appList.Items.Add(options[i][0] + ": " + options[i][1]);
            pickerGroups.Add(options[i][0]);
            pickerIds.Add(options[i][2]);
        }
        appGroup.DropDownStyle = ComboBoxStyle.DropDownList;
        appGroup.AccessibleName = "App group";
        appGroup.AccessibleDescription = "Choose a group, then select all in that group.";
        appGroup.TabIndex = 21;
        appGroup.Width = 180;
        foreach (var name in seen) { appGroup.Items.Add(name); }
        if (appGroup.Items.Count > 0) { appGroup.SelectedIndex = 0; }
        var tools = new FlowLayoutPanel { Dock = DockStyle.Top, Height = 48, WrapContents = false };
        var selectGroup = AddButton(new Button(), "Select all in &group", "Select all in group",
            "Checks every app in the selected group.", SelectAppGroup);
        selectGroup.TabIndex = 22;
        var clear = AddButton(new Button(), "Clear &all", "Clear all",
            "Unchecks every app.", ClearApps);
        clear.TabIndex = 23;
        tools.Controls.Add(appGroup);
        tools.Controls.Add(selectGroup);
        tools.Controls.Add(clear);
        var help = new Label {
            Text = "Choose apps. Nothing is checked until you check it.",
            Dock = DockStyle.Top, Height = 28, ForeColor = muted
        };
        appPicker.Controls.Add(appList);
        appPicker.Controls.Add(tools);
        appPicker.Controls.Add(help);
        LoadAppSelection();
        appList.ItemCheck += delegate {
            if (IsHandleCreated) { BeginInvoke(new Action(SaveAppSelection)); }
        };
    }

    private void ShowAppPicker(bool show)
    {
        appPicker.Visible = show;
        log.Visible = !show;
        if (show) { appPicker.BringToFront(); }
    }

    private void SelectAppGroup()
    {
        var group = appGroup.SelectedItem as string;
        if (group == null) { return; }
        for (var i = 0; i < pickerGroups.Count; i++)
        {
            if (pickerGroups[i] == group) { appList.SetItemChecked(i, true); }
        }
        SaveAppSelection();
    }

    private void ClearApps()
    {
        for (var i = 0; i < appList.Items.Count; i++) { appList.SetItemChecked(i, false); }
        SaveAppSelection();
    }

    private string SelectionFolder()
    {
        var root = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "PC Ready Kit");
        Directory.CreateDirectory(root);
        return Path.Combine(root, "apps.json");
    }

    private void SaveAppSelection()
    {
        try
        {
            var builder = new StringBuilder();
            builder.Append("{\"apps\":[");
            var first = true;
            for (var i = 0; i < appList.Items.Count; i++)
            {
                if (!appList.GetItemChecked(i) || pickerIds[i] == "speccy") { continue; }
                if (!first) { builder.Append(','); }
                first = false;
                builder.Append('"').Append(pickerIds[i]).Append('"');
            }
            builder.Append("],\"speccy\":").Append(SpeccyChecked() ? "true" : "false");
            builder.Append(",\"protect\":").Append(protectBox.Checked ? "true" : "false").Append('}');
            File.WriteAllText(SelectionFolder(), builder.ToString());
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    private void LoadAppSelection()
    {
        try
        {
            var path = SelectionFolder();
            if (!File.Exists(path)) { return; }
            var json = File.ReadAllText(path);
            for (var i = 0; i < pickerIds.Count; i++)
            {
                if (pickerIds[i] == "speccy")
                {
                    appList.SetItemChecked(i, json.IndexOf("\"speccy\":true", StringComparison.Ordinal) >= 0);
                }
                else
                {
                    appList.SetItemChecked(i, json.IndexOf("\"" + pickerIds[i] + "\"", StringComparison.Ordinal) >= 0);
                }
            }
            protectBox.Checked = json.IndexOf("\"protect\":true", StringComparison.Ordinal) >= 0;
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    private bool SpeccyChecked()
    {
        for (var i = 0; i < pickerIds.Count; i++)
        {
            if (pickerIds[i] == "speccy" && appList.GetItemChecked(i)) { return true; }
        }
        return false;
    }

    internal string SelectedWingetIds()
    {
        var ids = new List<string>();
        for (var i = 0; i < pickerIds.Count; i++)
        {
            if (pickerIds[i] != "speccy" && appList.GetItemChecked(i)) { ids.Add(pickerIds[i]); }
        }
        return string.Join(";", ids.ToArray());
    }

    private void BeginOverview()
    {
        Process started = null;
        try
        {
            var directory = WorkerProcess.RunFolder(false);
            overviewPath = Path.Combine(directory, "overview.txt");
            var info = WorkerProcess.StartInfo(powershellPath, batchPath, bundleDigest, "overview", directory,
                new Dictionary<string, string>());
            started = new Process { StartInfo = info };
            if (!started.Start()) { throw new InvalidOperationException("Windows did not start the hardware summary."); }
            overview = started;
            overviewStarted = true;
            started = null;
            overview.BeginOutputReadLine();
            overview.BeginErrorReadLine();
        }
        catch (Exception ex)
        {
            overviewStarted = false;
            if (overview != null) { ReleaseProcess(ref overview, ref overviewStarted, false); }
            if (started != null)
            {
                try { started.Dispose(); }
                catch (InvalidOperationException) { }
            }
            pcSpecs.SetText("Hardware summary unavailable. " + ex.Message,
                "Hardware summary unavailable. " + ex.Message, true);
        }
    }

    private void UpdateDashboard()
    {
        if (overviewStarted && overview != null)
        {
            bool overviewExited;
            int ignored;
            if (!TryReadProcess(overview, out overviewExited, out ignored))
            {
                ReleaseProcess(ref overview, ref overviewStarted, true);
            }
            else if (overviewExited)
            {
                ReleaseProcess(ref overview, ref overviewStarted, true);
                try
                {
                    var text = File.Exists(overviewPath)
                        ? File.ReadAllText(overviewPath).Trim()
                        : "Hardware summary unavailable. Try Hardware scan only.";
                    pcSpecs.SetText(text, text, true);
                }
                catch (IOException)
                {
                    pcSpecs.SetText("Hardware summary unavailable.", "Hardware summary unavailable.", true);
                }
            }
        }

        if (DateTime.UtcNow - lastSensorRead < TimeSpan.FromSeconds(2)) { return; }
        lastSensorRead = DateTime.UtcNow;
        string reading;
        if (sensorPath == null) { reading = HWiNFOFeed.Read() ?? sensorHelp; }
        else
        {
            try { reading = SensorLog.Read(sensorPath); }
            catch (IOException) { reading = "Sensor log is temporarily unavailable."; }
            catch (UnauthorizedAccessException) { reading = "Could not read the sensor log."; }
        }
        temperatures.SetText(reading, reading, false);
    }

    private void ConnectMonitor()
    {
        try
        {
            if (HWiNFOFeed.Read() != null || HWiNFOFeed.OpenInstalledMonitor()) { WaitForMonitor(); }
            else { StartSetup("hwinfo", ""); }
        }
        catch (Exception ex)
        {
            log.AppendText("Could not open HWiNFO. " + ex.Message + Environment.NewLine);
            status.SetText("Could not open HWiNFO. " + ex.Message, "Could not open HWiNFO. " + ex.Message, true);
        }
    }

    private void WaitForMonitor()
    {
        sensorPath = null;
        sensorHelp = "In HWiNFO Sensors Settings,\r\nenable Shared Memory Support.";
        lastSensorRead = DateTime.MinValue;
        UpdateDashboard();
    }

    private void ConnectSensors()
    {
        using (var picker = new OpenFileDialog { Title = "Choose an active HWiNFO sensor CSV log", Filter = "HWiNFO sensor log (*.csv)|*.csv" })
        {
            if (picker.ShowDialog(this) != DialogResult.OK) { return; }
            if (picker.FileName.StartsWith(@"\\")) {
                temperatures.SetText("Choose a sensor log on a local drive.", "Choose a sensor log on a local drive.", true);
                return;
            }
            sensorPath = picker.FileName;
            lastSensorRead = DateTime.MinValue;
            UpdateDashboard();
            temperatures.Announce();
        }
    }

    private void OpenGrokBot()
    {
        OpenCommand(GrokBotDownload, "");
    }

    private void StartSetup(string selectedMode, string selectedDrivers, string selectedApps = "")
    {
        if (workerStarted) { return; }
        Process started = null;
        try
        {
            var elevated = WorkerProcess.RequiresElevation(selectedMode);
            runFolder = WorkerProcess.RunFolder(elevated);
            runningMode = selectedMode;
            log.Clear();
            ShowAppPicker(false);
            mode.Enabled = start.Enabled = report.Enabled = review.Enabled = undo.Enabled =
                preview.Enabled = options.Enabled = sensors.Enabled = csv.Enabled = false;
            start.Text = "Running...";
            start.AccessibleName = "Running";
            announcedBucket = -1;
            closedStreams = 0;
            workerExitedAt = null;
            reportOffered = false;
            var selection = new Dictionary<string, string> {
                { "GAMING_PC_TWEAKS", string.Join(";", tweaks) },
                { "GAMING_PC_SELECTED_DRIVERS", selectedDrivers },
                { "GAMING_PC_SELECTED_APPS", selectedApps },
                { "GAMING_PC_UNDO_PATH", selectedMode == "undo" ? undoPath : "" },
                { "GAMING_PC_UNDO_DIGEST", selectedMode == "undo" ? undoDigest : "" },
                { "GAMING_PC_SPECCY", SpeccyChecked() ? "1" : "" },
                { "GAMING_PC_ENABLE_RESTORE", protectBox.Checked ? "1" : "" }
            };
            var info = WorkerProcess.StartInfo(powershellPath, batchPath, bundleDigest, selectedMode, runFolder, selection);
            ShowProgress(0, info.UseShellExecute ? "Awaiting administrator approval" : "Starting PC Ready Kit", "Estimating time");
            started = new Process { StartInfo = info };
            if (info.RedirectStandardOutput)
            {
                started.OutputDataReceived += ReceiveOutput;
                started.ErrorDataReceived += ReceiveOutput;
            }
            if (!started.Start()) { throw new InvalidOperationException("Windows did not start the setup process."); }
            worker = started;
            workerStarted = true;
            started = null;
            reportPath = Path.Combine(runFolder, "report.txt");
            if (elevated) { elevatedLog = new WorkerLog(runFolder); }
            if (info.RedirectStandardOutput)
            {
                worker.BeginOutputReadLine();
                worker.BeginErrorReadLine();
            }
            if (!IsDisposed) { timer.Start(); }
        }
        catch (Exception ex)
        {
            workerStarted = false;
            if (worker != null) { ReleaseProcess(ref worker, ref workerStarted, false); }
            if (started != null)
            {
                try { started.Dispose(); }
                catch (InvalidOperationException) { }
                catch (Win32Exception) { }
            }
            log.AppendText(ex.Message + Environment.NewLine);
            RestoreRunControls();
            var windowsError = ex as Win32Exception;
            var message = windowsError != null && windowsError.NativeErrorCode == 1223
                ? "Administrator approval was canceled. Nothing was changed."
                : "PC Ready Kit could not start. Nothing was changed.";
            ShowProgress(0, message, "ETA unavailable");
            ShowAppPicker(selectedMode == "apps");
        }
    }

    private void ReceiveOutput(object sender, DataReceivedEventArgs e)
    {
        if (!ReferenceEquals(sender, worker)) { return; }
        if (e.Data == null) { Interlocked.Increment(ref closedStreams); }
        else { output.Enqueue(e.Data); }
    }

    private void RestoreRunControls()
    {
        UpdateRunLabel();
        mode.Enabled = start.Enabled = preview.Enabled = options.Enabled = sensors.Enabled = csv.Enabled = true;
        report.Enabled = File.Exists(reportPath);
        review.Enabled = File.Exists(driverPath);
        undo.Enabled = File.Exists(undoPath);
    }

    private void UpdateRunLabel()
    {
        if (workerStarted)
        {
            start.Text = "Running...";
            start.AccessibleName = "Running";
        }
        else if (ranCurrentMode)
        {
            start.Text = "Run &again";
            start.AccessibleName = "Run again";
        }
        else
        {
            start.Text = "&Run";
            start.AccessibleName = "Run";
        }
    }

    private void UpdateSetup()
    {
        if (!workerStarted || worker == null) { return; }
        bool exited;
        int exitCode;
        if (!TryReadProcess(worker, out exited, out exitCode))
        {
            if (elevatedLog != null) { elevatedLog.Dispose(); elevatedLog = null; }
            ReleaseProcess(ref worker, ref workerStarted, true);
            RestoreRunControls();
            var lost = completed >= 100
                ? "Setup finished. The setup process was already closed."
                : "PC Ready Kit lost track of the setup process. See the log.";
            ShowProgress(completed, lost, completed >= 100 ? "00:00:00 left" : "ETA unavailable");
            log.AppendText("The setup process was already closed." + Environment.NewLine);
            OfferReport();
            return;
        }
        if (elevatedLog != null) { elevatedLog.Read(output.Enqueue, exited); }
        DrainOutput();
        track.Tick(DateTime.UtcNow - lastProgressAt >= TimeSpan.FromSeconds(2) && completed < 100);
        if (!exited) { return; }
        if (!workerExitedAt.HasValue) { workerExitedAt = DateTime.UtcNow; }
        if (elevatedLog == null && Volatile.Read(ref closedStreams) < 2 &&
            DateTime.UtcNow - workerExitedAt.Value < TimeSpan.FromSeconds(2)) { return; }

        DrainOutput();
        if (elevatedLog != null) { elevatedLog.Dispose(); elevatedLog = null; }
        ReleaseProcess(ref worker, ref workerStarted, true);
        track.Tick(false);
        if (runningMode == RunModes[mode.SelectedIndex]) { ranCurrentMode = true; }
        if (runningMode == "drivers") { driverPath = Path.Combine(runFolder, "drivers.tsv"); }
        if (runningMode == "install-drivers") { driverPath = null; }
        var latestUndo = Path.Combine(runFolder, "undo-privacy.reg");
        if (File.Exists(latestUndo))
        {
            try { undoDigest = WorkerProcess.FileDigest(latestUndo); undoPath = latestUndo; }
            catch (IOException) { log.AppendText("The settings backup could not be read." + Environment.NewLine); }
        }
        if (exitCode == 0 && runningMode == "undo") { undoPath = null; undoDigest = null; }
        RestoreRunControls();
        OfferReport();
        ShowAppPicker(runningMode == "apps" && !workerStarted);
        if (exitCode == 0) {
            var message = runningMode == "undo" ? "Settings restored. Sign out to refresh Windows preferences." : "Setup complete";
            ShowProgress(100, message, "00:00:00 left");
            if (runningMode == "hwinfo")
            {
                try
                {
                    if (HWiNFOFeed.OpenInstalledMonitor()) { WaitForMonitor(); }
                    else
                    {
                        sensorHelp = "Open HWiNFO from Start and enable Shared Memory Support.";
                        temperatures.SetText(sensorHelp, sensorHelp, true);
                    }
                }
                catch (Exception ex)
                {
                    log.AppendText("Could not open HWiNFO. " + ex.Message + Environment.NewLine);
                    status.SetText("Could not open HWiNFO. " + ex.Message, "Could not open HWiNFO. " + ex.Message, true);
                }
            }
        }
        else if (completed == 100) { ShowProgress(100, "Finished with issues. See the report.", "00:00:00 left"); }
        else { ShowProgress(completed, "Setup stopped. See the log.", "ETA unavailable"); }
    }

    private void DrainOutput()
    {
        var text = new StringBuilder();
        string line;
        while (output.TryDequeue(out line))
        {
            line = Ansi.Replace(line, "");
            var match = ProgressLine.Match(line);
            if (match.Success)
            {
                int value;
                if (int.TryParse(match.Groups[1].Value, out value) && value >= completed && value <= 100)
                {
                    ShowProgress(value, match.Groups[3].Value, match.Groups[2].Value + " left");
                }
            }
            else if (line.StartsWith("REPORT_COPY ", StringComparison.Ordinal))
            {
                userReportPath = line.Substring("REPORT_COPY ".Length).Trim();
                status.SetText("Report saved to " + userReportPath, "Report saved to " + userReportPath, true);
            }
            else if (line.StartsWith(">>> ", StringComparison.Ordinal))
            {
                var step = line.Substring(4);
                status.SetText(step, step, true);
                eta.SetText("Estimating time", "Estimated time remaining, estimating", false);
            }
            text.AppendLine(line);
        }
        if (text.Length == 0) { return; }
        log.AppendText(text.ToString());
        if (log.TextLength > 200000)
        {
            log.Select(0, log.TextLength - 150000);
            log.SelectedText = "";
        }
        log.Select(log.TextLength, 0);
        log.ScrollToCaret();
    }

    private void ShowProgress(int value, string message, string time)
    {
        completed = value;
        percent.SetText(value + "%", value + " percent", false);
        var timeName = string.IsNullOrEmpty(time) ? "Estimated time remaining" : "Estimated time remaining " + time;
        eta.SetText(time, timeName, false);
        status.SetText(message, message, true);
        track.Percent = value;
        track.AccessibleName = "Setup progress " + value + " percent. " + message;
        if (value >= 10 && value / 10 != announcedBucket)
        {
            track.Announce();
            announcedBucket = value / 10;
        }
        track.Tick(false);
        lastProgressAt = DateTime.UtcNow;
    }

    private Form Dialog(string title, Size size)
    {
        return new Form {
            Text = title, ClientSize = size, StartPosition = FormStartPosition.CenterParent,
            ShowInTaskbar = false, BackColor = background, ForeColor = ink, Font = Font,
            AccessibleName = title
        };
    }

    private void RunSelectedMode()
    {
        var selectedMode = RunModes[mode.SelectedIndex];
        if (selectedMode == "apps")
        {
            SaveAppSelection();
            var ids = SelectedWingetIds();
            if (ids.Length == 0 && !SpeccyChecked())
            {
                ShowAppPicker(false);
                log.AppendText("No apps selected. App install was skipped." + Environment.NewLine);
                ShowProgress(0, "No apps selected. App install was skipped.", "");
                return;
            }
            StartSetup("apps", "", ids);
            return;
        }
        StartSetup(selectedMode, "");
    }

    private void ChooseApps()
    {
        using (var form = Dialog("Choose apps", new Size(700, 520)))
        {
            var list = new ListView { Dock = DockStyle.Fill, View = View.Details, CheckBoxes = true,
                FullRowSelect = true, BackColor = card, ForeColor = ink, AccessibleName = "Optional apps",
                AccessibleDescription = "Check an app to install or update it. Every app starts unchecked. NVDA is never installed unless you check it here.",
                TabIndex = 0 };
            list.Columns.Add("App", 220);
            list.Columns.Add("Use", 440);
            for (var index = 0; index < AppChoices.GetLength(0); index++)
            {
                var item = new ListViewItem(AppChoices[index, 0]) { Tag = AppChoices[index, 2] };
                item.SubItems.Add(AppChoices[index, 1]);
                item.ToolTipText = AppChoices[index, 1];
                list.Items.Add(item);
            }
            list.ShowItemToolTips = true;
            var help = new Label { Text = "Choose the apps you want to install or update. Nothing is checked yet.",
                Dock = DockStyle.Top, Height = 56, Padding = new Padding(12, 8, 12, 0), ForeColor = muted };
            var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 72, Padding = new Padding(10, 8, 10, 4) };
            var install = AddButton(new Button(), "&Install selected", "Install selected",
                "Installs the checked apps. This asks for administrator approval.", delegate { form.DialogResult = DialogResult.OK; });
            install.Enabled = false;
            install.TabIndex = 1;
            list.ItemCheck += delegate(object sender, ItemCheckEventArgs e) {
                install.Enabled = list.CheckedItems.Count + (e.NewValue == CheckState.Checked ? 1 : 0)
                    - (e.CurrentValue == CheckState.Checked ? 1 : 0) > 0;
            };
            var cancel = AddButton(new Button(), "&Cancel", "Cancel", "Closes this list without installing.",
                delegate { form.DialogResult = DialogResult.Cancel; });
            cancel.TabIndex = 2;
            footer.Controls.Add(install);
            footer.Controls.Add(cancel);
            form.Controls.Add(list);
            form.Controls.Add(help);
            form.Controls.Add(footer);
            form.CancelButton = cancel;
            form.AccessibleDescription = "Optional apps. Every app starts unchecked.";
            if (form.ShowDialog(this) != DialogResult.OK) { return; }
            var choices = new List<string>();
            foreach (ListViewItem item in list.CheckedItems) { choices.Add((string)item.Tag); }
            if (choices.Count > 0) { StartSetup("apps", "", string.Join(";", choices)); }
        }
    }

    private void ChooseTweaks()
    {
        using (var form = Dialog("Windows tweaks", new Size(560, 460)))
        {
            var list = new CheckedListBox { Dock = DockStyle.Fill, CheckOnClick = true, BackColor = card,
                ForeColor = ink, IntegralHeight = false, BorderStyle = BorderStyle.None, TabIndex = 0,
                AccessibleName = "Windows tweaks",
                AccessibleDescription = "Check a tweak to include it. Space toggles the focused item. Choices apply during Full PC setup or Privacy and debloat." };
            for (var index = 0; index < TweakIds.Length; index++) { list.Items.Add(TweakNames[index], tweaks.Contains(TweakIds[index])); }
            var help = new Label { Text = "These optional settings apply during Full PC setup or Privacy and debloat.",
                Dock = DockStyle.Top, Height = 56, Padding = new Padding(12, 8, 12, 0), ForeColor = muted };
            var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 72, Padding = new Padding(10, 8, 10, 4) };
            var save = AddButton(new Button(), "&Save selection", "Save selection",
                "Saves the checked tweaks for the next Full PC setup or Privacy and debloat run.",
                delegate { form.DialogResult = DialogResult.OK; });
            save.TabIndex = 1;
            footer.Controls.Add(save);
            form.Controls.Add(list);
            form.Controls.Add(help);
            form.Controls.Add(footer);
            form.AcceptButton = save;
            form.AccessibleDescription = "Optional Windows tweaks.";
            if (form.ShowDialog(this) != DialogResult.OK) { return; }
            tweaks.Clear();
            foreach (int index in list.CheckedIndices) { tweaks.Add(TweakIds[index]); }
        }
    }

    private void ReviewDrivers()
    {
        try
        {
            using (var form = Dialog("Review matching Windows drivers", new Size(860, 480)))
            {
                var list = new ListView { Dock = DockStyle.Fill, View = View.Details, CheckBoxes = true,
                    FullRowSelect = true, BackColor = card, ForeColor = ink, MultiSelect = false, TabIndex = 0,
                    AccessibleName = "Matching drivers",
                    AccessibleDescription = "Check a driver marked Ready for selection. Space toggles the focused row." };
                list.Columns.Add("Driver offered by Windows Update", 280);
                list.Columns.Add("Provider", 120);
                list.Columns.Add("Class", 100);
                list.Columns.Add("Installed version", 120);
                list.Columns.Add("Driver date", 100);
                list.Columns.Add("Status", 180);
                foreach (var line in File.ReadAllLines(driverPath))
                {
                    var fields = line.Split('\t');
                    if (fields.Length != 7) { continue; }
                    var item = new ListViewItem(fields[1]) { Tag = fields[0] };
                    for (var i = 2; i < fields.Length; i++) { item.SubItems.Add(fields[i]); }
                    list.Items.Add(item);
                }
                var help = new Label {
                    Text = list.Items.Count == 0 ? "Windows Update did not offer matching drivers." :
                        "Select drivers to install. The list uses Windows Update's hardware matches.",
                    Dock = DockStyle.Top, Height = 56, Padding = new Padding(12, 8, 12, 0), ForeColor = muted
                };
                var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 72, Padding = new Padding(10, 8, 10, 4) };
                var install = AddButton(new Button(), "&Install selected", "Install selected",
                    "Installs the checked drivers. This asks for administrator approval and tries to create a restore point.",
                    delegate { form.DialogResult = DialogResult.OK; });
                install.Enabled = false;
                install.TabIndex = 1;
                list.ItemCheck += delegate(object sender, ItemCheckEventArgs e) {
                    if (list.Items[e.Index].SubItems[5].Text != "Ready for selection") { e.NewValue = CheckState.Unchecked; }
                    install.Enabled = list.CheckedItems.Count + (e.NewValue == CheckState.Checked ? 1 : 0)
                        - (e.CurrentValue == CheckState.Checked ? 1 : 0) > 0;
                };
                var cancel = AddButton(new Button(), "&Cancel", "Cancel", "Closes this list without installing drivers.",
                    delegate { form.DialogResult = DialogResult.Cancel; });
                cancel.TabIndex = 2;
                footer.Controls.Add(install);
                footer.Controls.Add(cancel);
                form.Controls.Add(list);
                form.Controls.Add(help);
                form.Controls.Add(footer);
                form.CancelButton = cancel;
                form.AccessibleDescription = "Drivers offered by Windows Update.";
                if (form.ShowDialog(this) != DialogResult.OK) { return; }
                var choices = new List<string>();
                foreach (ListViewItem item in list.CheckedItems) { choices.Add((string)item.Tag); }
                if (choices.Count > 0) { StartSetup("install-drivers", string.Join(";", choices)); }
            }
        }
        catch (IOException ex)
        {
            log.AppendText(ex.Message + Environment.NewLine);
            status.SetText(ex.Message, ex.Message, true);
        }
    }

    private void UndoSettings()
    {
        try
        {
            if (WorkerProcess.FileDigest(undoPath) != undoDigest)
            {
                log.AppendText("The backup file changed after setup. Registry restore paused." + Environment.NewLine);
                status.SetText("The backup file changed after setup. Registry restore paused.",
                    "The backup file changed after setup. Registry restore paused.", true);
                return;
            }
            StartSetup("undo", "");
        }
        catch (Exception ex)
        {
            RestoreRunControls();
            log.AppendText(ex.Message + Environment.NewLine);
            status.SetText(ex.Message, ex.Message, true);
        }
    }

    private void OfferReport()
    {
        if (reportOffered || string.IsNullOrEmpty(userReportPath)) { return; }
        reportOffered = true;
        reportPath = userReportPath;
        report.Enabled = File.Exists(userReportPath);
        status.SetText("Report saved to " + userReportPath, "Report saved to " + userReportPath, true);
        var answer = MessageBox.Show(this,
            "The report was saved to " + userReportPath + ". Open it now?",
            "PC Ready Kit", MessageBoxButtons.YesNo, MessageBoxIcon.Information);
        if (answer == DialogResult.Yes) { OpenReport(); }
    }

    private void OpenReport()
    {
        OpenCommand(Path.Combine(Environment.SystemDirectory, "notepad.exe"), "\"" + reportPath + "\"");
    }

    private void OpenCommand(string file, string arguments)
    {
        try { Process.Start(new ProcessStartInfo(file, arguments) { UseShellExecute = true }); }
        catch (Exception ex)
        {
            log.AppendText(ex.Message + Environment.NewLine);
            status.SetText(ex.Message, ex.Message, true);
        }
    }
}

internal static class CrashLog
{
    internal static void Write(Exception ex)
    {
        var detail = ex == null ? "Unknown error" : ex.ToString();
        try
        {
            var path = Path.Combine(Path.GetTempPath(), "pc-ready-kit-error.log");
            File.AppendAllText(path, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss") + Environment.NewLine + detail + Environment.NewLine);
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
        try
        {
            MessageBox.Show(
                "PC Ready Kit hit a problem and stopped. The details were saved in pc-ready-kit-error.log in your temporary folder.",
                "PC Ready Kit", MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
        catch (InvalidOperationException) { }
    }
}
