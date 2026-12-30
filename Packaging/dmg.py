"""Settings for dmgbuild. Run from the project root with Pillow installed."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

app = Path(defines["app"]).resolve()
files = [str(app)]
icon = str(app / "Contents/Resources/AppIcon.icns")
symlinks = {"Applications": "/Applications"}
icon_locations = {app.name: (146, 175), "Applications": (434, 175)}
icon_size = 92
text_size = 13
window_rect = ((200, 150), (580, 320))
format = "UDZO"
default_view = "icon-view"
show_icon_preview = False
background = str(Path("build/installer.png").resolve())

ink, blue, paper = "#171717", "#254BFA", "#FAF9F3"
image = Image.new("RGB", (1160, 640), paper)
draw = ImageDraw.Draw(image)
fonts = Path("/System/Library/Fonts/Supplemental")
heavy = ImageFont.truetype(str(fonts / "Arial Black.ttf"), 68)
body = ImageFont.truetype(str(fonts / "Arial Bold.ttf"), 29)
x = (image.width - draw.textlength("ClipShelf", heavy)) / 2
draw.text((x, 42), "Clip", font=heavy, fill=ink, anchor="lt")
draw.text((x + draw.textlength("Clip", heavy), 42), "Shelf", font=heavy, fill=blue, anchor="lt")
draw.text((580, 144), "Drag ClipShelf to Applications", font=body, fill=ink, anchor="mm")
for x, y in [(91, 90), (1069, 550)]:
    draw.polygon([(x, y-32), (x+8, y-8), (x+32, y), (x+8, y+8),
                  (x, y+32), (x-8, y+8), (x-32, y), (x-8, y-8)],
                 fill="#FFDA55", outline=ink, width=4)
for offset, fill in [(7, ink), (0, blue)]:
    draw.polygon([(x+offset, y+offset) for x,y in [(480,328), (604,328), (604,293),
                  (678,348), (604,403), (604,368), (480,368)]], fill=fill, outline=ink, width=5)
image.save(background.replace(".png", "@2x.png"))
image.resize((580, 320), Image.Resampling.LANCZOS).save(background)
