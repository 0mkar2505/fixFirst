from datetime import date
from fractions import Fraction

from sqlmodel import Field, Session, SQLModel, select


class PublishedPrice(SQLModel, table=True):
    variant_id: str = Field(primary_key=True, foreign_key="variant.id")
    issue_id: str = Field(primary_key=True)
    checked_on: date = Field(primary_key=True)
    kind: str = Field(primary_key=True)
    provider: str
    source_url: str
    price_paise: int
    status: str
    details: str


ADDITIONAL_VARIANTS = {
    "iphone-14-128gb": "Apple iPhone 14 · 128 GB",
    "iphone-15-128gb": "Apple iPhone 15 · 128 GB",
    "galaxy-s24-128gb": "Samsung Galaxy S24 · 128 GB",
    "pixel-8-128gb": "Google Pixel 8 · 128 GB",
    "nord-3-128gb": "OnePlus Nord 3 5G · 128 GB",
    "phone-2a-128gb": "Nothing Phone (2a) · 128 GB",
    "v29-128gb": "Vivo V29 · 128 GB",
    "redmi-13-5g-128gb": "Redmi 13 5G · 128 GB",
}

ISSUE_DETAILS = {
    "back-panel": ("Damaged back panel", "Back panel"),
    "screen-glass": ("Cracked screen glass", "Screen glass"),
    "frame": ("Damaged frame", "Frame"),
    "motherboard": ("Motherboard fault", "Motherboard"),
    "camera-lens-glass": ("Cracked camera lens glass", "Camera lens glass"),
    "face-id": ("Face ID problem", "Face ID assembly"),
    "front-camera": ("Front camera problem", "Front camera"),
    "rear-camera": ("Rear camera problem", "Rear camera"),
    "microphone": ("Microphone problem", "Microphone"),
    "earpiece-flex": ("Earpiece flex fault", "Earpiece flex cable"),
    "power-button-flex": ("Power button flex fault", "Power button flex cable"),
    "fingerprint-sensor": ("Fingerprint sensor problem", "Fingerprint sensor"),
    "sub-board": ("Sub-board fault", "Sub-board"),
    "vibration-motor": ("Vibration problem", "Vibration motor"),
    "volume-button": ("Volume button fault", "Volume button"),
    "display": ("Broken display", "Display assembly"),
    "battery": ("Weak battery", "Battery"),
    "back-glass": ("Cracked back glass", "Rear glass panel"),
    "charging": ("Charging problem", "Charging connector or flex cable"),
    "camera": ("Camera problem", "Camera module"),
    "earpiece": ("Can't hear calls", "Earpiece speaker"),
    "speaker": ("Low or distorted speaker sound", "Loudspeaker"),
    "buttons": ("Power or volume buttons stuck", "Button mechanism or flex cable"),
}


def fault_prices():
    checked_on = date(2026, 12, 11)
    iphone_repairs = {
        "13": {"display": 2499, "battery": 2499, "back-glass": 2499, "charging": 2499,
               "camera": 4499, "earpiece": 1799, "speaker": 1799, "buttons": 1999},
        "14": {"back-glass": 2999, "charging": 3000, "camera": 4999, "earpiece": 2999,
               "speaker": 1999, "buttons": 1999},
        "15": {"back-glass": 3999, "charging": 2999, "camera": 5999, "earpiece": 2999,
               "speaker": 2999, "buttons": 1999},
    }
    models = [
        (f"iphone-{model}-128gb", f"https://www.buzzmeeh.com/mobile-screen-repair/apple-iphone/iphone-{model}", prices)
        for model, prices in iphone_repairs.items()
    ]
    models += [
        ("galaxy-s23-128gb", "https://www.buzzmeeh.com/mobile-speaker-repair/samsung/samsung-galaxy-s23",
         {"battery": 2499, "back-glass": 2499}),
        ("galaxy-s24-128gb", "https://www.buzzmeeh.com/mobile-speaker-repair/samsung/samsung-galaxy-s24",
         {"back-glass": 1999, "charging": 2499}),
    ]
    for variant, url, prices in models:
        for issue, price in prices.items():
            component = ISSUE_DETAILS[issue][1]
            yield from price_rows(variant, issue, checked_on, (
                ("repair", "Buzzmeeh", url, price, "Published estimate",
                 f"Component to check: {component}. The technician confirms the cause, part, installed total and warranty."),
            ))

    for variant, issue, slug, amount, detail in (
        ("iphone-13-128gb", "battery", "battery-for-apple-iphone-13", 1069, "Compatible aftermarket battery"),
        ("iphone-14-128gb", "back-glass", "back-panel-cover-for-apple-iphone-14-black", 399, "Black aftermarket back panel"),
        ("iphone-15-128gb", "charging", "charging-connector-flex-pcb-board-for-apple-iphone-15", 689, "Replacement USB-C charging flex board"),
    ):
        yield from price_rows(variant, issue, checked_on, (
            ("part", "Maxbhi", f"https://www.maxbhi.com/{slug}.html", amount, "Parts only",
             f"{detail}. Installation is separate. Check compatibility and stock before ordering."),
        ))

