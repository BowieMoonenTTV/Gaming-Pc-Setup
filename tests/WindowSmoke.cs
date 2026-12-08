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
            Require(start.Text == "Run", "The first run should be labeled Run.");
            Field("ranCurrentMode").SetValue(form, true);
            typeof(SetupWindow).GetMethod("RestoreRunControls",
                System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).Invoke(form, null);
            Require(start.Text == "Run again", "The completed mode should offer Run again.");
            mode.SelectedItem = "Choose apps";
            Require(start.Text == "Run", "The newly selected mode should be labeled Run.");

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
