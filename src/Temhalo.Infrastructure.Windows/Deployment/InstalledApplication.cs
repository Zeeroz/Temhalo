using System.Diagnostics;
using Microsoft.Win32;

namespace Temhalo.Infrastructure.Windows.Deployment;

public static class InstalledApplication
{
    private const string InnoUninstallKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo_is1";
    private const string LegacyNsisUninstallKey = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\Temhalo";

    public static bool IsCurrentInstallation(string baseDirectory)
    {
        using var registry = RegistryKey.OpenBaseKey(RegistryHive.CurrentUser, RegistryView.Registry64);
        return MatchesRegistration(registry, InnoUninstallKey, baseDirectory, "unins000.exe") ||
            MatchesRegistration(registry, LegacyNsisUninstallKey, baseDirectory, "Uninstall.exe");
    }

    private static bool MatchesRegistration(RegistryKey registry, string subKey, string baseDirectory, string uninstallerFile)
    {
        using var key = registry.OpenSubKey(subKey);
        return key?.GetValue("InstallLocation") is string location && Path.IsPathFullyQualified(location) &&
            Path.TrimEndingDirectorySeparator(Path.GetFullPath(location)).Equals(Path.TrimEndingDirectorySeparator(Path.GetFullPath(baseDirectory)), StringComparison.OrdinalIgnoreCase) &&
            File.Exists(Path.Combine(baseDirectory, uninstallerFile));
    }

    public static async Task LaunchInstallerAsync(DownloadedUpdate update, string baseDirectory, CancellationToken token)
    {
        if (!IsCurrentInstallation(baseDirectory)) throw new InvalidOperationException("Cette copie est portable ou de développement. Utilisez l’installeur depuis GitHub pour bénéficier des mises à jour intégrées.");
        await GitHubUpdateService.VerifyAsync(update, token).ConfigureAwait(false);
        // The Inno Setup installer waits for this process to exit via /WAITPID, then upgrades
        // the registered per-user location while leaving the user's data directory untouched.
        using var process = Process.Start(new ProcessStartInfo(update.FilePath) { UseShellExecute = true, Arguments = $"/WAITPID={Environment.ProcessId}" })
            ?? throw new IOException("Impossible de démarrer l’installeur.");
    }
}
