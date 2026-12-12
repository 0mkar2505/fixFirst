from contextlib import asynccontextmanager
from fractions import Fraction
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from sqlalchemy.dialects.sqlite import insert
from sqlmodel import Field, Session, SQLModel, create_engine, select

from pilot import ADDITIONAL_VARIANTS, ISSUE_DETAILS, expanded_prices, fault_prices, load_published_prices, lowest_projected_cost, published_prices
from nearby import router as nearby_router


class Variant(SQLModel, table=True):
    id: str = Field(primary_key=True)
    name: str


class Issue(SQLModel, table=True):
    variant_id: str = Field(primary_key=True, foreign_key="variant.id")
    id: str = Field(primary_key=True)
    label: str
    assumption: str


class OfferNote(SQLModel, table=True):
    variant_id: str = Field(primary_key=True, foreign_key="variant.id")
    issue_id: str = Field(primary_key=True)
    kind: str = Field(primary_key=True)
    status: str
    explanation: str


class Offer(SQLModel, table=True):
    variant_id: str = Field(primary_key=True, foreign_key="variant.id")
    issue_id: str = Field(primary_key=True)
    kind: str = Field(primary_key=True)
    price_paise: int
    years: int
    coverage: str
    source: str
    sample_date: str


root = Path(__file__).resolve().parent
engine = create_engine(f"sqlite:///{(root / 'fixfirst.sqlite3').as_posix()}")
sample_variant = "galaxy-s23-128gb"
iphone = "iphone-13-128gb"


def pilot_examples():
    yield Variant(id=iphone, name="Apple iPhone 13 · 128 GB")
    for variant, issue, label, assumption in [
        (iphone, "battery", "Weak battery", "The battery is the only component needing replacement."),
        (iphone, "charging", "Charging problem", "A technician must identify the fault before estimating parts and labour."),
        (sample_variant, "battery", "Weak battery", "An installed quote is needed before comparing a battery replacement."),
    ]:
        keys = dict(variant_id=variant, issue_id=issue)
        yield Issue(variant_id=variant, id=issue, label=label, assumption=assumption)
        def quote(kind, rupees, years, coverage):
            return Offer(**keys, kind=kind, price_paise=rupees * 100, years=years,
                         coverage=coverage, source="FixFirst illustrative pilot scenario", sample_date="2026-12-10")

        def note(kind, status, explanation):
            return OfferNote(**keys, kind=kind, status=status, explanation=explanation)

        if variant == iphone:
            yield quote("refurbished", 15000, 3, "iPhone 13, 128 GB. The example card offer saves ₹1,500 for eligible buyers. The comparison uses the full ₹15,000. Grade and seller stock are unverified.")
            yield note("new", "Unavailable", "This example has no new iPhone 13 offer or confirmed comparable replacement.")
            if issue == "battery":
                yield quote("repair", 6000, 2, "Installed battery replacement. The example total includes parts, labour and taxes. Part type is unverified.")
            else:
                yield note("repair", "Diagnosis needed", "Request a charging diagnosis and an installed quote before choosing a repair.")
        else:
            yield note("repair", "Parts only", "The example battery alone costs ₹1,800. Labour and taxes are unknown. Ask for the installed total.")
            yield quote("refurbished", 13000, 3, "Same model and storage. Grade and seller stock are unverified.")
            yield quote("new", 23000, 5, "Illustrative new-device budget. Retail offer and exact replacement are unverified.")


@asynccontextmanager
async def lifespan(app: FastAPI):
    SQLModel.metadata.create_all(engine)
    with Session(engine) as session:
        variant = Variant(id=sample_variant, name="Samsung Galaxy S23 · 128 GB")
        issue = Issue(
            variant_id=variant.id, id="display", label="Broken display",
            assumption="Assumes only the display is damaged and the rest of the phone is healthy.",
        )
        fixtures = [variant, issue]
        for kind, amount, years, coverage in [
            ("repair", 450000, 2, "Illustrative installed display estimate. Part type and charge breakdown are unknown."),
            ("refurbished", 1300000, 3, "Same model and storage. Seller, condition grade and stock are unverified."),
            ("new", 2300000, 5, "Example new-device price for comparison. Exact replacement and retail offer are unverified."),
        ]:
            fixtures.append(Offer(
                variant_id=variant.id, issue_id=issue.id, kind=kind, price_paise=amount,
                years=years, coverage=coverage, source="FixFirst project brief",
                sample_date="2026-12-10",
            ))
        fixtures.extend(pilot_examples())
        fixtures.extend(published_prices(sample_variant))
        fixtures.extend(Variant(id=key, name=name) for key, name in ADDITIONAL_VARIANTS.items())
        new_prices = [*expanded_prices(), *fault_prices()]
        for new_variant, new_issue in dict.fromkeys((row.variant_id, row.issue_id) for row in new_prices):
            fixtures.append(Issue(
                variant_id=new_variant, id=new_issue,
                label=ISSUE_DETAILS[new_issue][0],
                assumption="Assumes the selected repair resolves the fault.",
            ))
        fixtures.extend(new_prices)
        for record in fixtures:
            session.execute(insert(type(record)).values(**record.model_dump()).on_conflict_do_nothing())
        session.commit()
    yield


app = FastAPI(title="FixFirst", lifespan=lifespan)
app.include_router(nearby_router)
app.add_middleware(
    CORSMiddleware, allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?",
    allow_methods=["GET"],
)


