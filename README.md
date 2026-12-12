# FixFirst

FixFirst helps you compare repairing a smartphone, buying it refurbished, or buying a new replacement. The web app runs locally in Flutter and uses FastAPI and SQLite for its catalogue and comparisons.

## Run on Windows

Double-click `Run-FixFirst.cmd` or run `.\Run-FixFirst.cmd` from the project folder. Open the address printed in the terminal, usually [http://127.0.0.1:8000](http://127.0.0.1:8000). Running the launcher again opens the active FixFirst instance. If another app is using port 8000, FixFirst tries the next available port. Press Ctrl+C in the server terminal to stop.

A fresh checkout needs Flutter and `uv`. The launcher looks for the installed FixFirst SDK or `flutter` on PATH, restores the locked dependencies as needed, and builds the website on first run. Use `.\Run-FixFirst.cmd --rebuild` after editing the Flutter code.

To set up the backend with pip, use Python 3.13 and run these commands from the project root. The launcher uses the environment created here. Flutter is still needed for the web build.

```powershell
python -m venv backend/.venv
.\backend\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\Run-FixFirst.cmd
```

## Try the pilot

Select a **Brand** first, then **Phone and storage**. The catalogue covers Apple, Google, Nothing, OnePlus, Redmi, Samsung, and Vivo. Some models have only one sourced option so far. Missing prices are marked on the comparison.

1. Choose **Samsung Galaxy S23 · 128 GB** and **Broken display** to compare dated published prices. Turn on the one-year switch to see what a shorter repair life does to cost per year.
2. Compare published display and battery prices for **iPhone 14** and **iPhone 15**, or display prices for **Galaxy S24**. All three are 128 GB variants. The **iPhone 13** battery comparison is a labeled example.
3. Select **Find shops** from the bottom navigation and enter `400058` for the Andheri West branch. Open Google Maps to look for additional shops. Use **Compare** to return to your phone and issue.

The project runs without paid credentials. In-app Places results require a backend Google Places key. Ranking confirmed local prices also requires seller records. Setup details and test commands are in [MEMORY.md](MEMORY.md).

The issue menu is model-specific. The expanded iPhone and Galaxy coverage includes rear glass, charging, camera, earpiece, loudspeaker, and button faults where a provider publishes a price. When a component has a separate listing, it appears under **Parts only** and stays out of the repair cost ranking.

Select **Use a repair quote** to compare your own installed total with the published replacement prices. **Edit repair quote** lets you change it or return to the published estimate. The quote applies to the selected phone and issue for the current session.

The broken-display comparison now has prices across all three options for Pixel 8, OnePlus Nord 3, Nothing Phone (2a), Vivo V29, and Redmi 13 5G. Several refurbished listings are out of stock and appear for reference without an annual cost or ranking.

## Android development

The same Flutter app has an Android target. With the Android SDK installed, start the Windows backend and run `flutter run` from `frontend` on an Android emulator. The debug build can reach Windows at `10.0.2.2:8000`. For a USB-connected phone, use `adb reverse tcp:8000 tcp:8000` and `flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000`. A release build should use its deployed HTTPS API URL.

## Hosting and Maps

The root Dockerfile builds the web bundle and serves it and FastAPI on one origin. Build with `docker build -t fixfirst .` and run it with `docker run --rm -p 8000:8000 fixfirst`. An HTTPS container host can set `PORT` for the service. With no credentials, the app still compares prices and opens external Maps links.

- Set `GOOGLE_PLACES_API_KEY` on the server to enable in-app shop results. Use a restricted Places API key and set a request quota in Google Cloud.
- For an embedded web map, load the Maps JavaScript API in `frontend/web/index.html` before Flutter bootstrap with an HTTP-referrer-restricted browser key. Add `--dart-define=SHOW_SHOP_MAP=true` to the web build only when that key is configured. The Android target uses `GOOGLE_MAPS_ANDROID_KEY` at build time with the same Flutter flag and an Android-app-restricted key.
- Set `FIXFIRST_BRANCH_OFFERS_FILE` to operator-supplied or seller-supplied stock and quote confirmations. See [MEMORY.md](MEMORY.md) for the format. Without confirmations, branches show a contact prompt.
