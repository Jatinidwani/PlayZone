import glob
import os
from PIL import Image

FRAMES_DIR = r"c:\PlayZone\assets_3d\frames"
OUT_PATH = r"c:\PlayZone\mobile\assets\gifts\car_anim.webp"

os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
files = sorted(glob.glob(os.path.join(FRAMES_DIR, "frame_*.png")))
if not files:
    raise RuntimeError(f"No PNG frames found in {FRAMES_DIR}")

frames = [Image.open(f).convert("RGBA") for f in files]
frames[0].save(
    OUT_PATH,
    format="WEBP",
    save_all=True,
    append_images=frames[1:],
    duration=42,
    loop=0,
    lossless=False,
    quality=82,
    method=4,
)

size_kb = os.path.getsize(OUT_PATH) / 1024.0
print(f"CREATED {OUT_PATH} ({len(frames)} frames, {size_kb:.1f} KB)")