APPLE_NEW = (
    "new", "Apple India", "https://www.apple.com/in/shop/buy-iphone/iphone-17e/6.1%22-display-256gb-white",
    79900, "New replacement", "iPhone 17e 256 GB, a newer replacement with different storage and features.",
)
SAMSUNG_NEW = (
    "new", "Croma", "https://www.croma.com/l/mobile-storage-0afz05b.html",
    102999, "New replacement", "Galaxy S26 256 GB. Confirm current price and stock by PIN code.",
)


def expanded_prices():
    checked_on = date(2026, 12, 11)
    for variant, model, screen, battery, refurbished, condition in (
        ("iphone-14-128gb", "iphone-14", 2499, 2999, 33199, "Best Value, red"),
        ("iphone-15-128gb", "iphone-15", 3199, 2999, 45299, "Fair, yellow"),
    ):
        for issue_id, repair in (("display", screen), ("battery", battery)):
            rows = (
                ("repair", "Buzzmeeh", f"https://www.buzzmeeh.com/mobile-screen-repair/apple-iphone/{model}",
                 repair, "Published estimate", "Confirm parts, final charges, warranty and service by PIN code."),
                ("refurbished", "Cashify", f"https://www.cashify.in/buy-refurbished-mobile-phones/renewed-apple-{model}",
                 refurbished, "Online listing", f"128 GB, {condition}. Standard listed price. Check delivery by PIN code."),
                APPLE_NEW,
            )
            yield from price_rows(variant, issue_id, checked_on, rows)

    yield from price_rows("galaxy-s24-128gb", "display", checked_on, (
        ("repair", "Buzzmeeh", "https://www.buzzmeeh.com/how-much-is-samsung-galaxy-s24-screen-replacement-and-repair-cost-in-india",
         12999, "Published estimate", "Screen replacement. Confirm the total and service availability for your PIN code."),
        ("refurbished", "Cashify", "https://www.cashify.in/buy-refurbished-mobile-phones/renewed-samsung-galaxy-s24-5g/142656",
         34299, "Out of stock", "128 GB, Good condition, Sapphire Blue. Listed for reference while this offer is out of stock."),
        SAMSUNG_NEW,
    ))

    for variant, slug, price in (
        ("nord-3-128gb", "oneplus-nord-3", 2199),
        ("phone-2a-128gb", "nothing-2a", 6999),
        ("v29-128gb", "vivo-v29", 6999),
        ("redmi-13-5g-128gb", "redmi-13-5g", 1499),
    ):
        yield from price_rows(variant, "display", checked_on, (
            ("repair", "Buzzmeeh", f"https://www.buzzmeeh.com/how-much-is-{slug}-screen-replacement-and-repair-cost-in-india",
             price, "Published estimate", "Confirm the display part, final charges and service availability by PIN code."),
        ))

    for variant, rows in (
        ("pixel-8-128gb", (
            ("repair", "MrScreenOn", "https://www.mrscreenon.com/repair/google/pixel-8",
             12599, "Published estimate", "Listed screen replacement package. Confirm parts, installed total and coverage at your PIN code."),
            ("refurbished", "Cashify", "https://app.cashify.in/buy-refurbished-mobile-phones/renewed-google-pixel-8/137016",
             30099, "Online listing", "128 GB, Hazel, Fair condition. Standard listed price. Check delivery by PIN code."),
            ("new", "Google Store", "https://store.google.com/in/config/pixel_10a?hl=en-IN",
             55999, "New replacement", "Pixel 10a 128 GB. Listed price before trade-in. Check delivery for your PIN code."),
        )),
        ("nord-3-128gb", (
            ("refurbished", "Cashify", "https://app.cashify.in/buy-refurbished-mobile-phones/renewed-oneplus-nord-3-5g/135252",
             16899, "Out of stock", "128 GB, Misty Green, Fair condition. Listed for reference while unavailable."),
            ("new", "Croma", "https://www.croma.com/clp/128gb-rom-mobile-phones",
             24999, "New replacement", "OnePlus Nord N6 128 GB, Midnight Green. This model has 4 GB RAM. Check current price and stock."),
        )),
        ("phone-2a-128gb", (
            ("refurbished", "Cashify", "https://www.cashify.in/buy-refurbished-mobile-phones/renewed-nothing-phone-2a/210276",
             16199, "Out of stock", "128 GB, Blue, Best Value condition. Previously published price shown for reference."),
            ("new", "Croma", "https://www.croma.com/clp/128gb-rom-mobile-phones",
             27999, "New replacement", "Nothing Phone (3a) Lite 128 GB, Black. Check current price and stock."),
        )),
        ("v29-128gb", (
            ("refurbished", "Cashify", "https://www.cashify.in/buy-refurbished-mobile-phones/renewed-vivo-v29/137358",
             17999, "Out of stock", "128 GB, Space Black, Good condition. Listed for reference while unavailable."),
            ("new", "Vivo India", "https://shop.vivo.com/in/product/10255?from=vivo+V29+Launched",
             32999, "New listing", "Vivo V29 128 GB, Himalayan Blue. Published retail price. Confirm checkout availability."),
        )),
        ("redmi-13-5g-128gb", (
            ("refurbished", "Cashify", "https://app.cashify.in/buy-refurbished-mobile-phones/renewed-xiaomi-redmi-13-5g/145136",
             11099, "Online listing", "6 GB RAM, 128 GB, Black Diamond, Fair condition. Check delivery by PIN code."),
            ("new", "Croma", "https://www.croma.com/clp/128gb-rom-mobile-phones",
             12499, "New listing", "Redmi 13 5G, 6 GB RAM, 128 GB, Black Diamond. Check current price and stock."),
        )),
    ):
        yield from price_rows(variant, "display", checked_on, rows)


