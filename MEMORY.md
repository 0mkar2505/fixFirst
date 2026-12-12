# FixFirst project memory

Updated 10 December 2026. Start here when resuming work. This file records the product brief, decisions for the website, and where development should resume.

## Product and first release

FixFirst helps a smartphone owner answer “What will it cost to have a reliable phone for the next few years?” The three choices are repairing their phone, buying the same variant refurbished, and buying a new phone. If the same phone is unavailable new, identify the comparable model and explain the substitution.

The brief describes an Android-first app. The requested deliverable is a website. Start with a phone-sized browser experience using Flutter and Dart, keeping domain decisions in FastAPI so a later Android release can use the same screens and API. Use INR and pilot local listings in Mumbai. Begin with a small Samsung Galaxy and Apple iPhone catalogue, battery and display repairs, and a diagnosis-needed state for ambiguous faults such as charging problems. Choose exact pilot variants based on the evidence we can source.

## User journey

| Step | What the user sees | When information is missing |
| --- | --- | --- |
| Find the phone | Search make and model, then choose storage and any hardware variant that affects parts compatibility. | Show supported variants and let the user change their search. |
| Describe the fault | Select a symptom and see which repair the estimate assumes. | Label diagnosis-dependent costs as provisional. |
| Compare | On a large screen, align the same rows across three columns. On a phone, show a compact three-way cost summary followed by accessible option details. | Keep each option visible and name the missing price, life estimate, or warranty. |
| Decide | Show the lowest upfront cost, best-supported environmental choice, and overall recommendation separately. Explain the decisive assumption and what could change the result. | Give a conditional answer or request the missing evidence. |
| Find refurbished stock | Offer a Mumbai area search, optional location permission, and a list alongside the map. Link the exact offer or provide branch contact details. | The list and area search still work if location is declined or the map fails. |

## Evidence and calculations

- Model the device variant, compatible component, fault, provider, branch, price observation, stock confirmation, and lifespan or environmental evidence separately. Keep a history of observations. Each displayed amount needs a source reference, check date, currency, availability, and what the amount covers.
- Keep bare component prices apart from installed repair quotes. Store part quality, known labour, taxes, other charges, and warranty. A missing charge stays unknown. Avoid counting a charge twice when a quote already includes it.
- Refurbished offers carry exact variant, grade, warranty, seller, and fulfilment. New offers show their generally available price and list conditional card, membership, or trade-in discounts separately.
- Store INR amounts as integer paise. Compute annual cost as comparable upfront cost divided by positive estimated usable years, compare unrounded values, and round only for display. Record why a lifespan estimate is plausible. If price or lifespan is missing, omit the annual figure.
- Use cost per year as a starting point for comparable, available choices. Account for the user's intended ownership period, other faults, repair uncertainty, and warranty in the explanation. Surface ties or overlapping plausible ranges. Avoid an unexplained numerical score.
- Compare environmental evidence over the same period and with consistent boundaries for production, parts, refurbishment, electricity, and disposal. Identify the source and assumptions. If the evidence cannot distinguish the options, say so.
- Reserve **Available for pickup** for a current seller confirmation matching the variant and branch. Show **Online delivery** for delivery-only offers and **Nearby shop · Call to check** for unconfirmed local inventory. Use seller expiry when available. Decide source-specific freshness windows during pilot data collection.
- Use clearly marked illustrative records for development. Before launch, obtain dated manufacturer, service-provider, retailer, or seller records under permitted access terms. Add feed refreshes where a provider supports them.

## Build sequence and acceptance checks

1. **One complete comparison.** Start with Galaxy S23 128 GB and a broken display. Define the catalogue and offer schema in SQLite, expose variant search and comparison through FastAPI, and connect one Flutter screen. Use the brief's illustrative amounts of ₹4,500, ₹13,000 and ₹23,000 over 2, 3 and 5 years. The screen should show ₹2,250, ₹4,333 and ₹4,600 per year and explain the assumption that only the display is damaged.
2. **Cover real decision changes.** Add an iPhone variant and battery repair. Exercise a parts-only quote, an uncertain diagnosis, an unavailable model, a conditional discount, and a shorter repair lifespan. Verify each changes the appropriate figure or explanation. Add environmental evidence and the insufficient-evidence state.
3. **Connect Mumbai listings.** Add branch and stock queries, area search, and then the Google Maps view. Check that a second branch of the same seller and a different storage variant cannot inherit a pickup confirmation. Expire a confirmation and verify the label changes.
4. **Prepare the pilot.** Replace sample figures with sourced records and review freshness rules. Test keyboard and screen-reader navigation, narrow and wide layouts, slow or failed API requests, and denied geolocation. Choose hosting for the static web build and Python API, configure the Maps browser key with origin restrictions, and verify production origins before release.

## Handoff

The Flutter client will call a versioned JSON API. Plan variant search and supported issues as read endpoints, a comparison request keyed by variant and issue, and a branch listing filtered by variant and Mumbai area or coordinates. Keep price selection, annualisation, and recommendation explanations together on the server. This lets the browser and Android clients show the same answer for the same evidence.

For local development, use SQLite through SQLModel and serve FastAPI with Uvicorn. Use Flutter's HTTP package for the API and the Google Maps Flutter package for branch locations. The initial comparison can run entirely on local data. A Maps key is needed when the interactive map is connected.

Milestones 1 and 2 are implemented. The catalogue opens on the S23 display comparison and covers ten variants across seven brands. The published comparison uses date-stamped estimates and listings. Parts-only amounts and the iPhone 13 illustrative scenarios remain accessible where applicable. Users can enter their own installed quote and switch the repair-life assumption. From `backend/`, run `.\.venv\Scripts\python.exe -m pytest -q test_comparison.py test_nearby.py` to check the pilot cases.

