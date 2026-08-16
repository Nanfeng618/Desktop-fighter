param(
    [string]$ClosedMouthSource = "C:\Users\ghy94\Downloads\businessman-kneel-cry-frame-01.png",
    [string]$OpenMouthSource = "C:\Users\ghy94\Downloads\businessman-kneel-cry-frame-02.png"
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Drawing

$processorSource = @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

public static class KneelFrameComposer
{
    public static Rectangle FindAlphaBounds(Bitmap bitmap)
    {
        int left = bitmap.Width;
        int top = bitmap.Height;
        int right = -1;
        int bottom = -1;
        for (int y = 0; y < bitmap.Height; y++)
        {
            for (int x = 0; x < bitmap.Width; x++)
            {
                if (bitmap.GetPixel(x, y).A == 0)
                    continue;
                left = Math.Min(left, x);
                top = Math.Min(top, y);
                right = Math.Max(right, x);
                bottom = Math.Max(bottom, y);
            }
        }
        if (right < left || bottom < top)
            return Rectangle.Empty;
        return Rectangle.FromLTRB(left, top, right + 1, bottom + 1);
    }

    public static Rectangle ValidateSource(string sourcePath)
    {
        using (Bitmap source = new Bitmap(sourcePath))
        {
            if (source.Width != 3072 || source.Height != 4096)
                throw new InvalidOperationException("Expected a 3072x4096 source: " + sourcePath);
            if (source.GetPixel(0, 0).A != 0)
                throw new InvalidOperationException("Source corner is not transparent: " + sourcePath);
            Rectangle bounds = FindAlphaBounds(source);
            if (bounds.IsEmpty)
                throw new InvalidOperationException("Source contains no visible pixels: " + sourcePath);
            if (bounds.Bottom != source.Height)
                throw new InvalidOperationException("Source baseline does not reach y=4096: " + sourcePath);
            return bounds;
        }
    }

    public static Rectangle DownsampleExact(string sourcePath, string outputPath)
    {
        using (Bitmap source = new Bitmap(sourcePath))
        using (Bitmap output = new Bitmap(384, 512, PixelFormat.Format32bppArgb))
        using (Graphics graphics = Graphics.FromImage(output))
        {
            graphics.Clear(Color.Transparent);
            graphics.CompositingMode = CompositingMode.SourceCopy;
            graphics.CompositingQuality = CompositingQuality.HighSpeed;
            graphics.InterpolationMode = InterpolationMode.NearestNeighbor;
            graphics.PixelOffsetMode = PixelOffsetMode.Half;
            graphics.SmoothingMode = SmoothingMode.None;
            graphics.DrawImage(
                source,
                new Rectangle(0, 0, 384, 512),
                new Rectangle(0, 0, source.Width, source.Height),
                GraphicsUnit.Pixel);
            output.Save(outputPath, ImageFormat.Png);
        }
        using (Bitmap verification = new Bitmap(outputPath))
            return FindAlphaBounds(verification);
    }

    public static void BuildSheet(string firstPath, string secondPath, string sheetPath, string previewPath)
    {
        using (Bitmap first = new Bitmap(firstPath))
        using (Bitmap second = new Bitmap(secondPath))
        using (Bitmap sheet = new Bitmap(768, 512, PixelFormat.Format32bppArgb))
        using (Graphics graphics = Graphics.FromImage(sheet))
        {
            graphics.Clear(Color.Transparent);
            graphics.CompositingMode = CompositingMode.SourceCopy;
            graphics.DrawImageUnscaled(first, 0, 0);
            graphics.DrawImageUnscaled(second, 384, 0);
            sheet.Save(sheetPath, ImageFormat.Png);
        }

        using (Bitmap sheet = new Bitmap(sheetPath))
        using (Bitmap preview = new Bitmap(768, 512, PixelFormat.Format32bppArgb))
        using (Graphics graphics = Graphics.FromImage(preview))
        using (Pen baseline = new Pen(Color.FromArgb(180, 80, 220, 120), 1))
        {
            graphics.Clear(Color.FromArgb(255, 74, 74, 74));
            graphics.DrawLine(baseline, 0, 511, 767, 511);
            graphics.DrawImageUnscaled(sheet, 0, 0);
            preview.Save(previewPath, ImageFormat.Png);
        }
    }
}
'@

Add-Type -TypeDefinition $processorSource -ReferencedAssemblies System.Drawing

$projectRoot = Split-Path -Parent $PSScriptRoot
$assetDirectory = Join-Path $projectRoot "assets\fighter\businessman\kneel-cry-v1"
$reviewDirectory = Join-Path $projectRoot "art-review\businessman\kneel-cry-v1"
$sourceDirectory = Join-Path $reviewDirectory "source"
[System.IO.Directory]::CreateDirectory($assetDirectory) | Out-Null
[System.IO.Directory]::CreateDirectory($sourceDirectory) | Out-Null

$closedSourceBounds = [KneelFrameComposer]::ValidateSource($ClosedMouthSource)
$openSourceBounds = [KneelFrameComposer]::ValidateSource($OpenMouthSource)

$closedArchive = Join-Path $sourceDirectory "businessman-kneel-cry-frame-01-adjusted-source.png"
$openArchive = Join-Path $sourceDirectory "businessman-kneel-cry-frame-02-adjusted-source.png"
[System.IO.File]::Copy($ClosedMouthSource, $closedArchive, $true)
[System.IO.File]::Copy($OpenMouthSource, $openArchive, $true)

$closedFramePath = Join-Path $assetDirectory "businessman-kneel-cry-frame-01.png"
$openFramePath = Join-Path $assetDirectory "businessman-kneel-cry-frame-02.png"
$sheetPath = Join-Path $assetDirectory "businessman-kneel-cry-v1-sheet.png"
$previewPath = Join-Path $reviewDirectory "businessman-kneel-cry-v1-qa-preview.png"

$closedOutputBounds = [KneelFrameComposer]::DownsampleExact($ClosedMouthSource, $closedFramePath)
$openOutputBounds = [KneelFrameComposer]::DownsampleExact($OpenMouthSource, $openFramePath)
[KneelFrameComposer]::BuildSheet($closedFramePath, $openFramePath, $sheetPath, $previewPath)

$sourceCenterDeltaX = ($openSourceBounds.Left + $openSourceBounds.Width / 2.0) - ($closedSourceBounds.Left + $closedSourceBounds.Width / 2.0)
$sourceBaselineDeltaY = $openSourceBounds.Bottom - $closedSourceBounds.Bottom
$outputCenterDeltaX = ($openOutputBounds.Left + $openOutputBounds.Width / 2.0) - ($closedOutputBounds.Left + $closedOutputBounds.Width / 2.0)
$outputBaselineDeltaY = $openOutputBounds.Bottom - $closedOutputBounds.Bottom

$metadata = [ordered]@{
    canvas = @{ width = 384; height = 512; baseline_y = 512 }
    animation = @{ frame_count = 2; fps = 3.0; loop = $true }
    processing = @{
        mode = "exact_full_canvas_downsample"
        source_canvas = @{ width = 3072; height = 4096 }
        scale = 0.125
        interpolation = "nearest_neighbor"
        automatic_alignment = $false
        color_keying_or_background_removal = $false
    }
    source = @(
        @{ name = "closed_mouth"; bounds = @{ x = $closedSourceBounds.X; y = $closedSourceBounds.Y; width = $closedSourceBounds.Width; height = $closedSourceBounds.Height } },
        @{ name = "open_mouth"; bounds = @{ x = $openSourceBounds.X; y = $openSourceBounds.Y; width = $openSourceBounds.Width; height = $openSourceBounds.Height } }
    )
    output = @(
        @{ name = "closed_mouth"; bounds = @{ x = $closedOutputBounds.X; y = $closedOutputBounds.Y; width = $closedOutputBounds.Width; height = $closedOutputBounds.Height } },
        @{ name = "open_mouth"; bounds = @{ x = $openOutputBounds.X; y = $openOutputBounds.Y; width = $openOutputBounds.Width; height = $openOutputBounds.Height } }
    )
    drift = @{
        source_center_x_pixels = $sourceCenterDeltaX
        source_baseline_y_pixels = $sourceBaselineDeltaY
        output_center_x_pixels = $outputCenterDeltaX
        output_baseline_y_pixels = $outputBaselineDeltaY
    }
}
$metadataPath = Join-Path $assetDirectory "businessman-kneel-cry-v1.json"
[System.IO.File]::WriteAllText(
    $metadataPath,
    ($metadata | ConvertTo-Json -Depth 8),
    [System.Text.UTF8Encoding]::new($false))

Write-Output ("Source closed bounds: {0}" -f $closedSourceBounds)
Write-Output ("Source open bounds:   {0}" -f $openSourceBounds)
Write-Output ("Output closed bounds: {0}" -f $closedOutputBounds)
Write-Output ("Output open bounds:   {0}" -f $openOutputBounds)
Write-Output ("Output drift: centerX={0:N2}px baselineY={1}px" -f $outputCenterDeltaX, $outputBaselineDeltaY)
Write-Output ("Wrote sprite sheet: {0}" -f $sheetPath)
