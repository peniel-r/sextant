# Draws assets/sextant.ico: the arc and the arms of a sextant below a star, the same in light and dark (AppDesign I7).
# Only needed to change the icon.
Add-Type -AssemblyName System.Drawing.Common -ErrorAction Ignore
Add-Type -AssemblyName System.Drawing
$images = foreach ($size in 16, 20, 24, 32, 48, 64, 256) {
    $bitmap = [Drawing.Bitmap]::new($size, $size)
    $g = [Drawing.Graphics]::FromImage($bitmap)
    $g.SmoothingMode = 'AntiAlias'
    $g.ScaleTransform($size / 32, $size / 32)
    $night = [Drawing.Color]::FromArgb(255, 38, 46, 92)
    $brass = [Drawing.Color]::FromArgb(255, 240, 180, 72)
    $light = [Drawing.Color]::FromArgb(255, 250, 246, 238)
    $g.FillEllipse([Drawing.SolidBrush]::new($night), 1, 1, 30, 30)
    $pen = [Drawing.Pen]::new($brass, 3)
    $pen.StartCap = $pen.EndCap = 'Round'
    $g.DrawArc($pen, 6, 5, 20, 20, 35, 110)
    $g.DrawLine($pen, 16, 7, 9, 20); $g.DrawLine($pen, 16, 7, 23, 20)
    $g.FillEllipse([Drawing.SolidBrush]::new($light), 13, 4, 6, 6)
    $g.Dispose()
    $stream = [IO.MemoryStream]::new()
    $bitmap.Save($stream, [Drawing.Imaging.ImageFormat]::Png)
    @{ Size = $size; Bytes = $stream.ToArray() }
}
$out = [IO.BinaryWriter]::new([IO.File]::Create("$PSScriptRoot/../assets/sextant.ico"))
$out.Write([uint16]0); $out.Write([uint16]1); $out.Write([uint16]$images.Count)
$offset = 6 + 16 * $images.Count
foreach ($image in $images) {
    $edge = [byte]($image.Size % 256)
    $out.Write($edge); $out.Write($edge); $out.Write([uint16]0); $out.Write([uint16]1); $out.Write([uint16]32)
    $out.Write([uint32]$image.Bytes.Length); $out.Write([uint32]$offset)
    $offset += $image.Bytes.Length
}
foreach ($image in $images) { $out.Write([byte[]]$image.Bytes) }
$out.Close()
