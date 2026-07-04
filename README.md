# Aspen Weather

Aspen Weather is a standalone native macOS weather-only app. It is intentionally kept separate from Aspen command-center, device, home, security, finance, productivity, and mixed-workspace modules.

## What is included

- Native SwiftUI macOS weather app
- Current conditions and forecast surfaces
- Weather intelligence snapshots
- Radar intelligence workspace
- Route and outdoor planning workflow
- Desktop weather presence tools
- Weather Copilot with weather-only guardrails
- Local history and application-support storage

## Data behavior

The app should not present fake live integrations. Network-backed weather and air-quality behavior depends on available providers and local environment configuration. `AIRNOW_API_KEY` is read from the process environment when AirNow data is available.

## Build

```bash
swift build --product AspenWeather --disable-index-store --jobs 1
```

## Build the app bundle

```bash
./script/build_aspen_weather.sh build
```

The bundle is staged at:

```text
dist/Aspen Weather.app
```

## Install and run

```bash
./script/build_aspen_weather.sh run
```

This installs and opens:

```text
~/Applications/Aspen Weather.app
```

## Verify launch

```bash
./script/build_aspen_weather.sh verify
```
