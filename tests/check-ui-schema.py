#!/usr/bin/env python3
import json
from pathlib import Path

schema = json.loads((Path(__file__).resolve().parent.parent / "config/schema.json").read_text())
palette = schema["properties"]["palette"]["properties"]
wash = palette["wash"]["properties"]

assert palette["surface"]["default"] == "#000000"
assert wash["gradientEnabled"]["default"] is True
assert palette["iconFontFamily"]["x-ui"]["control"] == "font"
assert "appearance" not in schema["properties"]
assert "color" not in schema["properties"]["liquid"]["properties"]
ui_radius = schema["properties"]["ui"]["properties"]["radius"]
assert (ui_radius["minimum"], ui_radius["default"], ui_radius["maximum"]) == (4, 8, 16)
osd_scroll = schema["properties"]["osd"]["properties"]["scrollDirection"]
assert osd_scroll["default"] == "bottom-to-top"
assert osd_scroll["enum"] == ["top-to-bottom", "bottom-to-top"]
for group in (palette, wash):
    for setting in group.values():
        if setting.get("format") == "color":
            value = setting["default"]
            assert len(value) == 7 and value.startswith("#"), value
            int(value[1:], 16)


def luminance(value):
    channels = [int(value[index : index + 2], 16) / 255 for index in (1, 3, 5)]
    linear = [channel / 12.92 if channel <= 0.04045 else ((channel + 0.055) / 1.055) ** 2.4 for channel in channels]
    return sum(channel * weight for channel, weight in zip(linear, (0.2126, 0.7152, 0.0722), strict=True))


def contrast(first, second):
    bright, dim = sorted((luminance(first), luminance(second)), reverse=True)
    return (bright + 0.05) / (dim + 0.05)


for surface in (palette["surface"]["default"], wash["selectedStart"]["default"]):
    assert contrast(palette["muted"]["default"], surface) >= 4.5
assert contrast(palette["action"]["default"], palette["inverse"]["default"]) >= 4.5
assert contrast(palette["rail"]["default"], palette["surface"]["default"]) >= 3
print("palette defaults and contrast: passed")


def leaves(node, prefix):
    for key, value in node["properties"].items():
        if value.get("type") == "object" and "properties" in value:
            yield from leaves(value, prefix + key + ".")
        else:
            yield prefix + key, value


settings = {}
hidden = set()
for category, node in schema["properties"].items():
    if category == "version":
        continue
    if node.get("x-ui", {}).get("hidden"):
        hidden.add(category)
    for path, setting in leaves(node, category + "."):
        settings[path] = setting

glyphs = (Path(__file__).resolve().parent.parent / "ui/components/IconGlyphs.js").read_text()
pages = {page["id"]: page for page in schema["x-ui"]["pages"]}
for page in pages.values():
    assert f"{page['icon']}:" in glyphs, f"page icon {page['icon']} has no glyph"
    assert len({section["id"] for section in page["sections"]}) == len(page["sections"]), page["id"]

for path, setting in settings.items():
    ui = setting.get("x-ui", {})
    if path.split(".")[0] in hidden:
        continue
    page = pages.get(ui.get("page"))
    assert page is not None, f"{path} has no known page"
    assert any(section["id"] == ui.get("section") for section in page["sections"]), f"{path} has no known section"
    dependencies = ui.get("dependsOn", [])
    for dependency in [dependencies] if isinstance(dependencies, str) else dependencies:
        parent = settings[dependency]["x-ui"]
        assert settings[dependency]["type"] == "boolean", f"{path} depends on non-boolean {dependency}"
        # Entries that the user names fill a section of their own.
        if "additionalProperties" in setting:
            continue
        assert (parent.get("page"), parent.get("section")) == (ui["page"], ui["section"]), (
            f"{path} depends on {dependency} in another section"
        )
        assert parent.get("card") == ui.get("card"), f"{path} and {dependency} are not in one card"
print("settings page placement: passed")
