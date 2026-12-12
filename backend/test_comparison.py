import asyncio

import httpx
import main
from sqlmodel import create_engine


def test_pilot_decisions(tmp_path, monkeypatch):
    engine = create_engine(f"sqlite:///{(tmp_path / 'pilot.sqlite3').as_posix()}")
    monkeypatch.setattr(main, "engine", engine)

    async def check():
        async with main.lifespan(main.app):
            transport = httpx.ASGITransport(app=main.app)
            async with httpx.AsyncClient(transport=transport, base_url="http://local") as client:
                catalogue = (await client.get("/api/v1/variants")).json()
                assert catalogue[0]["issues"][0]["id"] == "display"
                assert len(catalogue) == 10
                assert {variant["brand"] for variant in catalogue} == {
                    "Apple", "Google", "Nothing", "OnePlus", "Redmi", "Samsung", "Vivo",
                }
                async def compare(variant, issue, short=False):
                    path = f"/api/v1/variants/{variant}/issues/{issue}/comparison"
                    response = await client.get(path, params={"short_repair_life": short})
                    response.raise_for_status()
                    return response.json()

                pixel = await compare("pixel-8-128gb", "display")
                assert [price["price_paise"] for price in pixel["published_prices"]] == [1259900, 3009900, 5599900]
                assert pixel["lowest_projected_cost"] == ["repair"]
                assert pixel["can_adjust_repair_life"]
                for variant in ("nord-3-128gb", "phone-2a-128gb", "v29-128gb", "redmi-13-5g-128gb"):
                    result = await compare(variant, "display")
                    assert [price["kind"] for price in result["published_prices"]] == ["repair", "refurbished", "new"]
                    if variant != "redmi-13-5g-128gb":
                        assert result["published_prices"][1]["status"] == "Out of stock"
                        assert result["published_prices"][1]["annual_rupees"] is None

                original = await compare(main.sample_variant, "display")
                assert [o["annual_rupees"] for o in original["options"]] == [2250, 4333, 4600]
                published = original["published_prices"]
                assert [o["price_paise"] for o in published] == [449900, 3089900, 10299900]
                assert original["lowest_projected_cost"] == ["repair"]
                display_url = f"/api/v1/variants/{main.sample_variant}/issues/display/comparison"
                quote = await client.get(display_url, params={"installed_quote_rupees": 25000})
                assert quote.status_code == 200
                assert quote.json()["lowest_projected_cost"] == ["refurbished"]
                assert quote.json()["entered_repair_quote"]["annual_rupees"] == 12500
                assert quote.json()["published_prices"] == published
                invalid = await client.get(display_url, params={"installed_quote_rupees": 0})
                assert invalid.status_code == 422
                assert [o["status"] for o in published] == [
                    "Published estimate", "Online listing", "New replacement",
                ]
                assert all(o["checked_on"] == "2026-12-10" and o["source_url"].startswith("https://")
                           for o in published)
                short_display = await compare(main.sample_variant, "display", short=True)
                assert short_display["published_prices"][0]["annual_rupees"] == 4499
                for variant, price in [("iphone-14-128gb", 3319900), ("iphone-15-128gb", 4529900)]:
                    result = await compare(variant, "battery")
                    assert [o["price_paise"] for o in result["published_prices"]] == [299900, price, 7990000]
                s24 = await compare("galaxy-s24-128gb", "display")
                assert s24["published_prices"][1]["status"] == "Out of stock"
                assert s24["published_prices"][1]["annual_rupees"] is None
                normal = await compare(main.iphone, "battery")
                assert normal["published_prices"][0]["price_paise"] == 249900
                assert normal["published_parts"][0]["price_paise"] == 106900
                assert normal["lowest_projected_cost"] == []
                charging = await compare("iphone-15-128gb", "charging")
                assert [o["price_paise"] for o in charging["published_prices"]] == [299900, 4529900, 7990000]
                assert charging["published_parts"][0]["price_paise"] == 68900
                assert charging["published_parts"][0]["annual_rupees"] is None
                short = await compare(main.iphone, "battery", short=True)
                assert normal["recommended"] == short["lowest_upfront"] == "repair"
                assert short["recommended"] == "refurbished"
                assert [o["annual_rupees"] for o in short["options"]] == [6000, 5000, None]
                assert normal["options"][2]["status"] == "Unavailable"
                assert "64 kg" in normal["impact"]

                for variant, issue, status in [
                    (main.sample_variant, "battery", "Parts only"),
                    (main.iphone, "charging", "Diagnosis needed"),
                ]:
                    result = await compare(variant, issue)
                    assert result["recommended"] is result["lowest_upfront"] is None
                    assert result["options"][0]["status"] == status
                    assert result["options"][0]["annual_rupees"] is None
                    assert result["can_adjust_repair_life"]

    try:
        asyncio.run(check())
    finally:
        engine.dispose()
