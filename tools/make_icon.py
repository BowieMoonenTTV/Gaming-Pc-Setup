"""Build the PC Ready Kit icon sizes from assets/icon-source.png."""
from pathlib import Path
import base64
import struct
import io

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets" / "icon-source.png"
OUT = ROOT / "assets"
SIZES = (16, 24, 32, 48, 64, 128, 256)
# The source is a rounded square on a near-white field. Radius measured from the art.
RADIUS = 210


def near_white(pixel):
    red, green, blue = pixel[:3]
    return red >= 240 and green >= 240 and blue >= 240


def rounded_mask(image):
    """Keep the rounded square and clear the outside corners."""
    image = image.convert("RGBA")
    width, height = image.size
    pixels = image.load()
    left, top, right, bottom = 4, 3, 1019, 1021
    radius = RADIUS
    for y in range(height):
        for x in range(width):
            red, green, blue, alpha = pixels[x, y]
            if outside(x, y, left, top, right, bottom, radius) or near_white((red, green, blue, alpha)):
                pixels[x, y] = (red, green, blue, 0)
            else:
                pixels[x, y] = (red, green, blue, 255)
    cropped = image.crop(image.getbbox())
    side = max(cropped.size)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.paste(cropped, ((side - cropped.width) // 2, (side - cropped.height) // 2))
    return square


def outside(x, y, left, top, right, bottom, radius):
    if x < left or y < top or x > right or y > bottom:
        return True
    center_x = x
    center_y = y
    if x < left + radius and y < top + radius:
        center_x, center_y = left + radius, top + radius
    elif x > right - radius and y < top + radius:
        center_x, center_y = right - radius, top + radius
    elif x < left + radius and y > bottom - radius:
        center_x, center_y = left + radius, bottom - radius
    elif x > right - radius and y > bottom - radius:
        center_x, center_y = right - radius, bottom - radius
    else:
        return False
    dx = x - center_x
    dy = y - center_y
    return dx * dx + dy * dy > radius * radius


def downscale(image, size):
    # Area averaging keeps the pixel-art shapes readable at 16 and 32.
    return image.resize((size, size), Image.Resampling.BOX)


def png_bytes(image):
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return buffer.getvalue()


def write_ico(path, images):
    blobs = [png_bytes(image) for image in images]
    count = len(blobs)
    header = struct.pack("<HHH", 0, 1, count)
    entries = b""
    payload = b""
    offset = 6 + 16 * count
    for image, blob in zip(images, blobs):
        width = 0 if image.width >= 256 else image.width
        height = 0 if image.height >= 256 else image.height
        entries += struct.pack("<BBBBHHII", width, height, 0, 0, 1, 32, len(blob), offset)
        offset += len(blob)
        payload += blob
    path.write_bytes(header + entries + payload)


def write_icon_source(ico_path):
    encoded = base64.b64encode(ico_path.read_bytes()).decode("ascii")
    lines = ['using System;', 'using System.Drawing;', 'using System.IO;', '', 'internal static class AppIcon', '{', '    internal const string Base64 =']
    width = 100
    for start in range(0, len(encoded), width):
        chunk = encoded[start:start + width]
        prefix = '        "' if start == 0 else '        + "'
        lines.append(prefix + chunk + '"')
    lines[-1] = lines[-1] + ';'
    lines.extend([
        '',
        '    internal static byte[] Bytes()',
        '    {',
        '        return Convert.FromBase64String(Base64);',
        '    }',
        '',
        '    internal static Icon Load()',
        '    {',
        '        using (var stream = new MemoryStream(Bytes()))',
        '        {',
        '            return new Icon(stream);',
        '        }',
        '    }',
        '}',
        '',
    ])
    (ROOT / "src" / "AppIcon.cs").write_text("\n".join(lines), encoding="ascii")


def main():
    source = rounded_mask(Image.open(SOURCE))
    sized = [downscale(source, size) for size in SIZES]
    for image in sized:
        image.save(OUT / ("icon-%d.png" % image.width))
    downscale(source, 512).save(OUT / "icon-512.png")
    write_ico(OUT / "pc-ready-kit.ico", sized)
    write_icon_source(OUT / "pc-ready-kit.ico")
    print("wrote", len(sized), "sizes")


if __name__ == "__main__":
    main()
