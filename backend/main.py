from contextlib import asynccontextmanager
from collections import defaultdict
from fractions import Fraction
from os import getenv
from pathlib import Path
from typing import Annotated
from uuid import UUID

import httpx
from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.middleware.cors import CORSMiddleware
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from fastapi.staticfiles import StaticFiles
from pydantic import BaseModel, Field as InputField
from sqlalchemy import text
from sqlalchemy.dialects.postgresql import insert as postgres_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.engine import make_url
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.schema import CreateSchema
from sqlmodel import Field, Session, SQLModel, create_engine, select

from pilot import ADDITIONAL_VARIANTS, ISSUE_DETAILS, PublishedPrice, expanded_prices, fault_prices, load_published_prices, lowest_projected_cost, published_prices
from nearby import router as nearby_router
from catalogue_csv import catalogue_records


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


class SavedPhone(SQLModel, table=True):
    user_id: UUID = Field(primary_key=True)
    variant_id: str = Field(foreign_key="variant.id")
    issue_id: str | None = None


class PhoneSelection(BaseModel):
    variant_id: str = InputField(min_length=1, max_length=128)
    issue_id: str | None = InputField(default=None, min_length=1, max_length=128)


class SavedPhoneView(PhoneSelection):
    name: str


root = Path(__file__).resolve().parent
CATALOGUE_SCHEMA = "fixfirst"


def database_engine():
    configured = getenv("DATABASE_URL")
    if not configured:
        if getenv("FIXFIRST_REQUIRE_POSTGRES") == "1":
            raise RuntimeError("DATABASE_URL is required for the hosted API.")
        return create_engine(f"sqlite:///{(root / 'fixfirst.sqlite3').as_posix()}")
    url = make_url(configured)
    if url.drivername in {"postgres", "postgresql", "postgresql+psycopg"}:
        if url.host not in {"localhost", "127.0.0.1", "::1", None} and "sslmode" not in url.query:
            ca = (
                str(root / "supabase-ca.crt")
                if url.host.endswith(".pooler.supabase.com")
                else "system"
            )
            url = url.update_query_dict({"sslmode": "verify-full", "sslrootcert": ca})
        return create_engine(
            url.set(drivername="postgresql+psycopg"),
            pool_pre_ping=True,
            execution_options={"schema_translate_map": {None: CATALOGUE_SCHEMA}},
            connect_args={"prepare_threshold": None},
        )
    raise ValueError("DATABASE_URL must be a PostgreSQL connection URL.")


engine = database_engine()
sample_variant = "galaxy-s23-128gb"
iphone = "iphone-13-128gb"


def insert_for(session: Session):
    return postgres_insert if session.get_bind().dialect.name == "postgresql" else sqlite_insert


def store_catalogue(session: Session, records, *, update_prices=False):
    rows_by_type = defaultdict(list)
    for record in records:
        rows_by_type[type(record)].append(record.model_dump())
    insert = insert_for(session)
    for model, rows in rows_by_type.items():
        keys = [column.name for column in model.__table__.primary_key]
        update = update_prices and model is PublishedPrice
        if update:
            rows = list({tuple(row[key] for key in keys): row for row in rows}.values())
        for offset in range(0, len(rows), 75):
            statement = insert(model).values(rows[offset:offset + 75])
            if update:
                changes = {key: statement.excluded[key] for key in rows[0] if key not in keys}
                statement = statement.on_conflict_do_update(index_elements=keys, set_=changes)
            else:
                statement = statement.on_conflict_do_nothing()
            session.execute(statement)


def profile_user(
    auth: Annotated[HTTPAuthorizationCredentials | None, Depends(HTTPBearer(auto_error=False))],
) -> UUID:
    if auth is None:
        raise HTTPException(401, "Sign in to access your profile.", headers={"WWW-Authenticate": "Bearer"})
    url = getenv("SUPABASE_URL", "").strip().rstrip("/")
    key = getenv("SUPABASE_PUBLISHABLE_KEY", "").strip()
    if not url.startswith("https://") or not key:
        raise HTTPException(503, "Account service is not configured.")
    try:
        response = httpx.get(
            f"{url}/auth/v1/user",
            headers={"apikey": key, "Authorization": f"Bearer {auth.credentials}"},
            timeout=5.0,
        )
    except httpx.RequestError as exc:
        raise HTTPException(503, "Account service is unavailable.") from exc
    if response.status_code in {401, 403}:
        raise HTTPException(401, "Sign in again.", headers={"WWW-Authenticate": "Bearer"})
    if response.status_code != 200:
        raise HTTPException(503, "Account service is unavailable.")
    try:
        return UUID(response.json()["id"])
    except (ValueError, KeyError, TypeError) as exc:
        raise HTTPException(503, "Account service returned an invalid user.") from exc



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
    with engine.begin() as connection:
        if connection.dialect.name == "postgresql":
            connection.execute(text("SELECT pg_advisory_xact_lock(719641950)"))
            connection.execute(CreateSchema(CATALOGUE_SCHEMA, if_not_exists=True))
        SQLModel.metadata.create_all(connection)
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
        store_catalogue(session, fixtures)
        existing_ids = set(session.exec(select(Variant.id)))
        store_catalogue(session, catalogue_records(Variant, Issue, existing_ids), update_prices=True)
        session.commit()
    yield


