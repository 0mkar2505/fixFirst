# FixFirst project memory

Updated 13 December 2026. This file records the product decisions and source notes that support the public [README](README.md).

## Product decisions

FixFirst is Android-first and also runs in a browser. Signed-in users can compare repairing a phone, buying the same model and storage refurbished, or buying a new phone. When a new comparison uses a different model, label it as a replacement and show which model and storage the price buys.

Use INR and keep the shop directory centred on Mumbai. Opening a saved selection should still work when a phone drops out of the general catalogue because its prices are missing or out of stock.

## Price and source rules

- Record the exact device variant, repair issue or component, seller, source URL, check date, and stock status. Keep historical observations.
- Treat a parts listing as component evidence. An installed repair estimate uses the known total, including any fee that the source specifies. Count each fee once.
- Refurbished prices match the selected storage and record condition and warranty when the seller provides them. Use generally available prices and label member discounts, trade-ins, and other conditions separately.
- Store prices in integer paise. Compare unrounded annual costs and round for display. Explain repair-lifespan assumptions and identify ties.
- Label illustrative comparisons when they are shown. Keep environmental claims tied to equivalent lifecycle boundaries and published sources.

The final catalogue inputs are in [backend/data](backend/data/). The API imports them on startup and reads the catalogue and comparison prices from database tables. Supabase uses the private `fixfirst` schema. A batch of Phone Revive rows was set aside after a source check found that warranty digits had been appended to listed prices. The original review copy is kept locally outside the published catalogue.

## Evidence retained from the pilot

These are dated observations from 10 December 2026 for the Galaxy S23 128 GB.

| Option | Observed price | Source note |
| --- | ---: | --- |
| Screen replacement | ₹4,499 | Published installed estimate. Confirm charges and coverage for the PIN code. [Buzzmeeh](https://www.buzzmeeh.com/how-much-is-samsung-galaxy-s23-screen-replacement-and-repair-cost-in-india) |
| Refurbished | ₹30,899 | 128 GB, green, Best Value. A lower price required Gold membership. [Cashify](https://www.cashify.in/buy-refurbished-mobile-phones/renewed-samsung-galaxy-s23-5g) |
| New replacement | ₹1,02,999 | Listed for a Galaxy S26 256 GB in black. [Croma catalogue](https://www.croma.com/l/mobile-storage-0afz05b.html) |

Apple reported a lifecycle estimate of 64 kg CO₂e for the new iPhone 13 128 GB. Equivalent estimates for repair and refurbishment are needed to rank those choices. [Apple’s iPhone 13 environmental report, pages 2 and 8](https://www.apple.com/environment/pdf/products/iphone/iPhone_13_PER_Sept2021.pdf)

## Branch confirmations

`FIXFIRST_BRANCH_OFFERS_FILE` accepts a UTF-8 JSON array supplied by the seller or operator. Each record carries `place_id`, `variant_id`, `kind`, `price_paise`, `status`, `checked_at`, `expires_at`, and `source_url`. Use dates with timezone offsets.

- For repairs, use `kind: repair`, `status: installed_total_confirmed`, and the exact `issue_id`. Include all mandatory charges.
- For refurbished pickup, use `kind: refurbished`, `status: pickup_confirmed`, and the exact storage in `variant_id`. Omit `issue_id`.

Only current confirmations that match the branch and selected variant appear as offers. The directory and Maps links support discovery, and Places results are fetched on search. [Google Places Text Search](https://developers.google.com/maps/documentation/places/web-service/text-search)
