public static class WindowSmoke
{
    private static void Require(bool condition, string message)
    {
        if (!condition) { throw new InvalidOperationException(message); }
    }

    private static System.Reflection.FieldInfo Field(string name)
    {
        return typeof(SetupWindow).GetField(name,
            System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
    }

    private static void Temperature(byte[] bytes, int record, uint sensor, string name, string unit, double value)
    {
        Buffer.BlockCopy(BitConverter.GetBytes(1), 0, bytes, record, 4);
        Buffer.BlockCopy(BitConverter.GetBytes(sensor), 0, bytes, record + 4, 4);
        Encoding.ASCII.GetBytes(name, 0, name.Length, bytes, record + 12);
        Encoding.ASCII.GetBytes(unit, 0, unit.Length, bytes, record + 268);
        Buffer.BlockCopy(BitConverter.GetBytes(value), 0, bytes, record + 284, 8);
    }

    private static void CheckSensors()
    {
        const long now = 1700000000;
        const int start = 44 + 2 * 264;
        var bytes = new byte[start + 3 * 316];
        using (var writer = new BinaryWriter(new MemoryStream(bytes)))
        {
            writer.Write(0x53695748u);
            writer.Write(2u);
            writer.Write(0u);
            writer.Write(now);
            writer.Write(44u);
            writer.Write(264u);
            writer.Write(2u);
            writer.Write(start);
            writer.Write(316u);
            writer.Write(3u);
        }
        Temperature(bytes, start, 0, "CPU (Tctl/Tdie)", "C", 43);
        Temperature(bytes, start + 316, 1, "GPU Hot Spot Temperature", "C", 63);
        Temperature(bytes, start + 632, 1, "GPU Temperature", "F", 129.2);
        var summary = HWiNFOFeed.Parse(bytes, now);
        Require(summary != null && summary.Contains("CPU 43") && summary.Contains("GPU 54"), "HWiNFO temperature parse failed.");
        Require(HWiNFOFeed.Parse(bytes, now + 120) == null, "Stale HWiNFO sample accepted.");
        bytes[40] = 255;
        Require(HWiNFOFeed.Parse(bytes, now) == null, "Out-of-range sensor data accepted.");
    }

    public static void Check(string batch, string powershell, string screenshot)
    {
        CheckSensors();
        foreach (var name in new[] { "overview", "hardware", "drivers", "preview" })
        {
            Require(!WorkerProcess.RequiresElevation(name), name + " must start without elevation.");
        }
        foreach (var name in new[] { "full", "hardware-vlc", "utilities", "apps", "hwinfo", "privacy", "install-drivers", "repair", "undo" })
        {
            Require(WorkerProcess.RequiresElevation(name), name + " must request elevation when needed.");
        }

        using (var form = new SetupWindow(batch, powershell, WorkerProcess.FileDigest(batch)))
        {
            var mode = (ComboBox)Field("mode").GetValue(form);
            var start = (Button)Field("start").GetValue(form);
            Require(start.Text == "&Run", "The first run should be labeled Run.");
            Require(form.Font.SizeInPoints >= 11.5f, "Main font should be about 12pt.");
            Field("ranCurrentMode").SetValue(form, true);
            typeof(SetupWindow).GetMethod("RestoreRunControls",
                System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).Invoke(form, null);
            Require(start.Text == "Run &again", "The completed mode should offer Run again.");
            mode.SelectedItem = "Choose apps";
            Require(start.Text == "&Run", "The newly selected mode should be labeled Run.");
            Require(mode.AccessibleDescription != null && mode.AccessibleDescription.IndexOf("checked", StringComparison.OrdinalIgnoreCase) >= 0,
                "Choose apps should say only checked apps are installed.");
            Field("liveDashboard").SetValue(form, false);
            form.Show();
            ((System.Windows.Forms.Timer)Field("timer").GetValue(form)).Stop();
            var picker = (Control)Field("appPicker").GetValue(form);
            Require(picker.Visible, "Choose apps should show the checklist.");
            form.Hide();
            var list = (CheckedListBox)Field("appList").GetValue(form);
            Require(list.Items.Count >= 10, "The checklist should list the app groups.");
            Require(!string.IsNullOrEmpty(list.AccessibleName), "The checklist needs an accessible name.");
            for (var i = 0; i < list.Items.Count; i++) { list.SetItemChecked(i, false); }
            list.SetItemChecked(0, true);
            Require(form.SelectedWingetIds() == "Mozilla.Firefox", "The run plan should contain only Firefox. " + form.SelectedWingetIds());
            CheckAccessibility(form);

            if (!string.IsNullOrEmpty(screenshot))
            {
                form.Show();
                ((System.Windows.Forms.Timer)Field("timer").GetValue(form)).Stop();
                ((Label)Field("pcSpecs").GetValue(form)).Text =
                    "PC  Sample desktop   |   Board  Sample B650\nCPU  AMD Ryzen 7 7800X3D\nGPU  AMD Radeon RX 9070 XT\nRAM  32.0 GB   |   Configured 5600 MT/s";
                ((Label)Field("temperatures").GetValue(form)).Text = "HWiNFO live\nCPU 43 \u00b0C   GPU 54 \u00b0C";
                ((RichTextBox)Field("log").GetValue(form)).Text =
                    "Example hardware scan\n\nWindows 11 Pro   |   64-bit\nNo device issues listed by Device Manager.\nHardware inventory and driver list saved to the local report.";
                mode.SelectedIndex = 0;
                typeof(SetupWindow).GetMethod("ShowProgress",
                    System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic)
                    .Invoke(form, new object[] { 100, "Hardware scan complete", "00:00:00 left" });
                ((Button)Field("report").GetValue(form)).Enabled = true;
                Application.DoEvents();
                using (var image = new Bitmap(form.ClientSize.Width, form.ClientSize.Height))
                using (var graphics = Graphics.FromImage(image))
                {
                    graphics.CopyFromScreen(form.PointToScreen(Point.Empty), Point.Empty, form.ClientSize);
                    image.Save(screenshot, System.Drawing.Imaging.ImageFormat.Png);
                }
            }
        }
        CheckFailedStart(batch);
    }

    private static Button FindButton(Control root, string accessibleName)
    {
        foreach (Control child in root.Controls)
        {
            var button = child as Button;
            if (button != null && button.AccessibleName == accessibleName) { return button; }
            var found = FindButton(child, accessibleName);
            if (found != null) { return found; }
        }
        return null;
    }

    private static void RequireAccessibleButtons(Control root)
    {
        foreach (Control child in root.Controls)
        {
            var button = child as Button;
            if (button != null)
            {
                Require(!string.IsNullOrEmpty(button.AccessibleName), "Missing accessible name on " + button.Text);
                Require(!string.IsNullOrEmpty(button.AccessibleDescription), "Missing accessible description on " + button.AccessibleName);
                Require(button.Text == "Running..." || button.Text.IndexOf('&') >= 0,
                    "Missing Alt-key mnemonic on " + button.AccessibleName);
            }
            RequireAccessibleButtons(child);
        }
    }

    private static void RequireOnScreen(Control parent, ref int buttons)
    {
        foreach (Control child in parent.Controls)
        {
            if (!child.Visible || child.Width <= 0 || child.Height <= 0) { continue; }
            if (child is Button || child is ComboBox || child is ProgressTrack)
            {
                if (child is Button) { buttons++; }
                if (child.Left < -1 || child.Top < -1 ||
                    child.Right > parent.ClientSize.Width + 2 ||
                    child.Bottom > parent.ClientSize.Height + 2)
                {
                    throw new InvalidOperationException(
                        "Clipped control '" + child.Text + "' at " + child.Bounds +
                        " inside " + parent.GetType().Name + " " + parent.ClientSize);
                }
            }
            RequireOnScreen(child, ref buttons);
        }
    }

    private static void CheckAccessibility(SetupWindow form)
    {
        RequireAccessibleButtons(form);
        var grok = FindButton(form, "Grok Bot");
        Require(grok != null && grok.AccessibleDescription.IndexOf("https://grok.com/bot/download", StringComparison.Ordinal) >= 0,
            "Grok Bot should open the download page and must not be an installer.");
        var sensors = (Button)Field("sensors").GetValue(form);
        var mode = (ComboBox)Field("mode").GetValue(form);
        var start = (Button)Field("start").GetValue(form);
        var log = (RichTextBox)Field("log").GetValue(form);
        var track = (ProgressTrack)Field("track").GetValue(form);
        Require(sensors.TabIndex < mode.TabIndex && mode.TabIndex < track.TabIndex
            && track.TabIndex < start.TabIndex && start.TabIndex < log.TabIndex,
            "Tab order should move from sensors to the run mode, progress, Run, and then the log.");
        Require(!string.IsNullOrEmpty(log.AccessibleName) && !string.IsNullOrEmpty(mode.AccessibleName),
            "The log and run mode need accessible names.");

        var choices = (string[,])typeof(SetupWindow).GetField("AppChoices",
            System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Static).GetValue(null);
        var found = 0;
        string nvda = null;
        for (var i = 0; i < choices.GetLength(0); i++)
        {
            var id = choices[i, 2];
            if (id == "Bitwarden.Bitwarden" || id == "Tailscale.Tailscale") { found++; }
            if (id == "NVAccess.NVDA") { found++; nvda = choices[i, 1]; }
            if (id == "Piriform.Speccy") { throw new InvalidOperationException("Speccy must not be a WinGet choice."); }
        }
        Require(found == 3, "Bitwarden, Tailscale and NVDA should stay optional apps.");
        Require(nvda != null && nvda.IndexOf("check", StringComparison.OrdinalIgnoreCase) >= 0,
            "NVDA should say it installs only if checked.");

        typeof(SetupWindow).GetMethod("ShowProgress",
            System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic)
            .Invoke(form, new object[] { 40, "Installing tools", "00:01:00 left" });
        var status = (Label)Field("status").GetValue(form);
        Require(status.Text == "Installing tools" && status.AccessibleName == "Installing tools",
            "Status text should be exposed to screen readers.");
        Require(status.AccessibleRole == AccessibleRole.StatusBar, "Status should be a status region.");
        Require(track.AccessibleRole == AccessibleRole.ProgressBar, "Progress should be a progress bar.");
        Require(track.AccessibilityObject.Value.IndexOf("40", StringComparison.Ordinal) >= 0,
            "Progress value should be exposed to screen readers.");

        var contrast = FindButton(form, "High contrast");
        Require(contrast != null, "High contrast should be a button.");
        // PerformClick does nothing until the button can be selected. Call the handler directly.
        var toggle = typeof(SetupWindow).GetMethod("ToggleContrast",
            System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic);
        Require(toggle != null, "High contrast toggle should exist.");
        if (SystemInformation.HighContrast)
        {
            Require(form.BackColor.ToArgb() == SystemColors.Window.ToArgb(),
                "Windows high contrast should use the system window color.");
            toggle.Invoke(form, null);
            Require(status.Text.IndexOf("Windows high contrast", StringComparison.Ordinal) >= 0,
                "The high contrast button should explain Windows high contrast mode.");
        }
        else
        {
            Require(form.BackColor.ToArgb() == Color.FromArgb(23, 22, 42).ToArgb(), "Standard background should be unchanged.");
            toggle.Invoke(form, null);
            Require((bool)Field("contrastOn").GetValue(form), "High contrast should turn on.");
            Require(form.BackColor.ToArgb() == Color.Black.ToArgb(), "Forced high contrast should use a black background.");
            Require(contrast.AccessibleName == "Standard colors", "High contrast should offer a way back to standard colors.");
            toggle.Invoke(form, null);
            Require(!(bool)Field("contrastOn").GetValue(form), "High contrast should turn off.");
            Require(form.BackColor.ToArgb() == Color.FromArgb(23, 22, 42).ToArgb(), "Standard colors should return.");
        }

        Field("liveDashboard").SetValue(form, false);
        form.Show();
        try
        {
            Application.DoEvents();
            ((System.Windows.Forms.Timer)Field("timer").GetValue(form)).Stop();
            var seen = 0;
            RequireOnScreen(form, ref seen);
            Require(seen >= 8, "Expected the main buttons to be laid out on screen.");
        }
        finally
        {
            form.Hide();
        }

        var dead = new Process();
        Field("worker").SetValue(form, dead);
        Field("workerStarted").SetValue(form, true);
        typeof(SetupWindow).GetMethod("OnTimer",
            System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).Invoke(form, null);
        Require(Field("worker").GetValue(form) == null, "A closed worker must not crash the timer.");
    }

    private static void CheckFailedStart(string batch)
    {
        using (var form = new SetupWindow(batch, @"C:\Windows\System32\pc-ready-kit-missing.exe", WorkerProcess.FileDigest(batch)))
        {
            Field("liveDashboard").SetValue(form, false);
            typeof(SetupWindow).GetMethod("StartSetup",
                System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic)
                .Invoke(form, new object[] { "hardware", "", "" });
            var status = (Label)Field("status").GetValue(form);
            Require(status.AccessibleName.IndexOf("could not start", StringComparison.OrdinalIgnoreCase) >= 0,
                "A failed start should be announced. " + status.Text);
            Require(Field("worker").GetValue(form) == null, "A failed start should not keep a process.");
            typeof(SetupWindow).GetMethod("OnTimer",
                System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).Invoke(form, null);
        }
    }

    public static string RunWorker(string batch, string powershell, string mode, string folder,
        Dictionary<string, string> selection, int expectedExit)
    {
        var info = WorkerProcess.StartInfo(powershell, batch, WorkerProcess.FileDigest(batch), mode, folder, selection);
        using (var worker = Process.Start(info))
        {
            var stdout = info.RedirectStandardOutput ? worker.StandardOutput.ReadToEndAsync() : null;
            var stderr = info.RedirectStandardError ? worker.StandardError.ReadToEndAsync() : null;
            if (!worker.WaitForExit(120000))
            {
                worker.Kill();
                throw new TimeoutException(mode + " exceeded the time limit.");
            }

            var logPath = Path.Combine(folder, "worker.log");
            var log = File.Exists(logPath) ? File.ReadAllText(logPath) : "";
            if (stdout != null) { log += stdout.Result; }
            if (stderr != null) { log += stderr.Result; }
            var report = Path.Combine(folder, "report.txt");
            if (worker.ExitCode != expectedExit && File.Exists(report))
            {
                foreach (var line in File.ReadLines(report))
                {
                    if (line.StartsWith("Needs attention - ", StringComparison.Ordinal)) { log += "\n" + line; }
                }
            }
            Require(worker.ExitCode == expectedExit, mode + " exited with " + worker.ExitCode + "\n" + log);
            return log;
        }
    }

    public static string MakeRunFolder(bool elevated)
    {
        return WorkerProcess.RunFolder(elevated);
    }
}