app = FastAPI(title="FixFirst", lifespan=lifespan)
app.include_router(nearby_router)
app.add_middleware(
    CORSMiddleware, allow_origin_regex=r"http://(localhost|127\.0\.0\.1)(:\d+)?",
    allow_methods=["GET", "PUT"], allow_headers=["Authorization", "Content-Type"],
)


@app.get("/health")
def health():
    try:
        with engine.connect() as connection:
            connection.execute(text("SELECT 1"))
    except SQLAlchemyError:
        raise HTTPException(503, "Database unavailable.") from None
    return {"status": "ok"}


@app.get("/api/v1/profile/phone")
def get_saved_phone(user_id: Annotated[UUID, Depends(profile_user)]) -> SavedPhoneView | None:
    with Session(engine) as session:
        phone = session.get(SavedPhone, user_id)
        if phone is None:
            return None
        variant = session.get(Variant, phone.variant_id)
        if variant is None:
            return None
        return SavedPhoneView(variant_id=phone.variant_id, issue_id=phone.issue_id, name=variant.name)


@app.put("/api/v1/profile/phone")
def save_phone(
    selection: PhoneSelection,
    user_id: Annotated[UUID, Depends(profile_user)],
) -> SavedPhoneView:
    with Session(engine) as session:
        variant = session.get(Variant, selection.variant_id)
        if variant is None or (
            selection.issue_id is not None
            and session.get(Issue, (selection.variant_id, selection.issue_id)) is None
        ):
            raise HTTPException(404, "Unknown phone or issue.")
        values = selection.model_dump()
        saved = SavedPhoneView(**values, name=variant.name)
        insert = insert_for(session)(SavedPhone).values(user_id=user_id, **values)
        session.execute(insert.on_conflict_do_update(index_elements=["user_id"], set_=values))
        session.commit()
        return saved


@app.get("/api/v1/variants")
def variants(q: str = "", variant_id: str | None = Query(default=None, max_length=128)):
    with Session(engine) as session:
        query = select(Variant).order_by((Variant.id == sample_variant).desc(), Variant.name)
        if variant_id is not None:
            query = query.where(Variant.id == variant_id)
        matches = session.exec(query).all()
        latest = {}
        if variant_id is None:
            for phone, issue, kind, amount, status in session.exec(
                select(PublishedPrice.variant_id, PublishedPrice.issue_id, PublishedPrice.kind,
                       PublishedPrice.price_paise, PublishedPrice.status)
                .where(PublishedPrice.kind.in_(("repair", "refurbished", "new")))
                .order_by(PublishedPrice.checked_on.desc(), PublishedPrice.issue_id)
            ):
                latest.setdefault((phone, issue if kind == "repair" else None, kind), (amount, status))
        priced_issues = {
            (phone, issue) for (phone, issue, _), (amount, status) in latest.items()
            if amount > 0 and status != "Out of stock"
        }
        issues_by_variant = {}
        for issue in session.exec(select(Issue).order_by((Issue.id == "display").desc(), Issue.id)):
            if (variant_id is not None or (issue.variant_id, None) in priced_issues
                    or (issue.variant_id, issue.id) in priced_issues):
                issues_by_variant.setdefault(issue.variant_id, []).append({"id": issue.id, "label": issue.label})
        return [
            {
                "id": variant.id, "name": variant.name, "brand": variant.name.split()[0],
                "issues": issues_by_variant.get(variant.id, []),
            }
            for variant in matches
            if variant.id in issues_by_variant and q.strip().casefold() in variant.name.casefold()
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
