# Jupiter 🪐

The gas giant turning in deep space, rendered by **one SwiftUI modifier** and
**one Metal shader**. Creamy zones and brown belts are sheared by opposing zonal
jets, storm filaments curl along the boundaries, the Great Red Spot rolls around
the limb, and a small moon crosses on a tilted orbit. Touch the planet to stir
up a bright new storm that swirls the clouds under your finger.

![screenshot](screenshot.jpg)

## How it works

- `Sources/Jupiter.metal` — a single `[[stitchable]]` function: an analytic
  sphere gives a normal per pixel → latitude/longitude drive the banding, with
  each band's jet shearing the cloud coordinates the opposite way → domain-warped
  fbm curls the belt edges into festoons → the Great Red Spot is an oval anchored
  in cloud space with a differentially rotating interior → touch rotates the
  cloud coordinates around the finger and paints a bright storm → lambert +
  soft terminator + limb darkening + forward-scattered rim haze → a starfield
  and an orbiting moon behind it → grain + vignette + warm tonemap.
- `Sources/JupiterApp.swift` — `TimelineView(.animation)` feeds time into
  `.colorEffect(ShaderLibrary.jupiter(...))`; a `DragGesture` feeds the touch point.

## Drop into your own app

1. Copy `Jupiter.metal` into your target (Xcode compiles it automatically).
2. Use the shader on any view:

```swift
TimelineView(.animation) { tl in
    Rectangle().colorEffect(ShaderLibrary.jupiter(
        .float2(size), .float(t), .float2(touch), .float(1)
    ))
}
```

Requires iOS 17+ (SwiftUI Shader API).

## Run this demo

```sh
xcodegen generate   # brew install xcodegen
open Jupiter.xcodeproj
```
