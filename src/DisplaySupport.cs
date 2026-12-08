using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Windows.Forms;

internal sealed class LiveLabel : Label
{
    internal void SetText(string message, string accessibleName, bool announce)
    {
        if (message == null) { message = ""; }
        if (accessibleName == null) { accessibleName = message; }
        var changed = Text != message || AccessibleName != accessibleName;
        Text = message;
        AccessibleName = accessibleName;
        if (announce && changed && IsHandleCreated)
        {
            AccessibilityNotifyClients(AccessibleEvents.NameChange, -1);
        }
    }

    internal void Announce()
    {
        if (!IsHandleCreated) { return; }
        AccessibilityNotifyClients(AccessibleEvents.NameChange, -1);
    }
}

internal sealed class ProgressTrack : Control
{
    private Color fill;
    private Color empty;
    private int marker;
    private bool waiting;

    internal int Percent { get; set; }

    internal ProgressTrack(Color fill, Color empty)
    {
        this.fill = fill;
        this.empty = empty;
        AccessibleName = "Setup progress";
        AccessibleDescription = "Shows how far the current run has gone.";
        AccessibleRole = AccessibleRole.ProgressBar;
        TabStop = true;
        DoubleBuffered = true;
    }

    internal void SetColors(Color fill, Color empty)
    {
        this.fill = fill;
        this.empty = empty;
        Invalidate();
    }

    internal void Announce()
    {
        if (!IsHandleCreated) { return; }
        AccessibilityNotifyClients(AccessibleEvents.ValueChange, -1);
        AccessibilityNotifyClients(AccessibleEvents.NameChange, -1);
    }

    internal void Tick(bool busy)
    {
        waiting = busy;
        if (busy) { marker = (marker + 1) % 10; }
        Invalidate();
    }

    protected override AccessibleObject CreateAccessibilityInstance()
    {
        return new ProgressAccessibility(this);
    }

    private sealed class ProgressAccessibility : ControlAccessibleObject
    {
        private readonly ProgressTrack track;

        internal ProgressAccessibility(ProgressTrack track) : base(track)
        {
            this.track = track;
        }

        public override AccessibleRole Role
        {
            get { return AccessibleRole.ProgressBar; }
        }

        public override string Value
        {
            get { return track.Percent.ToString(CultureInfo.InvariantCulture) + " percent"; }
            set { }
        }
    }

    protected override void OnPaint(PaintEventArgs e)
    {
        base.OnPaint(e);
        if (ClientSize.Width < 30 || ClientSize.Height < 3) { return; }
        var width = (ClientSize.Width - 27) / 10F;
        using (var track = new SolidBrush(empty))
        using (var completed = new SolidBrush(fill))
        using (var pending = new SolidBrush(Color.FromArgb(74, fill)))
        {
            for (var cell = 0; cell < 10; cell++)
            {
                var rect = new RectangleF(cell * (width + 3), 1, width, ClientSize.Height - 2);
                e.Graphics.FillRectangle(track, rect);
                if (waiting && cell == marker) { e.Graphics.FillRectangle(pending, rect); }
                var portion = Math.Max(0, Math.Min(1, (Percent - cell * 10) / 10F));
                if (portion > 0) { e.Graphics.FillRectangle(completed, rect.X, rect.Y, rect.Width * portion, rect.Height); }
            }
        }
    }
}

internal static class SensorLog
{
    internal static string Read(string path)
    {
        if (!File.Exists(path)) { return "Sensor log unavailable"; }
        if (DateTime.UtcNow - File.GetLastWriteTimeUtc(path) > TimeSpan.FromSeconds(20))
        {
            return "Sensor log paused. Start logging in HWiNFO.";
        }

        using (var file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
        using (var input = new StreamReader(file))
        {
            var header = input.ReadLine();
            if (string.IsNullOrWhiteSpace(header)) { return "Waiting for HWiNFO sensor readings"; }
            var delimiter = Split(header, ';').Count > Split(header, ',').Count ? ';' : ',';
            var columns = Split(header, delimiter);
            if (file.Length > 262144)
            {
                file.Seek(-262144, SeekOrigin.End);
                input.DiscardBufferedData();
                input.ReadLine();
            }
            string line;
            List<string> latest = null;
            while ((line = input.ReadLine()) != null)
            {
                var row = Split(line, delimiter);
                if (row.Count == columns.Count) { latest = row; }
            }
            if (latest == null) { return "Waiting for HWiNFO sensor readings"; }

            string cpu = null;
            var gpus = new List<string>();
            for (var i = 0; i < columns.Count; i++)
            {
                var caption = columns[i].Trim();
                if (caption.IndexOf("[C]", StringComparison.OrdinalIgnoreCase) < 0 &&
                    caption.IndexOf("[\u00b0C]", StringComparison.OrdinalIgnoreCase) < 0) { continue; }
                double value;
                if (!double.TryParse(latest[i].Replace(',', '.'), NumberStyles.Float, CultureInfo.InvariantCulture, out value)
                    || double.IsNaN(value) || value < 0 || value > 160) { continue; }
                var display = value.ToString("0.0", CultureInfo.CurrentCulture) + " \u00b0C";
                if (Regex.IsMatch(caption, @"^CPU\s*(Package|\(Tctl/Tdie\)|Die( \(Average\))?)(\s|\[|$)", RegexOptions.IgnoreCase)
                    && cpu == null) { cpu = display; }
                if (Regex.IsMatch(caption, @"^GPU(?:\s+\d+)?\s+Temperature(\s|\[|$)", RegexOptions.IgnoreCase))
                {
                    gpus.Add(display);
                }
            }

            return "CPU  " + (cpu ?? "Unavailable") + Environment.NewLine +
                "GPU  " + (gpus.Count > 0 ? string.Join(" / ", gpus) : "Unavailable");
        }
    }

    private static List<string> Split(string line, char delimiter)
    {
        var fields = new List<string>();
        var field = new StringBuilder();
        var quoted = false;
        for (var index = 0; index < line.Length; index++)
        {
            var value = line[index];
            if (value == '"')
            {
                if (quoted && index + 1 < line.Length && line[index + 1] == '"') { field.Append('"'); index++; }
                else { quoted = !quoted; }
            }
            else if (value == delimiter && !quoted) { fields.Add(field.ToString()); field.Clear(); }
            else { field.Append(value); }
        }
        fields.Add(field.ToString());
        return fields;
    }
}
