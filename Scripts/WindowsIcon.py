"""Pack the PNG sizes from make icon into an ICO file, without transcoding."""
import struct
from pathlib import Path

sizes = [16, 32, 64, 128, 256]
directory = Path(".build/ClipRinse.iconset")
chunks = []
offset = 6 + 16 * len(sizes)
with open("Windows/ClipRinse/ClipRinse.ico", "wb") as output:
    output.write(struct.pack("<HHH", 0, 1, len(sizes)))
    for size in sizes:
        name = f"icon_{size}x{size}.png" if size != 64 else "icon_32x32@2x.png"
        png = (directory / name).read_bytes()
        output.write(struct.pack("<BBBBHHII", size % 256, size % 256, 0, 0, 1, 32, len(png), offset))
        offset += len(png)
        chunks.append(png)
    output.writelines(chunks)
