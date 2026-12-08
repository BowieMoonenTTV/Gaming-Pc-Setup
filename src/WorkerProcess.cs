using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Security.Cryptography;
using System.Security.Principal;
using System.Text;

internal static class WorkerProcess
{
    internal static bool RequiresElevation(string mode)
    {
        return mode != "overview" && mode != "hardware" && mode != "drivers" && mode != "preview";
    }

    internal static string FileDigest(string path)
    {
        using (var file = File.OpenRead(path))
        using (var sha = SHA256.Create())
        {
            return Convert.ToBase64String(sha.ComputeHash(file));
        }
    }

    internal static string RunFolder(bool elevated)
    {
        var root = elevated
            ? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Windows), "Temp")
            : Path.GetTempPath();
        var path = Path.Combine(root, "pc-ready-kit-" + Guid.NewGuid().ToString("N"));
        if (!elevated) { Directory.CreateDirectory(path); }
        return path;
    }

    // Elevated reports and the log live in a new folder whose ACL grants the
    // initiating desktop account read access. Only administrators can write it.
    private const string SecureFolder = @"
$folder = [IO.DirectoryInfo]::new($env:GAMING_PC_SETUP_DIR)
if ($folder.Exists -or ([IO.File]::GetAttributes($folder.Parent.FullName) -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Could not create a secure setup folder.'
}
$acl = [Security.AccessControl.DirectorySecurity]::new()
$acl.SetAccessRuleProtection($true,$false)
$owner = [Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')
$acl.SetOwner($owner)
foreach ($sid in @('S-1-5-18','S-1-5-32-544',$env:GAMING_PC_STARTED_BY)) {
    $rights = if ($sid -eq $env:GAMING_PC_STARTED_BY) { 'ReadAndExecute,Synchronize' } else { 'FullControl' }
    $rule = [Security.AccessControl.FileSystemAccessRule]::new([Security.Principal.SecurityIdentifier]::new($sid),$rights,'ContainerInherit,ObjectInherit','None','Allow')
    $acl.AddAccessRule($rule)
}
$folder.Create($acl)
$folder.Refresh()
$actual = $folder.GetAccessControl()
$rules = @($actual.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier]))
$expected = @($acl.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]))
if (($folder.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
    $actual.GetOwner([Security.Principal.SecurityIdentifier]) -ne $owner -or
    -not $actual.AreAccessRulesProtected -or $rules.Count -ne $expected.Count) {
    throw 'Could not verify the setup folder permissions.'
}
foreach ($rule in $expected) {
    if (-not @($rules | Where-Object {
        $_.IdentityReference -eq $rule.IdentityReference -and
        $_.AccessControlType -eq $rule.AccessControlType -and
        $_.FileSystemRights -eq $rule.FileSystemRights -and
        $_.InheritanceFlags -eq $rule.InheritanceFlags -and
        $_.PropagationFlags -eq $rule.PropagationFlags -and -not $_.IsInherited
    }).Count) {
        throw 'Could not verify the setup folder permissions.'
    }
}
";

    internal static ProcessStartInfo StartInfo(string powershell, string batch, string digest,
        string mode, string directory, IDictionary<string, string> selection)
    {
        var elevated = RequiresElevation(mode);
        var requestUac = false;
        var sid = "";
        if (elevated)
        {
            using (var user = WindowsIdentity.GetCurrent())
            {
                sid = user.User.Value;
                requestUac = !new WindowsPrincipal(user).IsInRole(WindowsBuiltInRole.Administrator);
            }
        }

        var command = new StringBuilder("$ErrorActionPreference='Stop'; $ProgressPreference='SilentlyContinue';\n");
        SetVariable(command, "GAMING_PC_SETUP_FILE", batch);
        SetVariable(command, "GAMING_PC_SETUP_DIR", directory);
        SetVariable(command, "GAMING_PC_SETUP_MODE", mode);
        SetVariable(command, "GAMING_PC_STARTED_BY", sid);
        foreach (var item in selection) { SetVariable(command, item.Key, item.Value); }

        var engine = @"$bytes = [IO.File]::ReadAllBytes($env:GAMING_PC_SETUP_FILE)
$sha = [Security.Cryptography.SHA256]::Create()
if ([Convert]::ToBase64String($sha.ComputeHash($bytes)) -cne '" + digest + @"') {
    throw 'The batch changed after launch. Close Setup and reopen the downloaded batch.'
}
$source = [Text.Encoding]::ASCII.GetString($bytes)
$engine = ($source -split '(?m)^:SETUP_GUI\r?$',2)[0] -split '(?m)^:SETUP_ENGINE\r?$',2
& ([scriptblock]::Create($engine[1]))
";
        if (elevated)
        {
            command.AppendLine(SecureFolder);
            command.AppendLine("& {");
            command.AppendLine("$PSDefaultParameterValues['Out-File:Width'] = 220");
            command.AppendLine("try {");
            command.AppendLine(engine);
            command.AppendLine("} catch { Write-Error -ErrorAction Continue $_; exit 1 }");
            command.AppendLine("} *> (Join-Path $env:GAMING_PC_SETUP_DIR 'worker.log'); exit $LASTEXITCODE");
        }
        else
        {
            command.Append(engine);
        }

        return new ProcessStartInfo(powershell) {
            Arguments = "-NoLogo -NoProfile -NonInteractive -WindowStyle Hidden -EncodedCommand "
                + Convert.ToBase64String(Encoding.Unicode.GetBytes(command.ToString())),
            UseShellExecute = requestUac, Verb = requestUac ? "runas" : "",
            CreateNoWindow = !requestUac, WindowStyle = ProcessWindowStyle.Hidden,
            WorkingDirectory = Environment.SystemDirectory,
            RedirectStandardOutput = !requestUac, RedirectStandardError = !requestUac
        };
    }

    private static void SetVariable(StringBuilder command, string name, string value)
    {
        // Base64 is for quoting paths, including names with apostrophes and Unicode.
        command.Append("$env:").Append(name).Append(" = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String('")
            .Append(Convert.ToBase64String(Encoding.UTF8.GetBytes(value ?? ""))).AppendLine("'))");
    }
}

internal sealed class WorkerLog : IDisposable
{
    private readonly string path;
    private readonly char[] buffer = new char[4096];
    private readonly StringBuilder line = new StringBuilder();
    private StreamReader reader;

    internal WorkerLog(string directory)
    {
        path = Path.Combine(directory, "worker.log");
    }

    internal void Read(Action<string> output, bool finished)
    {
        try
        {
            if (reader == null && File.Exists(path))
            {
                reader = new StreamReader(new FileStream(path, FileMode.Open, FileAccess.Read,
                    FileShare.ReadWrite | FileShare.Delete), Encoding.Unicode, true);
            }
            if (reader == null) { return; }

            for (var chunk = 0; finished || chunk < 32; chunk++)
            {
                var count = reader.Read(buffer, 0, buffer.Length);
                if (count == 0) { break; }
                for (var index = 0; index < count; index++)
                {
                    var character = buffer[index];
                    if (character == '\r' || character == '\n')
                    {
                        if (line.Length > 0) { output(line.ToString()); line.Clear(); }
                    }
                    else if (line.Length < 8192) { line.Append(character); }
                }
            }
            if (finished && line.Length > 0) { output(line.ToString()); line.Clear(); }
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    public void Dispose()
    {
        if (reader != null) { reader.Dispose(); }
    }
}
