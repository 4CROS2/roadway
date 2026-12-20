---
version: 1
slug: "res-home-presentation-page-home-page-dart-3d71e536"
primary_target: "lib/src/features/home/presentation/page/home_page.dart"
related_targets: []
---

# Home

Mode: Operate. Platform: adaptive (iOS + Android, native tab bar from roadway_native_navigation).

## Scope

The app's first tab. Audience: road-trip traveller. With an active trip: follow it (progress, tank reach, next stop, cost); without one: plan a trip. Content: map hero with the traveller's own vehicle in 3D, search, category shortcuts, trip in progress, vehicle figures, recent trips. Light mode first. Trip/vehicle data is sample data until the backend exists. State lives in cubits; domain computes trip progress.

## Direction contract

THESIS: The traveller's own car, in its own color, stands on the map of the trip it is planned for; everything below reads as what that car can do on this route. Replaces the flat roadbook table the user rejected as basic and static.

OWN-WORLD: Cool light ground (#F2F4F8), white raised surfaces with two-layer soft shadows, deep navy ink, one hue per place category (routes blue, lodging violet, fuel orange, EV green, places amber) used on tinted tiles and markers; Lexend with tabular figures; rounded 18-24 radii.

STORY: At a glance the traveller sees where the trip stands, how far the tank reaches, the next stop and its consequence, and what it costs; then their vehicle's figures and past trips.

FIRST VIEWPORT: Mapbox map (procedural relief fallback) full-bleed under the status bar, dissolving into the page via ShaderMask; ROADWAY + avatar; large greeting; the shader-rendered SUV in the user's paint in front of the route; floating search field on the hero edge; category tiles below.

FORM: User-pinned direction "closer to the sketch" (overrides the rally-roadbook roll). seed:8f569484d2a61b33

FINISH: unreviewed and undocumented is unfinished; this build ends with the finish review, the verdict, DESIGN.md, and every shipping raster carrying its provenance

## Unresolved

Mapbox token; real per-model vehicle assets (backend image-to-3D, phase 2); vehicle registration flow; dark mode rendition; l10n strings.
