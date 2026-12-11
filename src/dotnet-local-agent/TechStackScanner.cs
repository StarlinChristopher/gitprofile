using System.Text;
using System.Text.Json;

namespace GitProfile.LocalAgent;

/// <summary>
/// Lightweight, read-only scanner that inventories the tools/tech used in the
/// gitprofile repository. It never writes to the repo — it only produces a
/// manifest that the sync step can commit.
/// </summary>
public static class TechStackScanner
{
    private readonly static string[] _knownDotNet = new[]
    {
        ".NET", "ASP.NET Core", "WPF", "WinForms", "MAUI", "Blazor", "Entity Framework",
        "MSBuild", "NuGet", "Visual Studio", "VSIX", "C#", "F#", "Visual Basic",
        "PowerShell", "Windows Terminal", "winget"
    };

    private readonly static string[] _knownWeb = new[]
    {
        "React", "TypeScript", "JavaScript", "Vite", "Vue", "Angular", "Next.js",
        "Tailwind CSS", "daisyUI", "Node.js", "Express", "Playwright", "Vitest",
        "Docker", "Nginx", "GitHub Actions", "Git", "GitHub"
    };

    public class ToolEntry
    {
        public string Name { get; set; } = string.Empty;
        public string Category { get; set; } = string.Empty;
        public string EvidenceFile { get; set; } = string.Empty;
        public string? Version { get; set; }
        public bool Lightweight { get; set; } = true;
    }

    public class Manifest
    {
        public string GeneratedAt { get; set; } = string.Empty;
        public string RepoRoot { get; set; } = string.Empty;
        public List<ToolEntry> Tools { get; set; } = new();
        public int ToolCount => Tools.Count;
    }

    public static Manifest Scan(string repoRoot)
    {
        var manifest = new Manifest
        {
            GeneratedAt = DateTimeOffset.UtcNow.ToString("o"),
            RepoRoot = repoRoot,
        };

        foreach (var file in Directory.EnumerateFiles(repoRoot, "*", SearchOption.AllDirectories)
                     .Where(f => !IsIgnored(f, repoRoot))
                     .OrderBy(f => f))
        {
            var rel = Path.GetRelativePath(repoRoot, file);
            var name = Path.GetFileName(file);

            switch (name.ToLowerInvariant())
            {
                case "package.json":
                    ScanPackageJson(file, manifest);
                    break;
                case "gitprofile.config.ts":
                    ScanConfigTs(file, manifest);
                    break;
                case var _ when name.EndsWith(".csproj", StringComparison.OrdinalIgnoreCase):
                    ScanCsproj(file, manifest);
                    break;
                case var _ when name.EndsWith(".sln", StringComparison.OrdinalIgnoreCase):
                    manifest.Tools.Add(new ToolEntry
                    {
                        Name = "Visual Studio Solution",
                        Category = ".NET",
                        EvidenceFile = rel,
                        Lightweight = true
                    });
                    break;
                case var _ when name.StartsWith("dockerfile", StringComparison.OrdinalIgnoreCase):
                    manifest.Tools.Add(new ToolEntry
                    {
                        Name = "Docker",
                        Category = "Containers",
                        EvidenceFile = rel,
                        Lightweight = true
                    });
                    break;
                case var _ when name.EndsWith(".vsix", StringComparison.OrdinalIgnoreCase):
                    manifest.Tools.Add(new ToolEntry
                    {
                        Name = "Visual Studio Extension (VSIX)",
                        Category = ".NET",
                        EvidenceFile = rel,
                        Lightweight = false
                    });
                    break;
            }
        }

        // Deduplicate by name + category.
        manifest.Tools = manifest.Tools
            .GroupBy(t => $"{t.Category}|{t.Name}")
            .Select(g => g.First())
            .OrderBy(t => t.Category)
            .ThenBy(t => t.Name)
            .ToList();

        return manifest;
    }

