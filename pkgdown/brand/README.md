# probmed artwork

The Yazd series Inside artwork pairs the qanat symbol with the probmed
wordmark and Persian lettering. Its paths are centered on a transparent
square. The favicon uses the frame and symbol without lettering. Keep
manifest paths relative so Dev and Release can use their own icons.

Export from the repository root with librsvg and ImageMagick.

```sh
rsvg-convert pkgdown/brand/probmed.svg > man/figures/logo.png
(
  cd pkgdown/favicon || exit 1
  rsvg-convert -w 96 favicon.svg > favicon-96x96.png
  rsvg-convert -w 180 favicon.svg > apple-touch-icon.png
  rsvg-convert -w 192 favicon.svg > web-app-manifest-192x192.png
  rsvg-convert -w 512 favicon.svg > web-app-manifest-512x512.png
  magick web-app-manifest-512x512.png \
    -define icon:auto-resize=64,48,32,16 favicon.ico
)
```