@app.get("/api/v1/variants")
def variants(q: str = ""):
    with Session(engine) as session:
        matches = session.exec(select(Variant).order_by((Variant.id == sample_variant).desc(), Variant.name)).all()
        return [
            {
                "id": variant.id, "name": variant.name, "brand": variant.name.split()[0],
                "issues": [
                    {"id": issue.id, "label": issue.label}
                    for issue in session.exec(select(Issue).where(Issue.variant_id == variant.id)
                                              .order_by((Issue.id == "display").desc(), Issue.id))
                ],
            }
            for variant in matches if q.strip().casefold() in variant.name.casefold()
        ]


@app.get("/api/v1/variants/{variant_id}/issues/{issue_id}/comparison")
def comparison(
    variant_id: str,
    issue_id: str,
    short_repair_life: bool = False,
    installed_quote_rupees: int | None = Query(default=None, ge=1, le=1_000_000),
):
    with Session(engine) as session:
        issue = session.get(Issue, (variant_id, issue_id))
        if issue is None:
            raise HTTPException(404, "Unknown phone or issue")
        offers = session.exec(select(Offer).where(
            Offer.variant_id == variant_id, Offer.issue_id == issue_id,
        )).all()
        by_kind = {offer.kind: offer for offer in offers}
        notes = {note.kind: note for note in session.exec(select(OfferNote).where(
            OfferNote.variant_id == variant_id, OfferNote.issue_id == issue_id,
        ))}
        options = []
        annual = {}
        incomplete = []
        for kind in ("repair", "refurbished", "new"):
            offer = by_kind.get(kind)
            if offer is None:
                note = notes.get(kind)
                status = note.status if note else "Missing quote"
                message = note.explanation if note else "A complete price is needed."
                if status != "Unavailable":
                    incomplete.append(message)
                options.append({
                    "kind": kind, "status": status, "price_paise": None, "years": None,
                    "annual_rupees": None, "coverage": message, "source": "FixFirst illustrative pilot scenario",
                    "sample_date": "2026-12-10",
                })
                continue
            years = 1 if kind == "repair" and short_repair_life else offer.years
            annual[kind] = Fraction(offer.price_paise, 100 * years)
            options.append({
                "kind": kind, "price_paise": offer.price_paise,
                "years": years, "annual_rupees": round(annual[kind]),
                "coverage": offer.coverage, "source": offer.source, "sample_date": offer.sample_date,
            })
        minimum = min(annual.values(), default=None)
        best = [kind for kind in annual if annual[kind] == minimum]
        ranked = [option for option in options if option["price_paise"] is not None]
        pick = best[0] if len(best) == 1 and not incomplete else None
        reason = "Lowest estimated annual cost among the priced options."
        if incomplete:
            reason = " ".join(incomplete)
        elif not pick:
            reason = "The available figures do not identify a single lowest annual cost."
        assumption = issue.assumption
        if short_repair_life and "repair" in annual:
            assumption += " This scenario allows one more year of use after repair."
        impact = "Comparable lifecycle evidence is unavailable for this example."
        environmental_source = None
        if variant_id == iphone:
            impact = ("Apple estimated 64 kg CO₂e for the full lifecycle of a new iPhone 13, 128 GB "
                      "(iPhone 13 Product Environmental Report, September 2021, pp. 2 and 8). "
                      "Equivalent repair and refurbishment estimates are missing, so the options cannot yet be ranked.")
            environmental_source = "https://www.apple.com/environment/pdf/products/iphone/iPhone_13_PER_Sept2021.pdf"
        elif variant_id == "iphone-15-128gb":
            impact = ("Apple estimates 56 kg CO₂e over the original iPhone 15 128 GB lifecycle. "
                      "That figure covers production, transport, use and end of life. Comparable estimates "
                      "for repairing, refurbishing and buying the displayed replacement are still needed.")
            environmental_source = "https://www.apple.com/ecc-shared/environment/pdf/products/iphone/iPhone_15_and_iPhone_15_Plus_PER_June2025.pdf#page=11"
        published_life = {"repair": 1 if short_repair_life else 2, "refurbished": 3, "new": 5}
        prices = load_published_prices(session, variant_id, issue_id, published_life)
        published = [price for price in prices if price["kind"] != "part"]
        parts = [price for price in prices if price["kind"] == "part"]
        entered_quote = None
        ranked_prices = published
        if installed_quote_rupees is not None:
            years = published_life["repair"]
            entered_quote = {
                "kind": "repair",
                "price_paise": installed_quote_rupees * 100,
                "assumed_years": years,
                "annual_rupees": round(Fraction(installed_quote_rupees, years)),
                "provider": "Your quote",
                "status": "Installed repair",
                "details": "Uses the total you entered for this phone and issue.",
            }
            ranked_prices = [entered_quote, *(price for price in published if price["kind"] != "repair")]
        cheapest = min(
            (price for price in ranked_prices if price["status"] != "Out of stock"),
            key=lambda price: price["price_paise"], default=None,
        )
        return {
            "illustrative": True, "options": options,
            "published_prices": published,
            "published_parts": parts,
            "component": ISSUE_DETAILS[issue_id][1] if issue_id in ISSUE_DETAILS else None,
            "entered_repair_quote": entered_quote,
            "lowest_projected_cost": lowest_projected_cost(ranked_prices),
            "lowest_listed_upfront": cheapest["kind"] if cheapest else None,
            "environmental_source": environmental_source,
            "lowest_upfront": min(ranked, key=lambda item: item["price_paise"])["kind"] if ranked and not incomplete else None,
            "recommended": pick, "reason": reason, "assumption": assumption, "impact": impact,
            "can_adjust_repair_life": entered_quote is not None
            or any(row["kind"] == "repair" and row["assumed_years"] for row in published)
            or ("repair" in by_kind and by_kind["repair"].years > 1),
        }


web_build = root.parent / "frontend" / "build" / "web"
if (web_build / "index.html").is_file():
    app.mount("/", StaticFiles(directory=web_build, html=True), name="web")
