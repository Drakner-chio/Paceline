# CurseForge banners

Source of the images in `docs/images/`, made the same way as Syncline's, GearShare's and Gatherline's.
Put the fonts (Space Grotesk and Inter, OFL: `npm pack @fontsource-variable/space-grotesk @fontsource-variable/inter`,
the `*-latin-wght-normal.woff2` files) into `fonts/` (not in git), then:

```
pip install playwright pillow
python3 docs/banner-source/render.py [path to chrome]
```

renders every `.banner` section at 2x into `docs/images/paceline-N.jpg`.

The banners are illustrations in Paceline's look, not screenshots; player names and numbers in them are made up.
The logo comes from `docs/logo-source/logo.py`.
