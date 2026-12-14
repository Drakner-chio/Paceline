"""Renders the banners in banners.html to ../images/paceline-N.jpg (2x)."""
import os, sys
from playwright.sync_api import sync_playwright
from PIL import Image
here = os.path.dirname(os.path.abspath(__file__))
out = os.path.join(here, "..", "images")
os.makedirs(out, exist_ok=True)
chrome = sys.argv[1] if len(sys.argv) > 1 else None
with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=chrome) if chrome else p.chromium.launch()
    page = browser.new_page(device_scale_factor=2)
    page.goto("file://" + os.path.join(here, "banners.html"))
    page.wait_for_timeout(800)
    n = page.locator("section.banner").count()
    for i in range(1, n + 1):
        png = os.path.join(out, "paceline-%d.png" % i)
        page.locator("#b%d" % i).screenshot(path=png)
        Image.open(png).convert("RGB").save(png[:-4] + ".jpg", quality=90)
    browser.close()
print("ok")
