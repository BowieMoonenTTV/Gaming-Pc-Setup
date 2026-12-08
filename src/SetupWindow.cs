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

public sealed class SetupWindow : Form
{
    private static readonly Color Background = Color.FromArgb(23, 22, 42);
    private static readonly Color Card = Color.FromArgb(38, 37, 64);
    private static readonly Color Indigo = Color.FromArgb(49, 44, 94);
    private static readonly Color Ink = Color.FromArgb(245, 246, 251);
    private static readonly Color Muted = Color.FromArgb(203, 203, 224);
    private static readonly Color Teal = Color.FromArgb(82, 222, 200);
    private static readonly Color Yellow = Color.FromArgb(248, 215, 77);

    private static readonly string[] RunModes = { "hardware", "full", "apps", "utilities", "hardware-vlc", "drivers", "repair", "privacy" };
    private static readonly string[] ModeNames = { "Hardware scan only", "Full PC setup", "Choose apps", "VLC, 7-Zip and HWiNFO",
        "Hardware scan + VLC", "Driver review", "Repair Windows", "Privacy and debloat" };
    private static readonly string[] ModeDetails = {
        "Read device specs, controllers and installed drivers.",
        "Check updates, scan with Defender, apply selected preferences and install apps.",
        "Pick gaming, streaming and productivity apps to install.",
        "Install or update three utilities through WinGet.",
        "Scan hardware and install or update VLC.",
        "Search Windows Update for matching drivers, then review the list.",
        "Run DISM using local sources, then check protected files with SFC.",
        "Apply privacy defaults and the Windows tweaks you selected."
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
        { "HWiNFO", "Hardware monitoring", "REALiX.HWiNFO" }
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
    private readonly ProgressTrack track = new ProgressTrack(Teal, Indigo);
    private readonly ConcurrentQueue<string> output = new ConcurrentQueue<string>();
    private readonly System.Windows.Forms.Timer timer = new System.Windows.Forms.Timer();
    private readonly Label status = new Label();
    private readonly Label percent = new Label();
    private readonly Label eta = new Label();
    private readonly Label pcSpecs = new Label();
    private readonly Label temperatures = new Label();
    private readonly Label modeDetail = new Label();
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
    private string runningMode;
    private bool ranCurrentMode;
    private int completed;
    private int closedStreams;
    private DateTime lastSensorRead;
    private DateTime lastProgressAt;
    private DateTime? workerExitedAt;

    public static void Run(string batchPath, string powershellPath, string bundleDigest)
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Application.Run(new SetupWindow(batchPath, powershellPath, bundleDigest));
    }

