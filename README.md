# CrabWaypoints

An iPhone app for marking crabbing spots with GPS and finding your way back to them.

## Build and run

You need Xcode 26 or later. The app runs on iOS 17 and later, iPhone only. There are no API keys, accounts or third-party packages.

1. Open `CrabWaypoints.xcodeproj` in Xcode.
2. To run in the simulator, choose an iPhone simulator and press **Run**. Set a position with **Features > Location** in the Simulator menu.
3. To run on your iPhone, connect it, select the **CrabWaypoints** target, open **Signing & Capabilities** and choose your team. A free Apple ID works. If Xcode says the bundle identifier is taken, change `app.crabwaypoints.CrabWaypoints` to something unique. Then press **Run**.

Run the unit tests with **Product > Test**.

To simulate a moving boat from the command line:

```bash
xcrun simctl location booted start --speed=7 --interval=1 37.8230,-122.4400 37.8150,-122.4500
```

If `xcrun` can't find `simctl`, run `sudo xcode-select -s /Applications/Xcode.app` once.

## Permissions

- **Location, While Using the App.** Required. The app asks on first launch.
- **Precise Location.** Required to save waypoints. If it's off, the app explains why and offers to turn it on.

## How it's organized

| Folder | What it does |
|---|---|
| `CrabWaypoints/Location` | Reads GPS, filters out bad fixes, smooths speed and heading, detects signal loss |
| `CrabWaypoints/Waypoints` | The waypoint model and its saved file |
| `CrabWaypoints/Navigation` | Distance, time left, and how both are worded |
| `CrabWaypoints/Map` | The map, markers, route line and gestures |
| `CrabWaypoints/Interface` | Panels, buttons and alerts |
| `CrabWaypoints/App` | `AppModel`, which connects the parts above |

`LocationService` doesn't know about the map, so moving the map can't affect GPS. The map only displays what it's given.

It uses Apple frameworks only: SwiftUI for the interface, MapKit for the map and Core Location for GPS.

## How it behaves

The GPS limits are in `Location/LocationPolicy.swift`.

- **Position:** never smoothed. Waypoints store the coordinates GPS reported.
- **Bad fixes:** a much less accurate fix is ignored while the last good one is under 10 seconds old.
- **Signal loss:** after 10 seconds without a fix, the marker turns grey and adding waypoints is turned off.
- **Low accuracy:** if the position could be off by more than 30 m, the app asks before saving. Above 200 m it won't save.
- **Moving:** the direction triangle and time left appear within a few meters of setting off, from about 1.2 knots (a slow walk), and disappear within seconds of stopping. If GPS doesn't report a speed or direction, the app works them out from how the position changes.
- **Time left:** straight-line distance divided by smoothed speed. It doesn't check that you're heading toward the waypoint.
- **Favorites:** tap a waypoint, then the star. Favorites are yellow, and are saved with the waypoint on the phone.
- **Saving:** each change is written to disk before it appears on the map.
- **Numbering:** waypoints are numbered 1, 2, 3… from oldest to newest. Removing one moves the later numbers down, so there are never gaps.

Waypoints are stored in `waypoints.json` in the app's Application Support folder. Deleting the app deletes them.

## Limits

- **The map background needs an internet connection.** Apple Maps has no offline maps for other apps. Without a signal the background may be blank, but GPS, waypoints, the route line and time left don't need a connection.
- **No nautical data.** The map doesn't show depth, hazards, channels or tides, and the route line can cross land. Don't use it as your only means of navigation.
- **Tracking pauses in the background.** It resumes when you reopen the app. The screen stays on while you're navigating.
- **Portrait only, and always north-up.**

## License

MIT. See [LICENSE](LICENSE).
