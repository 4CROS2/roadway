# Product

<!-- impeccable:product-schema 1 -->

## Platform

adaptive

## Users

Road-trip travellers who plan trips in their own vehicle (weekend getaways, holidays) and want to know, before leaving, the route, where to stop, what it will cost and where to sleep. They open the app at home while planning and again on the road to follow progress and find the next stop.

## Product Purpose

Roadway plans and follows road trips around the traveller's own vehicle. Success is a traveller who leaves knowing every fuel or charging stop, the expected spend and the overnight stays, and who can follow the trip's progress without switching apps.

## Positioning

General map apps route a generic car. Roadway knows the traveller's vehicle (range, tank size, consumption and fuel type, from the vehicle catalog), so it plans fuel or charging stops the car actually needs, estimates the trip cost before departure, and keeps route, stops, lodging and places together as one saved itinerary with its progress.

## Operating Context

- Planning happens before the trip, usually unhurried; following happens on the road, often glanced at by a passenger or at a stop.
- Trips are global, not tied to one country: units, currencies and place names must not assume Colombia.
- Point-of-interest categories the product works with: routes, lodging, fuel stations, EV charging stations and places to visit.

## Capabilities and Constraints

- Flutter app (Flutter 3.50) with flutter_bloc, go_router and get_it; backend on Appwrite, plus the Go `roadway-api` with a vehicle catalog (makes, models, vehicle specs and images from vPIC, API Ninjas and Unsplash).
- Native navigation bars from the local plugin `roadway_native_navigation`: `UITabBar` (Liquid Glass on iOS 26+) and `BottomNavigationView` (Material 3 Expressive on Android 16+).
- Theme colors can be delivered remotely (`RemoteColors`), so screens must read colors from the theme, not hard-code them.
- Light mode is the first target; dark mode follows.
- Undecided: the trip data model, cost sources (fuel prices, tolls), and map provider.

## Brand Commitments

- Name: Roadway (wordmark shown as "ROADWAY" in the user's sketch).
- Font: Lexend.
- The user rejects interfaces that look generic or AI-generated.

## Evidence on Hand

- App icon: `assets/png/ic_roadway.png`.
- No real users, trips, testimonials or prices exist yet. Names and trips in sketches (for example "Andrés", "Ruta a la Costa") are placeholders and must be presented as sample data, never as real content.

## Product Principles

1. The vehicle is the starting point: every plan is computed for the traveller's car, not a generic one.
2. Show the cost and the next stop before anything else: the numbers a traveller decides on come first.
3. One trip, one place: route, stops, lodging and places live in the same itinerary.
4. Native where the platform has a convention; Roadway's character lives in content, imagery and data.
5. Global by default: no country, unit or currency assumptions.
