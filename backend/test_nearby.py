import asyncio
import json
from datetime import datetime, timedelta, timezone

import httpx
import main
import nearby


def test_nearby_search_matches_only_current_exact_branch_offers(tmp_path, monkeypatch):
    now = datetime.now(timezone.utc)
    repair = {
        "place_id": "branch-a",
        "variant_id": "galaxy-s23-128gb",
        "issue_id": "display",
        "kind": "repair",
        "price_paise": 449950,
        "status": "installed_total_confirmed",
        "checked_at": now - timedelta(hours=1),
        "expires_at": now + timedelta(hours=1),
        "source_url": "https://example.test/shop",
    }
    offers = [
        repair,
        {**repair, "place_id": "branch-b", "variant_id": "galaxy-s23-256gb", "price_paise": 10},
        {**repair, "place_id": "branch-b", "issue_id": "battery"},
        {**repair, "place_id": "branch-b", "checked_at": now - timedelta(hours=2)},
        {**repair, "place_id": "branch-b", "expires_at": now - timedelta(minutes=5)},
        {**repair, "place_id": "branch-b", "checked_at": now + timedelta(minutes=5)},
        {**repair, "place_id": "branch-c", "price_paise": 510000},
        {**repair, "place_id": "branch-d", "kind": "refurbished", "issue_id": None,
         "status": "pickup_confirmed", "price_paise": 2900000},
    ]
    offer_file = tmp_path / "offers.json"
    offer_file.write_text(json.dumps(offers, default=lambda value: value.isoformat()), encoding="utf-8")
    monkeypatch.setenv("FIXFIRST_BRANCH_OFFERS_FILE", str(offer_file))
    monkeypatch.delenv("GOOGLE_PLACES_API_KEY", raising=False)

    class PlacesResponse:
        def __enter__(self):
            return self

        def __exit__(self, *exc):
            return False

        def read(self):
            return json.dumps({
                "places": [
                    {"id": f"branch-{key}", "displayName": {"text": f"Branch {key}"}}
                    for key in ("b", "d", "c", "a")
                ],
            }).encode()

    def respond(request, timeout):
        assert request.full_url == nearby.GOOGLE_SEARCH_URL
        assert request.get_header("X-goog-api-key") == "test-key"
        body = json.loads(request.data)
        if body.get("rankPreference") == "DISTANCE":
            area = body["locationRestriction"]["rectangle"]
            assert area["low"]["latitude"] == 18.88
            assert abs(area["high"]["latitude"] - 18.95) < 0.0001
        else:
            assert "400058, Mumbai" in body["textQuery"]
            assert body["locationRestriction"] == nearby.MUMBAI_REGION
        return PlacesResponse()

    monkeypatch.setattr(nearby, "urlopen", respond)

    async def check():
        transport = httpx.ASGITransport(app=main.app)
        async with httpx.AsyncClient(transport=transport, base_url="http://local") as client:
            params = {"variant_id": "galaxy-s23-128gb", "issue_id": "display", "area": "400058", "kind": "repair"}
            response = await client.get("/api/v1/nearby/shops", params=params)
            assert response.json() == {"status": "unconfigured", "shops": []}

            monkeypatch.setenv("GOOGLE_PLACES_API_KEY", "test-key")
            response = await client.get("/api/v1/nearby/shops", params=params)
            response.raise_for_status()
            assert response.headers["cache-control"] == "no-store"
            shops = response.json()["shops"]
            assert [shop["name"] for shop in shops[:2]] == ["Branch a", "Branch c"]
            assert shops[0]["offer"]["price_paise"] == 449950
            assert all(shop["offer"] is None for shop in shops[2:])

            response = await client.get("/api/v1/nearby/shops", params={**params, "kind": "refurbished"})
            response.raise_for_status()
            shops = response.json()["shops"]
            assert shops[0]["name"] == "Branch d"
            assert shops[0]["offer"]["status"] == "pickup_confirmed"
            assert all(shop["offer"] is None for shop in shops[1:])
            location = await client.get("/api/v1/nearby/shops", params={
                **params, "latitude": 18.9004, "longitude": 72.802,
            })
            assert location.status_code == 200
            partial = await client.get("/api/v1/nearby/shops", params={**params, "latitude": 19.0})
            assert partial.status_code == 422
            outside = await client.get("/api/v1/nearby/shops", params={**params, "latitude": 28.6, "longitude": 77.2})
            assert outside.status_code == 422

    asyncio.run(check())
