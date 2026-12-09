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
using System.Runtime.InteropServices;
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
    private readonly LiveLabel biosHelp = new LiveLabel();
    private readonly Button biosRestart = new Button();
    internal Func<bool> confirmBiosRestart;
    internal Action startFirmwareRestart;
    private bool firmwareUefi;
    private string biosHelperPath;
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
    private readonly ComboBox textSize = new ComboBox();
    private readonly Label titleLabel = new Label();
    private Panel scrollHost;
    private Panel leftHost;
    private Panel rightHost;
    private TableLayoutPanel columns;
    private TableLayoutPanel content;
    private TableLayoutPanel pickerLayout;
    private int appRowIndex;
    private float bodySize = 16F;
    private bool placing;
    private bool applyingFont;
    private bool pickerWanted;
    private Size forcedSize;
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

    [DllImport("user32.dll")]
    private static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);

    [DllImport("shcore.dll")]
    private static extern int SetProcessDpiAwareness(int awareness);

    [DllImport("user32.dll")]
    private static extern bool SetProcessDPIAware();

    internal static void EnableDpiAwareness()
    {
        // powershell.exe has no PerMonitorV2 manifest. This has to run before WinForms creates a window.
        try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) { return; } } catch (Exception) { }
        try { if (SetProcessDpiAwareness(2) == 0) { return; } } catch (Exception) { }
        try { SetProcessDPIAware(); } catch (Exception) { }
    }

    public static void Run(string batchPath, string powershellPath, string bundleDigest)
    {
        EnableDpiAwareness();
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
        AutoScaleMode = AutoScaleMode.Dpi;
        Font = new Font("Segoe UI", bodySize);
        Text = "PC Ready Kit";
        try { Icon = AppIcon.Load(); } catch (ArgumentException) { }
        AccessibleName = "PC Ready Kit";
        AccessibleDescription = "Set up. Tune up. Game on. by COGI Industries. Gaming PC setup and repair for Windows.";
        StartPosition = FormStartPosition.CenterScreen;
        MinimumSize = new Size(880, 640);
        ForeColor = ink;
        BackColor = background;
        scrollHost = new Panel { Dock = DockStyle.Fill, AutoScroll = false, Tag = "plain" };
        Controls.Add(scrollHost);
        columns = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 1, Tag = "plain", Margin = Padding.Empty
        };
        columns.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        columns.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 0F));
        columns.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        leftHost = new Panel { Dock = DockStyle.Fill, AutoScroll = true, Tag = "plain", Margin = Padding.Empty };
        rightHost = new Panel {
            Dock = DockStyle.Fill, Visible = false, AutoScroll = false, Tag = "plain",
            Margin = Padding.Empty, Padding = new Padding(8, 8, 12, 12)
        };
        columns.Controls.Add(leftHost, 0, 0);
        columns.Controls.Add(rightHost, 1, 0);
        scrollHost.Controls.Add(columns);
        content = new TableLayoutPanel {
            AutoSize = true, AutoSizeMode = AutoSizeMode.GrowAndShrink,
            ColumnCount = 1, RowCount = 10, Tag = "plain", Margin = Padding.Empty, Dock = DockStyle.Top
        };
        content.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        for (var row = 0; row < 10; row++) { content.RowStyles.Add(new RowStyle(SizeType.AutoSize)); }
        appRowIndex = 5;
        leftHost.Controls.Add(content);
        scrollHost.Resize += delegate { PlaceContent(); };

        var header = new TableLayoutPanel {
            AutoSize = true, ColumnCount = 1, RowCount = 4, Margin = new Padding(12, 8, 12, 4),
            Padding = new Padding(8, 4, 8, 4), BackColor = indigo, Tag = "header", Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right
        };
        header.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        for (var h = 0; h < 4; h++) { header.RowStyles.Add(new RowStyle(SizeType.AutoSize)); }
        titleLabel.Text = "PC Ready Kit";
        titleLabel.AutoSize = true;
        titleLabel.Margin = new Padding(0, 0, 0, 2);
        titleLabel.Font = new Font(Font.FontFamily, bodySize + 10F, FontStyle.Bold);
        titleLabel.AccessibleName = "PC Ready Kit";
        header.Controls.Add(titleLabel, 0, 0);
        header.Controls.Add(WrapLabel("Set up. Tune up. Game on.", "muted"), 0, 1);
        header.Controls.Add(WrapLabel("by COGI Industries", "muted"), 0, 2);
        header.Controls.Add(WrapLabel("Gaming PC setup and repair for Windows", "muted"), 0, 3);
        content.Controls.Add(header, 0, 0);

        var dashboard = new TableLayoutPanel {
            AutoSize = true, ColumnCount = 1, RowCount = 3,
            Margin = new Padding(12, 8, 12, 4), Padding = new Padding(10, 6, 8, 6),
            BackColor = card, Tag = "card", Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right
        };
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        dashboard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        dashboard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        pcSpecs.AutoSize = true;
        pcSpecs.AutoEllipsis = false;
        pcSpecs.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        pcSpecs.AccessibleDescription = "CPU, graphics, motherboard and memory reported by Windows.";
        pcSpecs.SetText("Reading Windows hardware information...", "Reading Windows hardware information...", false);
        dashboard.Controls.Add(pcSpecs, 0, 0);
        var sensorRow = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, Margin = new Padding(0, 6, 0, 0), Tag = "card"
        };
        temperatures.Tag = "accent";
        temperatures.AutoSize = true;
        temperatures.AutoEllipsis = false;
        temperatures.Margin = new Padding(0, 6, 12, 0);
        temperatures.AccessibleDescription = "CPU and GPU temperatures when a sensor feed is connected.";
        temperatures.SetText(sensorHelp, sensorHelp, false);
        sensorRow.Controls.Add(temperatures);
        sensorRow.Controls.Add(AddButton(sensors, "Install / connect &HWiNFO", "Install or connect HWiNFO",
            "Installs HWiNFO if needed and reads its shared memory sensor feed.", ConnectMonitor));
        sensorRow.Controls.Add(AddButton(csv, "Use CS&V log", "Use CSV log",
            "Reads temperatures from an HWiNFO CSV log on a local drive.", ConnectSensors));
        sensors.TabIndex = 0;
        csv.TabIndex = 1;
        dashboard.Controls.Add(sensorRow, 0, 1);
        biosHelp.AutoSize = true;
        biosHelp.AutoEllipsis = false;
        biosHelp.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        biosHelp.Margin = new Padding(0, 8, 0, 4);
        biosHelp.AccessibleDescription = "Memory speed, BIOS key, and EXPO or XMP steps.";
        biosHelp.SetText("Reading the BIOS and memory speed.", "Reading the BIOS and memory speed.", false);
        var biosButtons = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, Margin = new Padding(0, 4, 0, 0), Tag = "card"
        };
        biosButtons.Controls.Add(AddButton(biosRestart, "Restart into &BIOS", "Restart into BIOS",
            "Off until you confirm. On a UEFI PC, this restarts into the BIOS ten seconds after you say yes. It never runs by itself.",
            RestartIntoBios));
        biosRestart.Enabled = false;
        biosRestart.TabIndex = 16;
        var biosGuide = AddButton(new Button(), "BIOS ke&ys", "BIOS keys",
            "Opens the PC Ready Kit page that lists BIOS keys and their sources.",
            OpenBiosGuide);
        biosGuide.TabIndex = 17;
        biosButtons.Controls.Add(biosGuide);
        var biosBlock = new TableLayoutPanel {
            AutoSize = true, ColumnCount = 1, RowCount = 2, Margin = Padding.Empty, Tag = "card"
        };
        biosBlock.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        biosBlock.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        biosBlock.Controls.Add(biosHelp, 0, 0);
        biosBlock.Controls.Add(biosButtons, 0, 1);
        dashboard.Controls.Add(biosBlock, 0, 2);
        content.Controls.Add(dashboard, 0, 1);

        var actionRow = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, Margin = new Padding(12, 8, 12, 0),
            Padding = new Padding(0, 4, 0, 0)
        };
        var modeLabel = new Label {
            Text = "Run &mode", AutoSize = true,
            Margin = new Padding(0, 10, 8, 0), TextAlign = ContentAlignment.MiddleLeft,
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
        content.Controls.Add(actionRow, 0, 2);
        textSize.DropDownStyle = ComboBoxStyle.DropDownList;
        textSize.AccessibleName = "Text size";
        textSize.AccessibleDescription = "Makes the window text larger. Standard is 16 point. The size follows the monitor DPI.";
        textSize.TabIndex = 7;
        textSize.Width = 180;
        textSize.Margin = new Padding(0, 4, 8, 0);
        textSize.Items.AddRange(new object[] { "Text 16", "Text 20", "Text 24" });
        textSize.SelectedIndex = 0;
        var sizeRow = new FlowLayoutPanel {
            AutoSize = true, WrapContents = false, Margin = new Padding(12, 2, 12, 0),
            Padding = Padding.Empty, Dock = DockStyle.Top
        };
        var sizeLabel = new Label {
            Text = "Text &size", AutoSize = true, Margin = new Padding(0, 8, 8, 0),
            UseMnemonic = true, AccessibleName = "Text size"
        };
        sizeRow.Controls.Add(sizeLabel);
        sizeRow.Controls.Add(textSize);
        content.Controls.Add(sizeRow, 0, 3);
        modeDetail.AutoSize = true;
        modeDetail.AutoEllipsis = false;
        modeDetail.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        modeDetail.Margin = new Padding(12, 4, 12, 4);
        modeDetail.Tag = "muted";
        modeDetail.MaximumSize = new Size(1160, 0);
        modeDetail.AccessibleDescription = "What the selected run mode does.";
        content.Controls.Add(modeDetail, 0, 4);

        BuildAppPicker();
        appPicker.Margin = new Padding(12, 4, 12, 4);
        appPicker.Visible = false;
        content.Controls.Add(appPicker, 0, 5);

        protectBox.Text = "Turn on System Protection for C: if it is off";
        protectBox.AutoSize = true;
        protectBox.Margin = new Padding(12, 4, 12, 4);
        protectBox.AccessibleName = "Turn on System Protection for drive C if it is off";
        protectBox.AccessibleDescription = "Unchecked. When checked, a setup that changes this PC may turn System Protection on for drive C before creating a restore point.";
        protectBox.TabIndex = 17;
        content.Controls.Add(protectBox, 0, 6);

        var progressCard = new TableLayoutPanel {
            AutoSize = true, ColumnCount = 2, RowCount = 3,
            Margin = new Padding(12, 4, 12, 4), Padding = new Padding(10, 4, 10, 4),
            BackColor = card, Tag = "card", Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right
        };
        progressCard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 42F));
        progressCard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 58F));
        progressCard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        progressCard.RowStyles.Add(new RowStyle(SizeType.Absolute, 22F));
        progressCard.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        percent.AutoSize = true;
        percent.Font = new Font(Font.FontFamily, bodySize, FontStyle.Bold);
        percent.Tag = "accent";
        percent.AccessibleDescription = "Setup progress percent";
        eta.AutoSize = true;
        eta.Dock = DockStyle.Fill;
        eta.Tag = "muted";
        eta.TextAlign = ContentAlignment.MiddleRight;
        eta.AccessibleDescription = "Estimated time remaining";
        status.AutoSize = true;
        status.AutoEllipsis = false;
        status.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        status.MaximumSize = new Size(1160, 0);
        status.AccessibleRole = AccessibleRole.StatusBar;
        status.AccessibleDescription = "Current setup status. Screen readers are notified when this changes.";
        track.Dock = DockStyle.Fill;
        track.Height = 22;
        track.Margin = Padding.Empty;
        track.TabIndex = 8;
        progressCard.Controls.Add(percent, 0, 0);
        progressCard.Controls.Add(eta, 1, 0);
        progressCard.Controls.Add(track, 0, 1);
        progressCard.SetColumnSpan(track, 2);
        progressCard.Controls.Add(status, 0, 2);
        progressCard.SetColumnSpan(status, 2);
        content.Controls.Add(progressCard, 0, 7);

        var buttons = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, AutoScroll = false,
            Padding = new Padding(12, 4, 8, 4), Margin = new Padding(0, 4, 0, 4)
        };
        AddButton(start, "&Run", "Run", "Runs the selected mode.", RunSelectedMode);
        start.TabIndex = 9;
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
        var shortcut = AddButton(new Button(), "Create &desktop shortcut", "Create desktop shortcut",
            "Off until you click it. Saves the PC Ready Kit icon in Local AppData and creates a Desktop shortcut to this program.",
            CreateDesktopShortcut);
        shortcut.TabIndex = 15;
        buttons.Controls.AddRange(new Control[] { start, report, review, undo, updates, controllers, grok, shortcut });
        content.Controls.Add(buttons, 0, 8);

        log.Height = 180;
        log.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
        log.Margin = new Padding(12, 4, 12, 12);
        log.ReadOnly = true;
        log.DetectUrls = false;
        log.BorderStyle = BorderStyle.None;
        log.BackColor = card;
        log.ForeColor = ink;
        log.ScrollBars = RichTextBoxScrollBars.Vertical;
        log.AccessibleName = "Setup log";
        log.AccessibleDescription = "Setup output. Move here to read lines written during a run.";
        log.TabIndex = 18;
        log.TabStop = true;
        content.Controls.Add(log, 0, 9);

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
            ApplyTextSize();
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
        ResumeLayout(true);
        ApplyTheme();
        var screen = Screen.PrimaryScreen;
        if (screen != null) { Bounds = screen.WorkingArea; }
        else { ClientSize = new Size(1024, 768); }
        ApplyTextSize();
    }

    internal void UseLayoutSize(int width, int height)
    {
        forcedSize = new Size(Math.Max(1, width), Math.Max(1, height));
        PlaceContent();
    }

    internal void UseWindowSize()
    {
        forcedSize = Size.Empty;
        if (scrollHost != null) { scrollHost.Dock = DockStyle.Fill; }
        PlaceContent();
    }

    private int CurrentDpi()
    {
        try
        {
            var dpi = DeviceDpi;
            if (dpi >= 96) { return dpi; }
        }
        catch (Exception) { }
        return 96;
    }

    private float ScaledPoints(float points)
    {
        return points * CurrentDpi() / 96F;
    }

    protected override void OnDpiChanged(DpiChangedEventArgs e)
    {
        base.OnDpiChanged(e);
        ApplyTextSize();
    }

    private void PlaceContent()
    {
        if (placing || content == null || scrollHost == null || columns == null) { return; }
        placing = true;
        try { PlaceContentCore(); }
        finally { placing = false; }
    }

    private void PlaceContentCore()
    {
        var width = forcedSize.Width > 0 ? forcedSize.Width : Math.Max(1, scrollHost.ClientSize.Width);
        var height = forcedSize.Height > 0 ? forcedSize.Height : Math.Max(1, scrollHost.ClientSize.Height);
        if (forcedSize.Width > 0)
        {
            scrollHost.Dock = DockStyle.None;
            scrollHost.Location = Point.Empty;
            scrollHost.Size = forcedSize;
            width = scrollHost.ClientSize.Width > 0 ? scrollHost.ClientSize.Width : forcedSize.Width;
            height = scrollHost.ClientSize.Height > 0 ? scrollHost.ClientSize.Height : forcedSize.Height;
        }
        var wide = width >= 1600 && pickerWanted;
        var leftPx = wide ? (int)Math.Round(width * 0.45) : width;
        if (wide)
        {
            rightHost.Visible = true;
            if (appPicker.Parent != rightHost) { appPicker.Parent = rightHost; }
            appPicker.Visible = true;
            columns.ColumnStyles[0].SizeType = SizeType.Absolute;
            columns.ColumnStyles[0].Width = leftPx;
            columns.ColumnStyles[1].SizeType = SizeType.Absolute;
            columns.ColumnStyles[1].Width = Math.Max(0, width - leftPx);
            if (appRowIndex >= 0 && appRowIndex < content.RowStyles.Count)
            {
                content.RowStyles[appRowIndex].SizeType = SizeType.Absolute;
                content.RowStyles[appRowIndex].Height = 0F;
            }
        }
        else
        {
            rightHost.Visible = false;
            if (appPicker.Parent != content) { content.Controls.Add(appPicker, 0, appRowIndex); }
            appPicker.Visible = pickerWanted;
            columns.ColumnStyles[0].SizeType = SizeType.Absolute;
            columns.ColumnStyles[0].Width = width;
            columns.ColumnStyles[1].SizeType = SizeType.Absolute;
            columns.ColumnStyles[1].Width = 0F;
            if (appRowIndex >= 0 && appRowIndex < content.RowStyles.Count)
            {
                content.RowStyles[appRowIndex].SizeType = pickerWanted ? SizeType.AutoSize : SizeType.Absolute;
                content.RowStyles[appRowIndex].Height = 0F;
            }
        }
        columns.PerformLayout();
        var leftWidth = leftHost.ClientSize.Width;
        if (leftWidth < 80) { leftWidth = wide ? Math.Max(480, (int)(width * 0.45) - 8) : Math.Max(320, width - 8); }
        content.MinimumSize = new Size(leftWidth, 0);
        content.MaximumSize = new Size(leftWidth, 0);
        content.Width = leftWidth;
        var textWidth = Math.Max(200, leftWidth - 36);
        pcSpecs.MaximumSize = new Size(textWidth, 0);
        biosHelp.MaximumSize = new Size(textWidth, 0);
        modeDetail.MaximumSize = new Size(textWidth, 0);
        status.MaximumSize = new Size(textWidth, 0);
        temperatures.MaximumSize = new Size(Math.Max(160, textWidth - 40), 0);
        var header = content.GetControlFromPosition(0, 0);
        if (header != null)
        {
            foreach (Control child in header.Controls) { child.MaximumSize = new Size(textWidth, 0); }
        }
        ResizeAppList(wide, width, height);
        content.PerformLayout();
        FitFlows(scrollHost);
        content.PerformLayout();
        leftHost.AutoScroll = true;
        leftHost.AutoScrollMinSize = new Size(0, content.Bottom + 12);
        scrollHost.PerformLayout();
        rightHost.BackColor = background;
        leftHost.BackColor = background;
        scrollHost.BackColor = background;
    }

    private void FitFlows(Control parent)
    {
        foreach (Control child in parent.Controls)
        {
            var flow = child as FlowLayoutPanel;
            if (flow != null && flow.Visible)
            {
                var bottom = flow.Padding.Vertical;
                foreach (Control item in flow.Controls)
                {
                    if (!item.Visible) { continue; }
                    var edge = item.Bottom + item.Margin.Bottom;
                    if (edge > bottom) { bottom = edge; }
                }
                if (bottom > flow.Height) { flow.MinimumSize = new Size(0, bottom); }
            }
            if (child.HasChildren) { FitFlows(child); }
        }
    }

    private Label WrapLabel(string text, string tag)
    {
        return new Label {
            Text = text, AutoSize = true, AutoEllipsis = false,
            MaximumSize = new Size(1160, 0), Tag = tag, AccessibleName = text, Margin = new Padding(0, 1, 0, 1)
        };
    }

    private void ApplyTextSize()
    {
        if (applyingFont) { return; }
        applyingFont = true;
        try
        {
            var selected = textSize.SelectedItem as string;
            var size = 16F;
            if (selected == "Text 20") { size = 20F; }
            else if (selected == "Text 24") { size = 24F; }
            bodySize = size;
            var dpi = CurrentDpi();
            var scaled = ScaledPoints(size);
            AutoScaleMode = AutoScaleMode.Dpi;
            AutoScaleDimensions = new SizeF(dpi, dpi);
            Font = new Font("Segoe UI", scaled);
            titleLabel.Font = new Font(Font.FontFamily, ScaledPoints(size + 10F), FontStyle.Bold);
            percent.Font = new Font(Font.FontFamily, scaled, FontStyle.Bold);
            log.Font = new Font("Consolas", Math.Max(ScaledPoints(12F), ScaledPoints(size - 2F)));
            PlaceContent();
            SaveAppSelection();
        }
        finally { applyingFont = false; }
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
            else if (child is CheckBox)
            {
                child.ForeColor = ink;
                child.BackColor = Color.Transparent;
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
            new[] { "Optional", "Speccy (Piriform) for a detailed hardware view", "speccy" },
            new[] { "Optional", "Bitwarden", "Bitwarden.Bitwarden" },
            new[] { "Optional", "Tailscale", "Tailscale.Tailscale" },
            new[] { "Optional", "NVDA", "NVAccess.NVDA" }
        };
        appPicker.BackColor = card;
        appPicker.AutoScroll = false;
        appPicker.Padding = new Padding(4);
        appList.Dock = DockStyle.Fill;
        appList.CheckOnClick = true;
        appList.IntegralHeight = true;
        appList.HorizontalScrollbar = false;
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
        appGroup.AccessibleName = "Select all in";
        appGroup.AccessibleDescription = "Choose a group. The button next to this checks every app in that group. The list below already shows the group name on each app.";
        appGroup.TabIndex = 21;
        appGroup.Width = 180;
        foreach (var name in seen) { appGroup.Items.Add(name); }
        if (appGroup.Items.Count > 0) { appGroup.SelectedIndex = 0; }
        var tools = new FlowLayoutPanel {
            AutoSize = true, WrapContents = true, Margin = Padding.Empty, Dock = DockStyle.Top
        };
        var selectLabel = new Label {
            Text = "Select all in", AutoSize = true, Margin = new Padding(0, 10, 6, 0),
            AccessibleName = "Select all in"
        };
        var selectGroup = AddButton(new Button(), "Select &these", "Select all in the chosen group",
            "Checks every app in the group named in Select all in.", SelectAppGroup);
        selectGroup.TabIndex = 22;
        var clear = AddButton(new Button(), "Clear &all", "Clear all",
            "Unchecks every app.", ClearApps);
        clear.TabIndex = 23;
        tools.Controls.Add(selectLabel);
        tools.Controls.Add(appGroup);
        tools.Controls.Add(selectGroup);
        tools.Controls.Add(clear);
        var help = new Label {
            Text = "Choose apps. Nothing is checked until you check it.",
            AutoSize = true, AutoEllipsis = false, Dock = DockStyle.Top,
            MaximumSize = new Size(1600, 0), ForeColor = muted, Tag = "muted"
        };
        pickerLayout = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 3, Margin = Padding.Empty, Tag = "card"
        };
        pickerLayout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        pickerLayout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        pickerLayout.RowStyles.Add(new RowStyle(SizeType.AutoSize));
        pickerLayout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        pickerLayout.Controls.Add(tools, 0, 0);
        pickerLayout.Controls.Add(help, 0, 1);
        pickerLayout.Controls.Add(appList, 0, 2);
        appPicker.Controls.Add(pickerLayout);
        LoadAppSelection();
        textSize.SelectedIndexChanged += delegate { ApplyTextSize(); };
        appList.ItemCheck += delegate {
            if (IsHandleCreated) { BeginInvoke(new Action(SaveAppSelection)); }
        };
    }

    private int ItemHeight()
    {
        if (appList.IsHandleCreated && appList.Items.Count > 0)
        {
            try { return Math.Max(1, appList.GetItemHeight(0)); }
            catch (Exception) { }
        }
        return Math.Max(1, Font.Height + 6);
    }

    private void ResizeAppList(bool wide, int hostWidth, int hostHeight)
    {
        if (pickerLayout == null || appList.Items.Count == 0) { return; }
        var row = ItemHeight();
        var full = row * appList.Items.Count + 4;
        appPicker.MinimumSize = new Size(0, Math.Min(hostHeight > 0 ? hostHeight - 8 : full + 80, full + 80));
        appList.IntegralHeight = true;
        appList.HorizontalScrollbar = false;
        var help = pickerLayout.GetControlFromPosition(0, 1);
        if (help != null) { help.MaximumSize = new Size(Math.Max(200, hostWidth / 2), 0); }
        if (wide)
        {
            appPicker.Dock = DockStyle.Fill;
            appPicker.AutoSize = false;
            appPicker.Margin = Padding.Empty;
            pickerLayout.Dock = DockStyle.Fill;
            pickerLayout.AutoSize = false;
            appList.Dock = DockStyle.Fill;
            pickerLayout.RowStyles[2].SizeType = SizeType.Percent;
            pickerLayout.RowStyles[2].Height = 100F;
            appList.MinimumSize = new Size(0, full);
            rightHost.PerformLayout();
        }
        else
        {
            appPicker.Dock = DockStyle.None;
            appPicker.Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right;
            appPicker.AutoSize = true;
            appPicker.AutoSizeMode = AutoSizeMode.GrowAndShrink;
            appPicker.Margin = new Padding(12, 4, 12, 4);
            pickerLayout.Dock = DockStyle.Top;
            pickerLayout.AutoSize = true;
            pickerLayout.AutoSizeMode = AutoSizeMode.GrowAndShrink;
            appList.Dock = DockStyle.Top;
            appList.Height = full;
            appList.MinimumSize = new Size(0, full);
            pickerLayout.RowStyles[2].SizeType = SizeType.Absolute;
            pickerLayout.RowStyles[2].Height = full;
        }
    }

    private void CreateDesktopShortcut()
    {
        try
        {
            var folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "PC Ready Kit");
            Directory.CreateDirectory(folder);
            var iconPath = Path.Combine(folder, "pc-ready-kit.ico");
            File.WriteAllBytes(iconPath, AppIcon.Bytes());
            var desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
            if (string.IsNullOrEmpty(desktop))
            {
                desktop = Environment.GetFolderPath(Environment.SpecialFolder.Desktop);
            }
            var linkPath = Path.Combine(desktop, "PC Ready Kit.lnk");
            var shellType = Type.GetTypeFromProgID("WScript.Shell");
            if (shellType == null) { throw new InvalidOperationException("Windows could not create a shortcut."); }
            var shell = Activator.CreateInstance(shellType);
            var link = shellType.InvokeMember("CreateShortcut", System.Reflection.BindingFlags.InvokeMethod, null, shell, new object[] { linkPath });
            var linkType = link.GetType();
            var flags = System.Reflection.BindingFlags.SetProperty;
            linkType.InvokeMember("TargetPath", flags, null, link, new object[] { batchPath });
            linkType.InvokeMember("WorkingDirectory", flags, null, link, new object[] { Path.GetDirectoryName(batchPath) });
            linkType.InvokeMember("IconLocation", flags, null, link, new object[] { iconPath + ",0" });
            linkType.InvokeMember("Description", flags, null, link, new object[] { "PC Ready Kit" });
            linkType.InvokeMember("Save", System.Reflection.BindingFlags.InvokeMethod, null, link, new object[0]);
            var message = "Desktop shortcut created. The icon file is in the PC Ready Kit folder in Local AppData.";
            status.SetText(message, message, true);
        }
        catch (Exception ex)
        {
            var message = "Could not create the desktop shortcut. " + ex.Message;
            status.SetText(message, message, true);
        }
    }

    private void ShowAppPicker(bool show)
    {
        pickerWanted = show;
        appPicker.Visible = show;
        PlaceContent();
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
            builder.Append(",\"protect\":").Append(protectBox.Checked ? "true" : "false");
            builder.Append(",\"size\":").Append(((int)bodySize).ToString()).Append('}');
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
            if (json.IndexOf("\"size\":24", StringComparison.Ordinal) >= 0) { textSize.SelectedIndex = 2; bodySize = 24F; }
            else if (json.IndexOf("\"size\":20", StringComparison.Ordinal) >= 0) { textSize.SelectedIndex = 1; bodySize = 20F; }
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
            biosHelperPath = Path.Combine(directory, "bios-helper.txt");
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
                    LoadBiosHelper();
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

    private void LoadBiosHelper()
    {
        try
        {
            if (string.IsNullOrEmpty(biosHelperPath) || !File.Exists(biosHelperPath)) { return; }
            var text = File.ReadAllText(biosHelperPath).Trim();
            if (text.Length == 0) { return; }
            firmwareUefi = text.IndexOf("Boot type: UEFI", StringComparison.Ordinal) >= 0;
            biosHelp.SetText(text, "RAM speed and BIOS. " + text, true);
            biosRestart.Enabled = firmwareUefi && !workerStarted;
            if (!firmwareUefi)
            {
                biosRestart.AccessibleDescription = "Unavailable because this PC is not using UEFI. Restart into BIOS is never automatic.";
            }
        }
        catch (IOException) { }
    }

    private void OpenBiosGuide()
    {
        OpenCommand("https://github.com/BowieMoonenTTV/PC-Ready-Kit/wiki/RAM-speed-and-BIOS-keys", "");
    }

    private void RestartIntoBios()
    {
        if (!firmwareUefi && (confirmBiosRestart == null)) { return; }
        var allow = false;
        if (confirmBiosRestart != null) { allow = confirmBiosRestart(); }
        else
        {
            var answer = MessageBox.Show(
                "Save your work. This PC will restart in 10 seconds and open the BIOS. Nothing else is changed.",
                "Restart into BIOS",
                MessageBoxButtons.YesNo,
                MessageBoxIcon.Warning,
                MessageBoxDefaultButton.Button2);
            allow = answer == DialogResult.Yes;
        }
        if (!allow)
        {
            status.SetText("Restart into BIOS was not confirmed. The PC was not restarted.",
                "Restart into BIOS was not confirmed. The PC was not restarted.", true);
            return;
        }
        status.SetText("Restarting into BIOS in 10 seconds. Save your work now.",
            "Restarting into BIOS in 10 seconds. Save your work now.", true);
        if (startFirmwareRestart != null) { startFirmwareRestart(); return; }
        try
        {
            Process.Start(new ProcessStartInfo("shutdown.exe", "/r /fw /t 10") {
                UseShellExecute = false, CreateNoWindow = true
            });
        }
        catch (Exception ex)
        {
            status.SetText("Could not restart into BIOS. " + ex.Message,
                "Could not restart into BIOS. " + ex.Message, true);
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
                preview.Enabled = options.Enabled = sensors.Enabled = csv.Enabled = biosRestart.Enabled = false;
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
        biosRestart.Enabled = firmwareUefi && !workerStarted;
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
