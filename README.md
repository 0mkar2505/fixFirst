<p align="center">
  <img src="docs/fixfirst-logo.png" alt="FixFirst app icon" width="96">
</p>

<h1 align="center">FixFirst</h1>

<p align="center"><strong>Repair your phone, buy refurbished, or replace it with a new one.</strong></p>

<p align="center">
  <a href="#what-fixfirst-does">Features</a> ·
  <a href="#screenshots">Screenshots</a> ·
  <a href="#run-fixfirst">Run FixFirst</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#data-and-sources">Data and sources</a>
</p>

## What FixFirst does

FixFirst compares the upfront price and estimated cost per year of keeping or replacing a smartphone. Choose a phone, storage option, and repair issue to see dated repair estimates and replacement listings.

| Feature | What you can do |
| --- | --- |
| **Phone catalogue** | Search by brand, model, or storage and browse issues with pricing coverage. |
| **Repair comparison** | Compare upfront and annual costs. Enter a shop’s installed repair quote or adjust the estimated repair lifespan. |
| **Prices and sources** | Open the original listings, see when prices were checked, and view component prices separately. |
| **Shops in Mumbai** | Browse the branch directory or search by neighbourhood, PIN, or location. Use Google Maps for directions and broader search. |
| **Accounts** | Sign up or sign in before browsing the catalogue. Save your selected phone when using an HTTPS FixFirst API. |

## Screenshots

| Home | Compare | Shops |
| :---: | :---: | :---: |
| <img src="docs/screenshots/home.png" alt="FixFirst home screen with brand and repair shortcuts" width="250"> | <img src="docs/screenshots/compare.png" alt="Galaxy S23 display repair, refurbished, and new phone price comparison" width="250"> | <img src="docs/screenshots/shops.png" alt="Mumbai shop search and branch directory" width="250"> |

## Run FixFirst

The instructions below are for **Windows PowerShell** and a USB-connected Android phone. Install Python **3.13**, Flutter, and the Android SDK with Platform Tools. Use a Supabase project with the **Email** authentication provider enabled.

### Configure your environment

From the repository root, create your local environment file if you do not already have one.

```powershell
if (-not (Test-Path .env)) { Copy-Item .env.example .env }
```

| Setting | Where to get it |
| --- | --- |
| `SUPABASE_URL` | Your Supabase project URL from **Connect**. Required for app sign-in. |
| `SUPABASE_PUBLISHABLE_KEY` | The project’s publishable key. Required for app sign-in. |
| `DATABASE_URL` | The Postgres URI from **Connect → Session pooler**. Set it to use your Supabase database. A blank value uses local SQLite. |
| `GOOGLE_PLACES_API_KEY` | Optional server-side **Places API (New)** key for live in-app shop search. Google Maps links work without it. |
| `FIXFIRST_BRANCH_OFFERS_FILE` | Optional path to a JSON file containing dated branch quotes or pickup confirmations. |

Keep `.env` private. Only the project URL and publishable key go into the Flutter build. If email confirmation is enabled, follow the confirmation link before signing in. Supabase’s default mailer is limited to project team addresses. [Supabase email delivery](https://supabase.com/docs/guides/auth/auth-smtp) · [Google Places API setup](https://developers.google.com/maps/documentation/places/web-service/get-api-key)

### Start the backend

Run these commands in PowerShell from the repository root. Create the virtual environment and install dependencies on first setup.

```powershell
python -m venv backend\.venv
.\backend\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\backend\.venv\Scripts\python.exe .\backend\run_api.py
```

Keep the terminal open. Check [API health](http://127.0.0.1:8000/health) or open the [API reference](http://127.0.0.1:8000/docs). On startup, FastAPI imports the catalogue into the configured database.

### Start the Android app

Connect the phone and enable USB debugging. In a **second** PowerShell window, run the following from the repository root. The commands use Flutter and ADB from PATH or from the Windows installation paths shown.

```powershell
$flutter = if (Get-Command flutter -ErrorAction SilentlyContinue) {
  'flutter'
} else {
  "$env:LOCALAPPDATA\FixFirstFlutterSDK\bin\flutter.bat"
}
$adb = if (Get-Command adb -ErrorAction SilentlyContinue) {
  'adb'
} else {
  "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe"
}

$flags = @(Get-Content .env | Where-Object {
  $_ -match '^SUPABASE_(URL|PUBLISHABLE_KEY)=\S'
} | ForEach-Object { "--dart-define=$_" })
if ($flags.Count -ne 2) { throw 'Fill in the Supabase URL and publishable key in .env.' }

& $adb reverse tcp:8000 tcp:8000
Set-Location frontend
& $flutter pub get
& $flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000 @flags
```

If Flutter lists multiple devices, choose your Android phone. Open FixFirst and sign in. For the browser app, the Windows launcher `.\Run-FixFirst.cmd --rebuild` builds and serves the web bundle. It uses the root `.env` and requires Flutter and either the existing Python environment or `uv`.

### Deploy the API

Use [the backend Dockerfile](backend/Dockerfile) with `backend/` as the Docker build context. Add the environment variables in the hosting service, set the health check to `/health`, and use the deployed HTTPS URL as Flutter’s `API_BASE_URL`. The API-only container requires Postgres.

## Architecture

| Layer | Technology | Purpose |
| --- | --- | --- |
| Client | Flutter and Dart | Android and browser interface for discovery, comparisons, shops, and accounts. |
| API | FastAPI and SQLModel | Catalogue queries, price comparisons, branch lookup, and saved selections. |
| Storage | Supabase Postgres or SQLite | Device variants, dated price snapshots, replacements, and saved phone selections. |
| Authentication | Supabase Auth | Email and password sign-up, sign-in, and sessions. |
| Location | Google Maps and Places API (New) | Maps links and optional live search in the app. |

## Data and sources

The [catalogue inputs](backend/data/) include dated price snapshots, parts listings, and replacement options. The app compares full repair estimates and whole-device prices. Individual parts, out-of-stock listings, and illustrative examples are labeled separately.

Prices and availability reflect the source and date shown in the app. Providers confirm installed totals, warranty, stock, and pickup availability. Environmental comparisons cite lifecycle evidence where available.