Apple gives the new iPhone 13 128 GB a lifecycle footprint of 64 kg CO₂e. Comparable repair and refurbishment estimates are still needed for an environmental ranking. [Apple's iPhone 13 environmental report, pages 2 and 8](https://www.apple.com/environment/pdf/products/iphone/iPhone_13_PER_Sept2021.pdf)

The Mumbai finder supports area and PIN search, optional approximate location, and Google Maps links. An embedded map and live shop results can be enabled with provider credentials. Live inventory and public hosting remain pilot inputs.

### Mumbai pilot price sources

Checked 10 December 2026 for the Galaxy S23 128 GB broken-display case.

| Option | Published price | How to use it |
| --- | ---: | --- |
| Repair | ₹4,499 | Buzzmeeh lists screen replacement with compatible parts and installation and names Mumbai as a service area. Final charges and service availability depend on diagnosis and PIN code. Display as a published estimate. [Buzzmeeh](https://www.buzzmeeh.com/how-much-is-samsung-galaxy-s23-screen-replacement-and-repair-cost-in-india) |
| Refurbished | ₹30,899 | Cashify lists the green 128 GB S23 in Best Value condition. The ₹29,699 Gold price requires membership. Delivery needs a PIN code and branch stock is unknown. [Cashify](https://www.cashify.in/buy-refurbished-mobile-phones/renewed-samsung-galaxy-s23-5g) |
| New replacement | ₹1,02,999 | Croma's catalogue lists the black Galaxy S26 256 GB at this tax-inclusive price. Label the different model and storage explicitly. Confirm price and availability for the buyer's PIN code. [Croma catalogue](https://www.croma.com/l/mobile-storage-0afz05b.html) |

### Mumbai pilot implementation

The S23 display comparison uses a dated snapshot seeded into SQLite by `backend/pilot.py`. The frontend shows source links and estimated annual costs and keeps the illustrative comparison available. The Mumbai finder filters two Cashify branches by neighbourhood or PIN. Each branch needs a call to check stock or request a quote.

For additional in-app results, enable Places API (New) on the Google Cloud project and set `GOOGLE_PLACES_API_KEY` in the backend process environment before starting Uvicorn. Use a server-side key restricted to Places API. The local directory and Google Maps links work without a key. Search uses the entered neighbourhood or PIN in the Mumbai region. [Google Places Text Search](https://developers.google.com/maps/documentation/places/web-service/text-search)

To add verified branch offers, point `FIXFIRST_BRANCH_OFFERS_FILE` at a UTF-8 JSON array supplied by the operator. Each record has `place_id`, `variant_id`, `kind`, `price_paise`, `status`, `checked_at`, `expires_at`, and `source_url`. Dates need timezone offsets. Use `kind: repair` and `status: installed_total_confirmed` with the exact `issue_id` for a repair total including all mandatory charges. Use `kind: refurbished` and `status: pickup_confirmed` with the exact storage in `variant_id` and omit `issue_id` for in-stock pickup. Source links should identify the verified quote or listing. Only current matching offers on branches returned by Places participate in price ranking. Google shop results are requested when the user searches and are kept out of SQLite.

Live Places and seller inventory require a Google Cloud key and merchant confirmation data. The current integration accepts a dated import file. An automated seller feed remains a future step. Restart Uvicorn after configuring the environment. Run `.\.venv\Scripts\python.exe -m pytest -q test_comparison.py test_nearby.py` from `backend/` to exercise the no-key case and simulated live matches.

Verified on 11 December 2026 with Flutter analysis, a fresh web build, and the two backend regression tests. Chrome checks covered the published prices, repair-lifespan toggle, phone-width layout, Andheri PIN filtering, the no-key fallback, and rendering simulated priced and unpriced branch results.

## Reproduce the development environment

Verified on Windows with Flutter 3.50.2 (Dart 3.14.2) and Python 3.13.16. The SDK for this machine is in `%LOCALAPPDATA%\FixFirstFlutterSDK`. On another machine, install the same Flutter release and invoke `flutter` from its SDK. From the project root in PowerShell:

```powershell
Push-Location frontend
& "$env:LOCALAPPDATA\FixFirstFlutterSDK\bin\flutter.bat" pub get --enforce-lockfile
Pop-Location
Push-Location backend
uv sync --locked
uv pip check
Pop-Location
```

Both lockfiles resolved offline after installation. A local FastAPI request and an in-memory SQLite query passed. These checks cover the dependency environment. Browser and device testing begins with milestone 1.

## Run the comparison locally

The Windows entry point is `Run-FixFirst.cmd`. It starts the built Flutter app and API together. Use `--rebuild` after editing the frontend. The main comparison shows upfront and projected annual costs separately. Comparison and shop search are available in the bottom navigation. Android target and single-origin hosting setup are documented in [README.md](README.md).

From the project root, start the API and built website together:

```powershell
.\backend\.venv\Scripts\python.exe -m uvicorn main:app --app-dir backend --host 127.0.0.1 --port 8000
```

Open `http://127.0.0.1:8000`. SQLite initializes the illustrative catalogue on first use. On a fresh checkout, first restore the dependencies above and run `flutter build web --no-web-resources-cdn` from `frontend` using the installed SDK. Rebuild after frontend changes to update the bundled website.

For hot reload, keep the API running and start Flutter in another PowerShell terminal at the project root:

```powershell
cd frontend
& "$env:LOCALAPPDATA\FixFirstFlutterSDK\bin\flutter.bat" run -d chrome
```

Press `r` in the Flutter terminal to reload after an edit or `q` to quit. The comparison uses the local API and runs without Maps credentials.
