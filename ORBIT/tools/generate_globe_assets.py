"""Regenerate the geographic globe and icon from the bundled Natural Earth data.

Run from the repository root with Pillow installed.
"""
from pathlib import Path
import json
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
assets = root / "ios/ORBIT/Assets.xcassets"
countries = json.loads((root / "backend/data/countries.geojson").read_text(encoding="utf-8"))
earth = assets / "EarthMap.imageset"
earth.mkdir(parents=True, exist_ok=True)
w, h = 2048, 1024
image = Image.new("RGB", (w, h), (12, 30, 55))
draw = ImageDraw.Draw(image)
for y in range(h):
    latitude = abs(y / h - 0.5) * 2
    draw.line((0,y,w,y), fill=(int(12+5*latitude),int(34+6*latitude),int(63+12*latitude)))
def xy(p):
    return ((p[0]+180)/360*w, (90-p[1])/180*h)
def polygons(geometry):
    return geometry["coordinates"] if geometry["type"] == "MultiPolygon" else [geometry["coordinates"]]
palette = [(39,83,104),(42,88,108),(46,91,111),(42,85,106)]
for feature in countries["features"]:
    geometry = feature["geometry"]
    if not geometry:
        continue
    color = palette[sum(map(ord, str(feature["properties"].get("ADM0_A3","")))) % len(palette)]
    for polygon in polygons(geometry):
        for index, ring in enumerate(polygon):
            points = [xy(p) for p in ring]
            if len(points) > 2:
                draw.polygon(points, fill=color if index == 0 else (14,36,66))
for feature in countries["features"]:
    if not feature["geometry"]:
        continue
    for polygon in polygons(feature["geometry"]):
        for ring in polygon:
            points = [xy(p) for p in ring]
            if len(points) > 1:
                draw.line(points, fill=(71,121,139), width=1)
for lon in range(-180,181,15):
    x = xy((lon,0))[0]
    draw.line((x,0,x,h), fill=(40,75,104), width=1)
for lat in range(-75,76,15):
    y = xy((0,lat))[1]
    draw.line((0,y,w,y), fill=(40,75,104), width=1)
image.save(earth / "EarthMap.png", optimize=True)
icon = assets / "AppIcon.appiconset"
icon.mkdir(exist_ok=True)
image = Image.new("RGB", (1024,1024), (7,10,18))
draw = ImageDraw.Draw(image)
for radius, color in [(350,(27,45,72)),(340,(31,63,91)),(305,(21,44,70))]:
    draw.ellipse((512-radius,512-radius,512+radius,512+radius), fill=color)
for x in (-150,0,150):
    draw.ellipse((210+x,207,814-x,817), outline=(72,216,232), width=5)
draw.line((180,512,844,512), fill=(102,140,255), width=7)
draw.ellipse((790,370,830,410), fill=(72,216,232))
image.save(icon / "Icon.png", optimize=True)
print("Regenerated globe and icon.")