    private static void ScanPackageJson(string file, Manifest manifest)
    {
        string json;
        try { json = File.ReadAllText(file); }
        catch { return; }

        using var doc = JsonDocument.Parse(json);
        var root = doc.RootElement;

        foreach (var section in new[] { "dependencies", "devDependencies" })
        {
            if (!root.TryGetProperty(section, out var deps)) continue;
            foreach (var dep in deps.EnumerateObject())
            {
                var name = dep.Name;
                var category = CategorizeJs(name);
                manifest.Tools.Add(new ToolEntry
                {
                    Name = name,
                    Category = category,
                    EvidenceFile = Path.GetRelativePath(Path.GetDirectoryName(file)! ?? string.Empty, file),
                    Version = dep.Value.GetString(),
                    Lightweight = IsLightweightJs(name)
                });
            }
        }
    }

    private static void ScanConfigTs(string file, Manifest manifest)
    {
        string text;
        try { text = File.ReadAllText(file); }
        catch { return; }

        foreach (var skill in _knownWeb.Concat(_knownDotNet))
        {
            if (text.Contains(skill, StringComparison.OrdinalIgnoreCase))
            {
                manifest.Tools.Add(new ToolEntry
                {
                    Name = skill,
                    Category = _knownDotNet.Contains(skill) ? ".NET / Windows" : "Web",
                    EvidenceFile = Path.GetRelativePath(Path.GetDirectoryName(file)! ?? string.Empty, file),
                    Lightweight = true
                });
            }
        }
    }

    private static void ScanCsproj(string file, Manifest manifest)
    {
        string text;
        try { text = File.ReadAllText(file); }
        catch { return; }

        manifest.Tools.Add(new ToolEntry
        {
            Name = ".NET SDK / MSBuild project",
            Category = ".NET",
            EvidenceFile = Path.GetRelativePath(Path.GetDirectoryName(file)! ?? string.Empty, file),
            Lightweight = true
        });

        foreach (var tfm in new[] { "net8.0", "net9.0", "net10.0", "net472", "net48", "net481", "netstandard2.0", "netstandard2.1" })
        {
            if (text.Contains(tfm, StringComparison.Ordinal))
            {
                manifest.Tools.Add(new ToolEntry
                {
                    Name = tfm,
                    Category = ".NET",
                    EvidenceFile = Path.GetRelativePath(Path.GetDirectoryName(file)! ?? string.Empty, file),
                    Lightweight = true
                });
                break;
            }
        }
    }

    private static string CategorizeJs(string name)
    {
        var lower = name.ToLowerInvariant();
        if (lower.Contains("react") || lower.Contains("vite") || lower.Contains("tailwind") ||
            lower.Contains("daisyui") || lower.Contains("three") || lower.Contains("shader"))
            return "Web";
        if (lower.Contains("playwright") || lower.Contains("vitest") || lower.Contains("eslint") ||
            lower.Contains("prettier") || lower.Contains("commitlint"))
            return "Tooling";
        if (lower.Contains("express") || lower.Contains("tsx") || lower.Contains("axios"))
            return "Server";
        return "JavaScript";
    }

    private static bool IsLightweightJs(string name)
    {
        var lower = name.ToLowerInvariant();
        // Heavy client-side UI/3D runtimes are marked non-lightweight.
        return !(lower.Contains("three") || lower.Contains("@react-three") ||
                 lower.Contains("liquid-glass") || lower.Contains("shadergradient"));
    }

    private static bool IsIgnored(string file, string repoRoot)
    {
        var rel = Path.GetRelativePath(repoRoot, file).Replace('\\', '/');
        var ignored = new[]
        {
            "node_modules/", ".git/", "dist/", "build/", "out/", "bin/", "obj/",
            "test-results/", ".venv/", ".next/", ".cache/", "coverage/", "playwright-report/"
        };
        return ignored.Any(p => rel.StartsWith(p, StringComparison.OrdinalIgnoreCase)) ||
               rel.Contains("/.git/");
    }

    public static string ToJson(Manifest manifest)
    {
        var options = new JsonSerializerOptions { WriteIndented = true };
        return JsonSerializer.Serialize(manifest, options);
    }
}
