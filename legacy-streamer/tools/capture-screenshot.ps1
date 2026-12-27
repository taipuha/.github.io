[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ExePath,
    [Parameter(Mandatory = $true)][string]$OutputPath
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

Add-Type -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class PicoCastScreenshotNative
{
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT
    {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hwnd);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hwnd, int command);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hwnd, out RECT rectangle);

    public static void Capture(IntPtr hwnd, string outputPath)
    {
        ShowWindow(hwnd, 9); // SW_RESTORE
        SetForegroundWindow(hwnd);
        RECT rectangle;
        if (!GetWindowRect(hwnd, out rectangle))
            throw new InvalidOperationException("GetWindowRect failed for PicoCast.");
        int width = rectangle.Right - rectangle.Left;
        int height = rectangle.Bottom - rectangle.Top;
        if (width <= 0 || height <= 0)
            throw new InvalidOperationException("PicoCast has an invalid window rectangle.");
        using (Bitmap bitmap = new Bitmap(width, height))
        using (Graphics graphics = Graphics.FromImage(bitmap))
        {
            graphics.CopyFromScreen(
                rectangle.Left,
                rectangle.Top,
                0,
                0,
                new Size(width, height));
            bitmap.Save(outputPath, ImageFormat.Png);
        }
    }
}
'@

$parent = Split-Path $OutputPath -Parent
if ($parent) {
    New-Item -ItemType Directory -Path $parent -Force | Out-Null
}

$workingDirectory = Split-Path $ExePath -Parent
$app = Start-Process -FilePath $ExePath -WorkingDirectory $workingDirectory -PassThru
try {
    $handle = [IntPtr]::Zero
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        $app.Refresh()
        if ($app.MainWindowHandle.ToInt64() -ne 0) {
            $handle = $app.MainWindowHandle
            break
        }
        Start-Sleep -Seconds 1
    }
    if ($handle.ToInt64() -eq 0) {
        throw 'PicoCast did not create a main window within 30 seconds.'
    }

    # Let WinForms finish its first paint before capturing the window.
    Start-Sleep -Seconds 4
    [PicoCastScreenshotNative]::Capture($handle, $OutputPath)
    Write-Host "Screenshot saved: $OutputPath"
}
finally {
    if (-not $app.HasExited) {
        $app.CloseMainWindow()
        if (-not $app.WaitForExit(5000)) {
            $app.Kill()
        }
    }
    $app.Dispose()
}
