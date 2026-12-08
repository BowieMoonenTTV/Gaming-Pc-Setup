using System;
using System.Diagnostics;
using System.IO;
using System.IO.MemoryMappedFiles;
using System.Text;

internal static class HWiNFOFeed
{
    private const int HeaderBytes = 44;
    private const int MaxBytes = 8 * 1024 * 1024;

    internal static string Read()
    {
        try
        {
            using (var section = MemoryMappedFile.OpenExisting(@"Global\HWiNFO_SENS_SM2", MemoryMappedFileRights.Read))
            using (var view = section.CreateViewAccessor(0, 0, MemoryMappedFileAccess.Read))
            {
                var length = (int)Math.Min(view.Capacity, MaxBytes);
                if (length < HeaderBytes) { return null; }
                var header = new byte[HeaderBytes];
                view.ReadArray(0, header, 0, header.Length);
                var end = DataEnd(header, length);
                if (end == 0) { return null; }
                var data = new byte[end];
                view.ReadArray(0, data, 0, data.Length);
                if (view.ReadInt64(12) != BitConverter.ToInt64(data, 12)) { return null; }
                return Parse(data, (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds);
            }
        }
        catch (IOException) { return null; }
        catch (UnauthorizedAccessException) { return null; }
        catch (PlatformNotSupportedException) { return null; }
    }

    // HWiNFO SM2 header and records. Layout reference:
    // https://github.com/Seraksab/Hwinfo.SharedMemory.Net
    private static int DataEnd(byte[] header, int available)
    {
        if (header.Length < HeaderBytes || BitConverter.ToUInt32(header, 0) != 0x53695748) { return 0; }
        var sensorOffset = BitConverter.ToUInt32(header, 20);
        var sensorStride = BitConverter.ToUInt32(header, 24);
        var sensorCount = BitConverter.ToUInt32(header, 28);
        var readingOffset = BitConverter.ToUInt32(header, 32);
        var readingStride = BitConverter.ToUInt32(header, 36);
        var readingCount = BitConverter.ToUInt32(header, 40);
        if (sensorOffset < HeaderBytes || readingOffset < HeaderBytes || sensorStride < 264 ||
            readingStride < 292 || sensorCount > 4096 || readingCount > 20000) { return 0; }
        var sensorEnd = (ulong)sensorOffset + (ulong)sensorStride * sensorCount;
        var readingEnd = (ulong)readingOffset + (ulong)readingStride * readingCount;
        var end = Math.Max(sensorEnd, readingEnd);
        return end <= (ulong)available ? (int)end : 0;
    }

    internal static string Parse(byte[] data, long now)
    {
        if (DataEnd(data, data.Length) == 0) { return null; }
        var updated = BitConverter.ToInt64(data, 12);
        if (updated < now - 90 || updated > now + 120) { return null; }
        var sensorOffset = BitConverter.ToUInt32(data, 20);
        var sensorStride = BitConverter.ToUInt32(data, 24);
        var sensorCount = BitConverter.ToUInt32(data, 28);
        var count = BitConverter.ToUInt32(data, 40);
        var stride = BitConverter.ToUInt32(data, 36);
        var offset = BitConverter.ToUInt32(data, 32);
        var cpu = "";
        var gpu = "";
        var cpuRank = 0;
        var gpuRank = 0;
        for (uint index = 0; index < count; index++)
        {
            var record = (int)(offset + index * stride);
            if (BitConverter.ToUInt32(data, record) != 1) { continue; }
            var sensor = BitConverter.ToUInt32(data, record + 4);
            if (sensor >= sensorCount) { continue; }
            var label = ReadText(data, record + 12, 128);
            var group = ReadText(data, (int)(sensorOffset + sensor * sensorStride) + 8, 128);
            var units = ReadText(data, record + 268, 16);
            var value = BitConverter.ToDouble(data, record + 284);
            var fahrenheit = units.EndsWith("F", StringComparison.OrdinalIgnoreCase);
            if (fahrenheit) { value = (value - 32) * 5 / 9; }
            if ((!fahrenheit && !units.EndsWith("C", StringComparison.OrdinalIgnoreCase)) ||
                double.IsNaN(value) || value < -60 || value > 150) { continue; }

            var rank = label == "CPU Package" || label == "CPU (Tctl/Tdie)" ? 3 :
                label == "CPU Die (average)" || label == "CPU (Tdie)" ? 2 :
                label == "CPU Temperature" && group.IndexOf("CPU", StringComparison.OrdinalIgnoreCase) >= 0 ? 1 : 0;
            if (rank > cpuRank)
            {
                cpuRank = rank;
                cpu = "CPU " + value.ToString("0.#") + " \u00b0C";
            }
            rank = label == "GPU Temperature" || label == "GPU Core Temperature" ? 2 :
                label == "GPU Hot Spot Temperature" ? 1 : 0;
            if (rank > gpuRank)
            {
                gpuRank = rank;
                gpu = (rank == 1 ? "GPU hotspot " : "GPU ") + value.ToString("0.#") + " \u00b0C";
            }
        }
        if (cpuRank == 0 && gpuRank == 0) { return "HWiNFO connected\nCPU/GPU temperatures unavailable"; }
        return "HWiNFO live\n" + (cpu + "   " + gpu).Trim();
    }

    private static string ReadText(byte[] data, int offset, int width)
    {
        var end = Array.IndexOf<byte>(data, 0, offset, width);
        return Encoding.Default.GetString(data, offset, end < 0 ? width : end - offset).Trim();
    }

    internal static bool OpenInstalledMonitor()
    {
        foreach (var name in new[] { "HWiNFO64", "HWiNFO_ARM64" })
        {
            foreach (var running in Process.GetProcessesByName(name))
            {
                using (running)
                {
                    if (running.SessionId == Process.GetCurrentProcess().SessionId) { return true; }
                }
            }
        }

        foreach (var root in new[] { Environment.SpecialFolder.ProgramFiles, Environment.SpecialFolder.ProgramFilesX86 })
        {
            foreach (var name in new[] { "HWiNFO64.exe", "HWiNFO_ARM64.exe" })
            {
                var path = Path.Combine(Environment.GetFolderPath(root), "HWiNFO64", name);
                if (!Path.IsPathRooted(path) || !File.Exists(path)) { continue; }
                using (Process.Start(new ProcessStartInfo(path) {
                    UseShellExecute = true, WorkingDirectory = Path.GetDirectoryName(path)
                })) { return true; }
            }
        }
        return false;
    }
}
