using System.Text;
using System.Text.Json;

namespace GitProfile.LocalAgent;

public static class Program
{
    public static int Main(string[] args)
    {
        var repoRoot = Environment.GetEnvironmentVariable("GITPROFILE_REPO_ROOT")
                       ?? @"C:\Users\Lenovo\Source\repos\gitprofile";

        if (!Directory.Exists(repoRoot))
        {
            Console.Error.WriteLine($"Repo root not found: {repoRoot}");
            return 1;
        }

        var cmd = args.Length > 0 ? args[0].ToLowerInvariant() : "help";

        return cmd switch
        {
            "scan" => Scan(repoRoot),
            "sync" => Sync(repoRoot, args.Skip(1).ToArray()),
            "serve" => Serve(repoRoot),
            "manifest" => ManifestOnly(repoRoot),
            _ => Help()
        };
    }

    private static int Scan(string repoRoot)
    {
        var manifest = TechStackScanner.Scan(repoRoot);
        var outPath = Path.Combine(repoRoot, "tech-stack.manifest.json");
        File.WriteAllText(outPath, TechStackScanner.ToJson(manifest) + "\n", Encoding.UTF8);
        Console.WriteLine($"Scanned {repoRoot}");
        Console.WriteLine($"Tools detected: {manifest.ToolCount}");
        Console.WriteLine($"Manifest written: {outPath}");
        return 0;
    }

    private static int ManifestOnly(string repoRoot)
    {
        var manifestPath = Path.Combine(repoRoot, "tech-stack.manifest.json");
        if (!File.Exists(manifestPath))
        {
            Console.Error.WriteLine("No manifest found. Run `scan` first.");
            return 1;
        }
        Console.Write(File.ReadAllText(manifestPath));
        return 0;
    }

    private static int Sync(string repoRoot, string[] extraArgs)
    {
        var message = "chore: sync local tech-stack manifest [skip ci]";
        foreach (var a in extraArgs)
        {
            if (a.StartsWith("--message=", StringComparison.OrdinalIgnoreCase))
                message = a.Substring("--message=".Length);
        }

        // Stage only the manifest (and any tracked changes the user wants).
        RunGit(repoRoot, "add tech-stack.manifest.json");
        var status = RunGit(repoRoot, "status --porcelain");
        if (string.IsNullOrWhiteSpace(status))
        {
            Console.WriteLine("Nothing to commit.");
            return 0;
        }

        RunGit(repoRoot, $"commit -m \"{message}\"");
        RunGit(repoRoot, "push origin HEAD");
        Console.WriteLine("Synced to GitHub.");
        return 0;
    }

    private static int Serve(string repoRoot)
    {
        Console.WriteLine("Scoped local HTTPS server:");
        Console.WriteLine($"  Root : {repoRoot}");
        Console.WriteLine("  Bind : https://127.0.0.1:54321 (localhost only)");
        Console.WriteLine("  Auth : client certificate required (see scripts/create-local-cert.ps1)");
        Console.WriteLine();
        Console.WriteLine("Start the .NET Kestrel host after installing the .NET SDK:");
        Console.WriteLine("  dotnet run --project src/dotnet-local-agent -- serve");
        return 0;
    }

    private static int Help()
    {
        Console.WriteLine("GitProfile Local Agent — lightweight .NET tool for the gitprofile repo.");
        Console.WriteLine();
        Console.WriteLine("Usage: gitprofile-local-agent <command> [options]");
        Console.WriteLine();
        Console.WriteLine("  scan      Detect installed tech/tools and write tech-stack.manifest.json");
        Console.WriteLine("  sync      Commit + push the manifest to GitHub (origin/main)");
        Console.WriteLine("  manifest  Print the current tech-stack manifest");
        Console.WriteLine("  serve     Show info for the scoped local HTTPS server (Kestrel)");
        Console.WriteLine();
        Console.WriteLine("Environment:");
        Console.WriteLine("  GITPROFILE_REPO_ROOT  defaults to C:\\Users\\Lenovo\\Source\\repos\\gitprofile");
        Console.WriteLine();
        Console.WriteLine("PowerShell equivalents (no .NET SDK required):");
        Console.WriteLine("  scripts/sync-gitprofile.ps1");
        Console.WriteLine("  scripts/detect-windows-tools.ps1");
        Console.WriteLine("  scripts/create-local-cert.ps1");
        return 0;
    }

    private static string RunGit(string repoRoot, string arguments)
    {
        var psi = new System.Diagnostics.ProcessStartInfo
        {
            FileName = "git",
            Arguments = arguments,
            WorkingDirectory = repoRoot,
            RedirectStandardOutput = true,
            RedirectStandardError = true,
            UseShellExecute = false,
            CreateNoWindow = true
        };
        using var proc = System.Diagnostics.Process.Start(psi)!;
        var output = proc.StandardOutput.ReadToEnd();
        var error = proc.StandardError.ReadToEnd();
        proc.WaitForExit();
        if (proc.ExitCode != 0 && !string.IsNullOrWhiteSpace(error))
            Console.Error.WriteLine(error.Trim());
        return output;
    }
}