def price_rows(variant_id, issue_id, checked_on, rows):
    for kind, provider, source_url, rupees, status, details in rows:
        yield PublishedPrice(
            variant_id=variant_id, issue_id=issue_id, checked_on=checked_on,
            kind=kind, provider=provider, source_url=source_url, price_paise=rupees * 100,
            status=status, details=details,
        )


def published_prices(variant_id: str):
    checked_on = date(2026, 12, 10)
    yield from price_rows(variant_id, "display", checked_on, (
        (
            "repair", "Buzzmeeh",
            "https://www.buzzmeeh.com/how-much-is-samsung-galaxy-s23-screen-replacement-and-repair-cost-in-india",
            4499, "Published estimate",
            "Galaxy S23 screen replacement with compatible parts and installation. "
            "Final charges, warranty and service availability depend on diagnosis and PIN code.",
        ),
        (
            "refurbished", "Cashify",
            "https://www.cashify.in/buy-refurbished-mobile-phones/renewed-samsung-galaxy-s23-5g",
            30899, "Online listing",
            "Galaxy S23 128 GB, green, Best Value condition. The ₹29,699 price requires Gold membership. "
            "Check delivery by PIN code. Branch stock and pickup are unconfirmed.",
        ),
        (
            "new", "Croma",
            "https://www.croma.com/l/mobile-storage-0afz05b.html",
            102999, "New replacement",
            "Galaxy S26 256 GB in black, a newer replacement model. The catalogue price includes taxes. "
            "Check current price and delivery by PIN code.",
        ),
    ))


def load_published_prices(
    session: Session, variant_id: str, issue_id: str, assumed_life: dict[str, int],
):
    # Whole-phone listings apply to every issue on this exact storage variant.
    records = session.exec(
        select(PublishedPrice)
        .where(
            PublishedPrice.variant_id == variant_id,
            (PublishedPrice.issue_id == issue_id) | PublishedPrice.kind.in_(("refurbished", "new")),
        )
        .order_by(PublishedPrice.checked_on.desc(), (PublishedPrice.issue_id == issue_id).desc())
    )
    latest = {}
    for price in records:
        latest.setdefault(price.kind, price)

    options = []
    for kind in ("repair", "refurbished", "new", "part"):
        price = latest.get(kind)
        if price is None:
            continue
        years = assumed_life.get(kind) if price.status != "Out of stock" else None
        annual_rupees = round(Fraction(price.price_paise, years * 100)) if years else None
        options.append({
            **price.model_dump(exclude={"variant_id", "issue_id"}),
            "age_days": max((date.today() - price.checked_on).days, 0),
            "assumed_years": years,
            "annual_rupees": annual_rupees,
        })
    return options


def lowest_projected_cost(options):
    costs = {
        option["kind"]: Fraction(option["price_paise"], option["assumed_years"])
        for option in options if option["assumed_years"]
    }
    if len(costs) < 2:
        return []
    minimum = min(costs.values())
    return [kind for kind, cost in costs.items() if cost == minimum]
