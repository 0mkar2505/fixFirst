import json
import os
from datetime import datetime, timezone
from pathlib import Path
from typing import Literal
from urllib.error import URLError
from urllib.request import Request, urlopen

from fastapi import APIRouter, HTTPException, Query, Response
from pydantic import AwareDatetime, BaseModel, Field, HttpUrl, TypeAdapter, ValidationError, model_validator

router = APIRouter(prefix="/api/v1/nearby")
Kind = Literal["repair", "refurbished"]
GOOGLE_SEARCH_URL = "https://places.googleapis.com/v1/places:searchText"
MUMBAI_REGION = {
    "rectangle": {
        "low": {"latitude": 18.88, "longitude": 72.76},
        "high": {"latitude": 19.33, "longitude": 73.12},
    },
}


class BranchOffer(BaseModel):
    place_id: str = Field(min_length=1)
    variant_id: str = Field(min_length=1)
    issue_id: str | None = None
    kind: Kind
    price_paise: int = Field(gt=0)
    status: Literal["installed_total_confirmed", "pickup_confirmed"]
    checked_at: AwareDatetime
    expires_at: AwareDatetime
    source_url: HttpUrl

    @model_validator(mode="after")
    def validate_confirmation(self):
        if self.expires_at <= self.checked_at:
            raise ValueError("Confirmation must expire after it was checked")
        if self.kind == "repair" and (not self.issue_id or self.status != "installed_total_confirmed"):
            raise ValueError("Repair requires the exact issue and confirmed installed total")
        if self.kind == "refurbished" and (self.issue_id is not None or self.status != "pickup_confirmed"):
            raise ValueError("Refurbished offers require branch pickup confirmation")
        return self


offer_list = TypeAdapter(list[BranchOffer])


def branch_offers():
    path = os.getenv("FIXFIRST_BRANCH_OFFERS_FILE")
    if not path:
        return []
    try:
        return offer_list.validate_json(Path(path).read_bytes())
    except (OSError, ValidationError):
        raise HTTPException(503, "Branch offer data could not be loaded") from None


def search_google(area: str, kind: Kind, key: str, coordinates: tuple[float, float] | None = None):
    category = "mobile phone repair shops" if kind == "repair" else "refurbished mobile phone shops"
    location = f"{area}, Mumbai" if area else "Mumbai"
    body = {
        "textQuery": f"{category} near {location}, India",
        "pageSize": 8,
        "regionCode": "IN",
        "languageCode": "en",
        "locationRestriction": MUMBAI_REGION,
    }
    if coordinates is not None:
        lat, lng = coordinates
        bounds = MUMBAI_REGION["rectangle"]
        body["textQuery"] = category
        body["rankPreference"] = "DISTANCE"
        body["locationRestriction"] = {"rectangle": {
            "low": {"latitude": max(lat - 0.05, bounds["low"]["latitude"]),
                    "longitude": max(lng - 0.05, bounds["low"]["longitude"])},
            "high": {"latitude": min(lat + 0.05, bounds["high"]["latitude"]),
                     "longitude": min(lng + 0.05, bounds["high"]["longitude"])},
        }}
    request = Request(
        GOOGLE_SEARCH_URL,
        data=json.dumps(body).encode(),
        headers={
            "Content-Type": "application/json",
            "X-Goog-Api-Key": key,
            "X-Goog-FieldMask": "places.id,places.displayName,places.formattedAddress,places.location,places.googleMapsUri,places.attributions",
        },
        method="POST",
    )
    try:
        with urlopen(request, timeout=6) as response:
            return json.load(response).get("places", [])
    except (URLError, TimeoutError, OSError, ValueError):
        raise HTTPException(502, "Google Maps shop search is temporarily unavailable") from None


@router.get("/status")
def nearby_status(response: Response):
    response.headers["Cache-Control"] = "no-store"
    return {"live_search": bool(os.getenv("GOOGLE_PLACES_API_KEY", "").strip())}


@router.get("/shops")
def nearby_shops(
    response: Response,
    kind: Kind,
    variant_id: str | None = Query(default=None, min_length=1, max_length=100),
    issue_id: str | None = Query(default=None, min_length=1, max_length=60),
    area: str = Query(default="", max_length=60),
    latitude: float | None = Query(default=None, ge=18.88, le=19.33),
    longitude: float | None = Query(default=None, ge=72.76, le=73.12),
):
    response.headers["Cache-Control"] = "no-store"
    if (latitude is None) != (longitude is None):
        raise HTTPException(422, "Supply both coordinates or search by area")
    key = os.getenv("GOOGLE_PLACES_API_KEY", "").strip()
    if not key:
        return {"status": "unconfigured", "shops": []}

    offers = branch_offers() if variant_id and (issue_id or kind == "refurbished") else []
    coordinates = (round(latitude, 3), round(longitude, 3)) if latitude is not None else None
    places = search_google(" ".join(area.split()), kind, key, coordinates)
    now = datetime.now(timezone.utc)
    matches = {}
    for offer in offers:
        if (
            offer.kind == kind
            and offer.variant_id == variant_id
            and offer.issue_id == (issue_id if kind == "repair" else None)
            and offer.checked_at <= now
        ):
            current = matches.get(offer.place_id)
            if current is None or offer.checked_at > current.checked_at:
                matches[offer.place_id] = offer

    shops = []
    for place in places:
        place_id = place.get("id")
        name = place.get("displayName", {}).get("text")
        if not place_id or not name:
            continue
        offer = matches.get(place_id)
        shops.append({
            "name": name,
            "address": place.get("formattedAddress"),
            "maps_url": place.get("googleMapsUri"),
            "location": place.get("location"),
            "attributions": place.get("attributions", []),
            "offer": offer if offer and now < offer.expires_at else None,
        })
    shops.sort(key=lambda shop: shop["offer"].price_paise if shop["offer"] else float("inf"))
    return {"status": "ok", "shops": shops}