    internal SetupWindow(string batchPath, string powershellPath, string bundleDigest)
    {
        this.batchPath = batchPath;
        this.powershellPath = powershellPath;
        this.bundleDigest = bundleDigest;
        Text = "Gaming PC Setup";
        StartPosition = FormStartPosition.CenterScreen;
        ClientSize = new Size(890, 624);
        MinimumSize = new Size(760, 580);
        AutoScaleMode = AutoScaleMode.Font;
        Font = new Font("Segoe UI", 9F);
        ForeColor = Ink;
        BackColor = Background;

        var layout = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 6 };
        layout.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 72F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 114F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 64F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 89F));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 56F));
        Controls.Add(layout);

        var header = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2, Margin = Padding.Empty,
            Padding = new Padding(19, 9, 19, 7), BackColor = Indigo
        };
        header.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        header.RowStyles.Add(new RowStyle(SizeType.Percent, 64F));
        header.RowStyles.Add(new RowStyle(SizeType.Percent, 36F));
        header.Controls.Add(new Label {
            Text = "Gaming PC Setup", Dock = DockStyle.Fill, Margin = Padding.Empty,
            ForeColor = Ink, Font = new Font(Font.FontFamily, 20F, FontStyle.Bold)
        }, 0, 0);
        header.Controls.Add(new Label {
            Text = "Hardware inventory, driver review and Windows repair",
            Dock = DockStyle.Fill, Margin = Padding.Empty, ForeColor = Muted
        }, 0, 1);
        layout.Controls.Add(header, 0, 0);

        var dashboard = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 2,
            Margin = new Padding(16, 10, 16, 3), Padding = new Padding(10, 5, 9, 3), BackColor = Card
        };
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        dashboard.ColumnStyles.Add(new ColumnStyle(SizeType.Absolute, 263F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        dashboard.RowStyles.Add(new RowStyle(SizeType.Absolute, 34F));
        pcSpecs.Text = "Reading Windows hardware information...";
        pcSpecs.Dock = DockStyle.Fill;
        pcSpecs.AutoEllipsis = true;
        dashboard.Controls.Add(pcSpecs, 0, 0);
        dashboard.SetRowSpan(pcSpecs, 2);
        temperatures.Text = sensorHelp;
        temperatures.ForeColor = Teal;
        temperatures.Dock = DockStyle.Fill;
        dashboard.Controls.Add(temperatures, 1, 0);
        var sensorButtons = new FlowLayoutPanel { Dock = DockStyle.Fill, WrapContents = false, Margin = Padding.Empty };
        sensorButtons.Controls.Add(AddButton(sensors, "Install / connect HWiNFO", 163, ConnectMonitor));
        sensorButtons.Controls.Add(AddButton(csv, "Use CSV log", 89, ConnectSensors));
        dashboard.Controls.Add(sensorButtons, 1, 1);
        layout.Controls.Add(dashboard, 0, 1);

        var modePanel = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 2,
            Padding = new Padding(16, 0, 16, 0), Margin = Padding.Empty
        };
        modePanel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100F));
        modePanel.RowStyles.Add(new RowStyle(SizeType.Absolute, 38F));
        modePanel.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        var actionRow = new FlowLayoutPanel {
            Dock = DockStyle.Fill, WrapContents = false, Margin = Padding.Empty,
            Padding = new Padding(0, 3, 0, 0)
        };
        actionRow.Controls.Add(new Label {
            Text = "Run mode", Size = new Size(73, 26), Margin = Padding.Empty,
            TextAlign = ContentAlignment.MiddleLeft
        });
        mode.Width = 203;
        mode.DropDownStyle = ComboBoxStyle.DropDownList;
        mode.BackColor = Card;
        mode.ForeColor = Ink;
        mode.AccessibleName = "Run mode";
        mode.Items.AddRange(ModeNames);
        mode.SelectedIndexChanged += delegate {
            if (mode.SelectedIndex < 0) { return; }
            modeDetail.Text = ModeDetails[mode.SelectedIndex];
            ranCurrentMode = false;
            UpdateRunLabel();
        };
        mode.SelectedIndex = 0;
        actionRow.Controls.Add(mode);
        actionRow.Controls.Add(AddButton(options, "Windows tweaks", 125, delegate { ChooseTweaks(); }));
        actionRow.Controls.Add(AddButton(preview, "Preview changes", 125, delegate { StartSetup("preview", ""); }));
        modePanel.Controls.Add(actionRow, 0, 0);
        modeDetail.Dock = DockStyle.Fill;
        modeDetail.ForeColor = Muted;
        modeDetail.AutoEllipsis = true;
        modePanel.Controls.Add(modeDetail, 0, 1);
        layout.Controls.Add(modePanel, 0, 2);

        var card = new TableLayoutPanel {
            Dock = DockStyle.Fill, ColumnCount = 2, RowCount = 3,
            Margin = new Padding(16, 3, 16, 7), Padding = new Padding(9, 3, 9, 4), BackColor = Card
        };
        card.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 42F));
        card.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 58F));
        card.RowStyles.Add(new RowStyle(SizeType.Absolute, 24F));
        card.RowStyles.Add(new RowStyle(SizeType.Absolute, 18F));
        card.RowStyles.Add(new RowStyle(SizeType.Percent, 100F));
        percent.Dock = DockStyle.Fill;
        percent.Font = new Font(Font.FontFamily, 14F, FontStyle.Bold);
        percent.ForeColor = Teal;
        eta.Dock = DockStyle.Fill;
        eta.ForeColor = Muted;
        eta.TextAlign = ContentAlignment.MiddleRight;
        status.Dock = DockStyle.Fill;
        status.TextAlign = ContentAlignment.MiddleLeft;
        status.AutoEllipsis = true;
        card.Controls.Add(percent, 0, 0);
        card.Controls.Add(eta, 1, 0);
        track.Dock = DockStyle.Fill;
        track.Margin = Padding.Empty;
        card.Controls.Add(track, 0, 1);
        card.SetColumnSpan(track, 2);
        card.Controls.Add(status, 0, 2);
        card.SetColumnSpan(status, 2);
        layout.Controls.Add(card, 0, 3);

        log.Dock = DockStyle.Fill;
        log.Margin = new Padding(16, 0, 16, 0);
        log.ReadOnly = true;
        log.DetectUrls = false;
        log.BorderStyle = BorderStyle.None;
        log.BackColor = Card;
        log.ForeColor = Ink;
        log.Font = new Font("Consolas", 10F);
        log.ScrollBars = RichTextBoxScrollBars.Vertical;
        log.AccessibleName = "Setup log";
        layout.Controls.Add(log, 0, 4);

        var buttons = new FlowLayoutPanel {
            Dock = DockStyle.Fill, WrapContents = false,
            Padding = new Padding(16, 7, 10, 6), Margin = Padding.Empty
        };
        AddButton(start, "Run", 105, RunSelectedMode);
        start.BackColor = Yellow;
        start.ForeColor = Background;
        AddButton(report, "Open report", 102, OpenReport).Enabled = false;
        AddButton(review, "Review drivers", 112, ReviewDrivers).Enabled = false;
        AddButton(undo, "Undo settings", 104, UndoSettings).Enabled = false;
        var updates = AddButton(new Button(), "Windows Update", 122, delegate { OpenCommand("ms-settings:windowsupdate", ""); });
        var controllers = AddButton(new Button(), "Game Controllers", 132, delegate {
            OpenCommand(Path.Combine(Environment.SystemDirectory, "control.exe"), "joy.cpl");
        });
        buttons.Controls.AddRange(new Control[] { start, report, review, undo, updates, controllers });
        layout.Controls.Add(buttons, 0, 5);

        timer.Interval = 150;
        timer.Tick += delegate {
            if (worker != null) { UpdateSetup(); }
            UpdateDashboard();
        };
        Shown += delegate { BeginOverview(); timer.Start(); };
        FormClosing += delegate(object sender, FormClosingEventArgs e) {
            if (worker != null && e.CloseReason == CloseReason.UserClosing)
            {
                e.Cancel = true;
                status.Text = "Setup is still running. Keep this window open.";
            }
        };
        log.Text = "Choose a run mode and click Run.";
        ShowProgress(0, "Waiting to start", "");
    }

    private Button AddButton(Button button, string label, int width, Action run)
    {
        button.Text = label;
        button.Size = new Size(width, 31);
        button.FlatStyle = FlatStyle.Flat;
        button.BackColor = Indigo;
        button.ForeColor = Ink;
        button.FlatAppearance.BorderColor = Color.FromArgb(105, 101, 155);
        button.Click += delegate { run(); };
        return button;
    }

    private void BeginOverview()
    {
        try
        {
            var directory = WorkerProcess.RunFolder(false);
            overviewPath = Path.Combine(directory, "overview.txt");
            var info = WorkerProcess.StartInfo(powershellPath, batchPath, bundleDigest, "overview", directory,
                new Dictionary<string, string>());
            overview = Process.Start(info);
            overview.BeginOutputReadLine();
            overview.BeginErrorReadLine();
        }
        catch (Exception ex) { pcSpecs.Text = "Hardware summary unavailable. " + ex.Message; }
    }

    private void UpdateDashboard()
    {
        if (overview != null && overview.HasExited)
        {
            overview.Dispose();
            overview = null;
            try { pcSpecs.Text = File.Exists(overviewPath) ? File.ReadAllText(overviewPath).Trim() : "Hardware summary unavailable. Try Hardware scan only."; }
            catch (IOException) { pcSpecs.Text = "Hardware summary unavailable."; }
        }

        if (DateTime.UtcNow - lastSensorRead < TimeSpan.FromSeconds(2)) { return; }
        lastSensorRead = DateTime.UtcNow;
        if (sensorPath == null)
        {
            temperatures.Text = HWiNFOFeed.Read() ?? sensorHelp;
            return;
        }
        try { temperatures.Text = SensorLog.Read(sensorPath); }
        catch (IOException) { temperatures.Text = "Sensor log is temporarily unavailable."; }
        catch (UnauthorizedAccessException) { temperatures.Text = "Could not read the sensor log."; }
    }

    private void ConnectMonitor()
    {
        try
        {
            if (HWiNFOFeed.Read() != null || HWiNFOFeed.OpenInstalledMonitor()) { WaitForMonitor(); }
            else { StartSetup("hwinfo", ""); }
        }
        catch (Exception ex) { log.AppendText("Could not open HWiNFO. " + ex.Message + Environment.NewLine); }
    }

    private void WaitForMonitor()
    {
        sensorPath = null;
        sensorHelp = "In HWiNFO Sensors Settings, enable Shared Memory Support.";
        lastSensorRead = DateTime.MinValue;
        UpdateDashboard();
    }

    private void ConnectSensors()
    {
        using (var picker = new OpenFileDialog { Title = "Choose an active HWiNFO sensor CSV log", Filter = "HWiNFO sensor log (*.csv)|*.csv" })
        {
            if (picker.ShowDialog(this) != DialogResult.OK) { return; }
            if (picker.FileName.StartsWith(@"\\")) {
                temperatures.Text = "Choose a sensor log on a local drive.";
                return;
            }
            sensorPath = picker.FileName;
            lastSensorRead = DateTime.MinValue;
            UpdateDashboard();
        }
    }

    private void StartSetup(string selectedMode, string selectedDrivers, string selectedApps = "")
    {
        if (worker != null) { return; }
        try
        {
            var elevated = WorkerProcess.RequiresElevation(selectedMode);
            runFolder = WorkerProcess.RunFolder(elevated);
            runningMode = selectedMode;
            log.Clear();
            mode.Enabled = start.Enabled = report.Enabled = review.Enabled = undo.Enabled =
                preview.Enabled = options.Enabled = sensors.Enabled = csv.Enabled = false;
            start.Text = "Running...";
            closedStreams = 0;
            workerExitedAt = null;
            var selection = new Dictionary<string, string> {
                { "GAMING_PC_TWEAKS", string.Join(";", tweaks) },
                { "GAMING_PC_SELECTED_DRIVERS", selectedDrivers },
                { "GAMING_PC_SELECTED_APPS", selectedApps },
                { "GAMING_PC_UNDO_PATH", selectedMode == "undo" ? undoPath : "" },
                { "GAMING_PC_UNDO_DIGEST", selectedMode == "undo" ? undoDigest : "" }
            };
            var info = WorkerProcess.StartInfo(powershellPath, batchPath, bundleDigest, selectedMode, runFolder, selection);
            ShowProgress(0, info.UseShellExecute ? "Awaiting administrator approval" : "Starting Windows setup", "Estimating time");
            worker = new Process { StartInfo = info };
            if (info.RedirectStandardOutput)
            {
                worker.OutputDataReceived += ReceiveOutput;
                worker.ErrorDataReceived += ReceiveOutput;
            }
            worker.Start();
            reportPath = Path.Combine(runFolder, "report.txt");
            if (elevated) { elevatedLog = new WorkerLog(runFolder); }
            if (info.RedirectStandardOutput)
            {
                worker.BeginOutputReadLine();
                worker.BeginErrorReadLine();
            }
        }
        catch (Exception ex)
        {
            if (worker != null) { worker.Dispose(); worker = null; }
            log.AppendText(ex.Message + Environment.NewLine);
            RestoreRunControls();
            var windowsError = ex as Win32Exception;
            var message = windowsError != null && windowsError.NativeErrorCode == 1223
                ? "Administrator approval canceled" : "Setup could not start";
            ShowProgress(0, message, "ETA unavailable");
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
        start.Text = worker != null ? "Running..." : ranCurrentMode ? "Run again" : "Run";
    }

    private void UpdateSetup()
    {
        var exited = worker.HasExited;
        if (elevatedLog != null) { elevatedLog.Read(output.Enqueue, exited); }
        DrainOutput();
        track.Tick(DateTime.UtcNow - lastProgressAt >= TimeSpan.FromSeconds(2) && completed < 100);
        if (!exited) { return; }
        if (!workerExitedAt.HasValue) { workerExitedAt = DateTime.UtcNow; }
        if (elevatedLog == null && Volatile.Read(ref closedStreams) < 2 &&
            DateTime.UtcNow - workerExitedAt.Value < TimeSpan.FromSeconds(2)) { return; }

        DrainOutput();
        var exitCode = worker.ExitCode;
        if (elevatedLog != null) { elevatedLog.Dispose(); elevatedLog = null; }
        worker.Dispose();
        worker = null;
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
        if (exitCode == 0) {
            var message = runningMode == "undo" ? "Settings restored. Sign out to refresh Windows preferences." : "Setup complete";
            ShowProgress(100, message, "00:00:00 left");
            if (runningMode == "hwinfo")
            {
                try
                {
                    if (HWiNFOFeed.OpenInstalledMonitor()) { WaitForMonitor(); }
                    else { temperatures.Text = sensorHelp = "Open HWiNFO from Start and enable Shared Memory Support."; }
                }
                catch (Exception ex) { log.AppendText("Could not open HWiNFO. " + ex.Message + Environment.NewLine); }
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
            else if (line.StartsWith(">>> ", StringComparison.Ordinal))
            {
                status.Text = line.Substring(4);
                eta.Text = "Estimating time";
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
        percent.Text = value + "%";
        eta.Text = time;
        status.Text = message;
        track.Percent = value;
        track.Tick(false);
        lastProgressAt = DateTime.UtcNow;
    }

    private Form Dialog(string title, Size size)
    {
        return new Form { Text = title, ClientSize = size, StartPosition = FormStartPosition.CenterParent,
            ShowInTaskbar = false, BackColor = Background, ForeColor = Ink, Font = Font };
    }

    private void RunSelectedMode()
    {
        var selectedMode = RunModes[mode.SelectedIndex];
        if (selectedMode == "apps")
        {
            ChooseApps();
            return;
        }
        StartSetup(selectedMode, "");
    }

    private void ChooseApps()
    {
        using (var form = Dialog("Choose apps", new Size(580, 430)))
        {
            var list = new ListView { Dock = DockStyle.Fill, View = View.Details, CheckBoxes = true,
                FullRowSelect = true, BackColor = Card, ForeColor = Ink, AccessibleName = "Optional apps" };
            list.Columns.Add("App", 223);
            list.Columns.Add("Use", 326);
            for (var index = 0; index < AppChoices.GetLength(0); index++)
            {
                var item = new ListViewItem(AppChoices[index, 0]) { Tag = AppChoices[index, 2] };
                item.SubItems.Add(AppChoices[index, 1]);
                list.Items.Add(item);
            }
            var help = new Label { Text = "Choose the apps you want to install or update.",
                Dock = DockStyle.Top, Height = 41, Padding = new Padding(12, 5, 12, 0), ForeColor = Muted };
            var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 48, Padding = new Padding(10, 5, 10, 0) };
            var install = AddButton(new Button(), "Install selected", 130, delegate { form.DialogResult = DialogResult.OK; });
            install.Enabled = false;
            list.ItemCheck += delegate(object sender, ItemCheckEventArgs e) {
                install.Enabled = list.CheckedItems.Count + (e.NewValue == CheckState.Checked ? 1 : 0)
                    - (e.CurrentValue == CheckState.Checked ? 1 : 0) > 0;
            };
            var cancel = AddButton(new Button(), "Cancel", 90, delegate { form.DialogResult = DialogResult.Cancel; });
            footer.Controls.Add(install);
            footer.Controls.Add(cancel);
            form.Controls.Add(list);
            form.Controls.Add(help);
            form.Controls.Add(footer);
            form.CancelButton = cancel;
            if (form.ShowDialog(this) != DialogResult.OK) { return; }
            var choices = new List<string>();
            foreach (ListViewItem item in list.CheckedItems) { choices.Add((string)item.Tag); }
            if (choices.Count > 0) { StartSetup("apps", "", string.Join(";", choices)); }
        }
    }

    private void ChooseTweaks()
    {
        using (var form = Dialog("Windows tweaks", new Size(455, 355)))
        {
            var list = new CheckedListBox { Dock = DockStyle.Fill, CheckOnClick = true, BackColor = Card,
                ForeColor = Ink, IntegralHeight = false, BorderStyle = BorderStyle.None };
            for (var index = 0; index < TweakIds.Length; index++) { list.Items.Add(TweakNames[index], tweaks.Contains(TweakIds[index])); }
            var help = new Label { Text = "These optional settings apply during Full PC setup or Privacy and debloat.",
                Dock = DockStyle.Top, Height = 42, Padding = new Padding(12, 5, 12, 0), ForeColor = Muted };
            var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 48, Padding = new Padding(10, 5, 10, 0) };
            var save = AddButton(new Button(), "Save selection", 123, delegate { form.DialogResult = DialogResult.OK; });
            footer.Controls.Add(save);
            form.Controls.Add(list);
            form.Controls.Add(help);
            form.Controls.Add(footer);
            form.AcceptButton = save;
            if (form.ShowDialog(this) != DialogResult.OK) { return; }
            tweaks.Clear();
            foreach (int index in list.CheckedIndices) { tweaks.Add(TweakIds[index]); }
        }
    }

    private void ReviewDrivers()
    {
        try
        {
            using (var form = Dialog("Review matching Windows drivers", new Size(825, 398)))
            {
                var list = new ListView { Dock = DockStyle.Fill, View = View.Details, CheckBoxes = true,
                    FullRowSelect = true, BackColor = Card, ForeColor = Ink, MultiSelect = false };
                list.Columns.Add("Driver offered by Windows Update", 250);
                list.Columns.Add("Provider", 103);
                list.Columns.Add("Class", 88);
                list.Columns.Add("Installed version", 105);
                list.Columns.Add("Driver date", 79);
                list.Columns.Add("Status", 174);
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
                    Dock = DockStyle.Top, Height = 42, Padding = new Padding(12, 5, 12, 0), ForeColor = Muted
                };
                var footer = new FlowLayoutPanel { Dock = DockStyle.Bottom, Height = 48, Padding = new Padding(10, 5, 10, 0) };
                var install = AddButton(new Button(), "Install selected", 130, delegate { form.DialogResult = DialogResult.OK; });
                install.Enabled = false;
                list.ItemCheck += delegate(object sender, ItemCheckEventArgs e) {
                    if (list.Items[e.Index].SubItems[5].Text != "Ready for selection") { e.NewValue = CheckState.Unchecked; }
                    install.Enabled = list.CheckedItems.Count + (e.NewValue == CheckState.Checked ? 1 : 0)
                        - (e.CurrentValue == CheckState.Checked ? 1 : 0) > 0;
                };
                footer.Controls.Add(install);
                form.Controls.Add(list);
                form.Controls.Add(help);
                form.Controls.Add(footer);
                if (form.ShowDialog(this) != DialogResult.OK) { return; }
                var choices = new List<string>();
                foreach (ListViewItem item in list.CheckedItems) { choices.Add((string)item.Tag); }
                if (choices.Count > 0) { StartSetup("install-drivers", string.Join(";", choices)); }
            }
        }
        catch (IOException ex) { log.AppendText(ex.Message + Environment.NewLine); }
    }

    private void UndoSettings()
    {
        try
        {
            if (WorkerProcess.FileDigest(undoPath) != undoDigest)
            {
                log.AppendText("The backup file changed after setup. Registry restore paused." + Environment.NewLine);
                return;
            }
            StartSetup("undo", "");
        }
        catch (Exception ex) { RestoreRunControls(); log.AppendText(ex.Message + Environment.NewLine); }
    }

    private void OpenReport()
    {
        OpenCommand(Path.Combine(Environment.SystemDirectory, "notepad.exe"), "\"" + reportPath + "\"");
    }

    private void OpenCommand(string file, string arguments)
    {
        try { Process.Start(new ProcessStartInfo(file, arguments) { UseShellExecute = true }); }
        catch (Exception ex) { log.AppendText(ex.Message + Environment.NewLine); }
    }
}
