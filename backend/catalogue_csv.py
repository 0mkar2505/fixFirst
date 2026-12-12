import csv
import hashlib
import json
from collections import defaultdict
from datetime import date
from pathlib import Path

from sqlalchemy import JSON, Column
from sqlmodel import Field, SQLModel

from pilot import ISSUE_DETAILS, PublishedPrice


DATA = Path(__file__).resolve().parent / "data"
COMPONENTS = {
    "screen": "display", "battery": "battery", "back_panel": "back-panel",
    "screen_glass": "screen-glass", "charging_port": "charging", "frame": "frame",
    "motherboard": "motherboard", "camera": "camera", "earpiece_speaker": "earpiece",
    "loudspeaker": "speaker",
    "camera_lens_glass": "camera-lens-glass", "face_id": "face-id",
    "front_camera": "front-camera", "rear_camera": "rear-camera",
    "microphone": "microphone", "power_volume_buttons": "buttons",
    "earpiece_flex": "earpiece-flex", "power_button_flex": "power-button-flex",
    "fingerprint_sensor": "fingerprint-sensor", "sub_board": "sub-board",
    "vibration_motor": "vibration-motor", "volume_button": "volume-button",
}
TYPES = {"repair_service": "repair", "part_only": "part", "new": "new", "refurbished": "refurbished"}
PILOT_IDS = {
    "apple-iphone-13": "iphone-13-128gb", "apple-iphone-14": "iphone-14-128gb",
    "apple-iphone-15": "iphone-15-128gb", "samsung-galaxy-s23-5g": "galaxy-s23-128gb",
    "samsung-galaxy-s24-5g": "galaxy-s24-128gb", "google-pixel-8": "pixel-8-128gb",
    "nothing-phone-2a": "phone-2a-128gb", "vivo-v29": "v29-128gb",
}


class SourceSnapshot(SQLModel, table=True):
    id: str = Field(primary_key=True)
    device_id: str = Field(index=True)
    data: dict = Field(sa_column=Column(JSON, nullable=False))


def read_rows(filename):
    with (DATA / filename).open(encoding="utf-8-sig", newline="") as source:
        yield from csv.DictReader(source)


def part_key(row):
    return tuple(row[key] for key in (
        "device_id", "component", "storage_gb", "color", "provider",
        "source_url", "source_checked_on", "listed_price_inr",
    ))


def fallback_name(device):
    words = device.split("-")
    casing = {"iphone": "iPhone", "se": "SE", "xr": "XR", "xs": "XS", "5g": "5G",
              "oneplus": "OnePlus", "iqoo": "iQOO", "16e": "16e"}
    return " ".join(casing.get(word, word.capitalize()) for word in words)


def snapshot(device, row):
    digest = hashlib.sha256(json.dumps(row, sort_keys=True).encode()).hexdigest()
    return SourceSnapshot(id=digest, device_id=device, data=row)


def catalogue_records(variant_type, issue_type, existing_ids):
    parts = {part_key(row): row for row in read_rows("fixfirst_parts_catalogue.csv")}
    devices = defaultdict(list)
    names = {}
    for row in read_rows("fixfirst_price_snapshots.csv"):
        device = row["device_id"]
        if row["currency"] != "INR" or int(row["listed_price_inr"]) <= 0:
            raise ValueError(f"Invalid price for {device}")
        part = parts.get(part_key(row)) if row["price_type"] == "part_only" else None
        if part:
            names[device] = f"{part['brand']} {part['model_name']}"
            row.update({key: part[key] for key in (
                "source_model_code", "part_name", "candidate_model_codes", "model_code_reference_url",
            )})
        yield snapshot(device, row)
        devices[device].append(row)

    alternatives = defaultdict(list)
    for row in read_rows("fixfirst_replacement_options.csv"):
        device = row["requested_device_id"]
        yield snapshot(device, row)
        if row["relationship"] == "alternative_new":
            alternatives[device].append(row)

    for device, rows in devices.items():
        replacement = min(
            (row for row in alternatives[device] if row["availability"] != "out_of_stock"),
            key=lambda row: (-date.fromisoformat(row["source_checked_on"]).toordinal(),
                             int(row["price_inr"])),
            default=None,
        )
        sizes = {row["storage_gb"] for row in rows if row["storage_gb"]}
        if device in PILOT_IDS:
            sizes.add("128")
        if device in existing_ids:
            sizes.add("")
        for size in sorted(sizes or {""}):
            variant = PILOT_IDS[device] if device in PILOT_IDS and size == "128" else (
                f"{device}-{size}gb" if size else device
            )
            name = names.get(device) or fallback_name(device)
            yield variant_type(id=variant, name=f"{name} · {size} GB" if size else name)
            applicable = [row for row in rows if row["storage_gb"] in ("", size)]
            issues = {"display", "battery"} | {
                COMPONENTS[row["component"]] for row in applicable if row["component"]
            }
            for issue in sorted(issues):
                yield issue_type(variant_id=variant, id=issue, label=ISSUE_DETAILS[issue][0],
                                 assumption="Assumes the selected repair resolves the fault.")
                selected = {}
                for row in applicable:
                    if row["component"] and COMPONENTS[row["component"]] != issue:
                        continue
                    kind = TYPES[row["price_type"]]
                    checked = date.fromisoformat(row["source_checked_on"])
                    amount = int(row["calculated_service_total_inr"] or row["listed_price_inr"])
                    # The existing comparison cards show one listing per kind and check date.
                    order = (
                        row["availability"] == "out_of_stock",
                        row["availability"] != "in_stock",
                        amount, row["provider"], row["source_url"],
                    )
                    key = (kind, checked)
                    if key not in selected or order < selected[key][0]:
                        selected[key] = (order, row)
                for (kind, checked), (order, row) in selected.items():
                    details = [row["notes"]]
                    for field, suffix in (("storage_gb", " GB"), ("condition", ""), ("color", ""),
                                          ("warranty_months", "-month warranty")):
                        if row[field]:
                            details.append(row[field] + suffix)
                    status = "Out of stock" if order[0] else {
                        "repair": "Published estimate", "part": "Parts only",
                        "refurbished": "Listed · stock unconfirmed", "new": "Listed · stock unconfirmed",
                    }[kind]
                    if kind in {"refurbished", "new"} and row["availability"] == "in_stock":
                        status = "In stock when checked"
                    yield PublishedPrice(variant_id=variant, issue_id=issue, checked_on=checked,
                                         kind=kind, provider=row["provider"], source_url=row["source_url"],
                                         price_paise=order[2] * 100, status=status, details=" ".join(details))
                if replacement and not any(kind == "new" for kind, _ in selected):
                    offered = f"{replacement['offered_brand']} {replacement['offered_model']}"
                    yield PublishedPrice(
                        variant_id=variant, issue_id=issue, kind="new",
                        checked_on=date.fromisoformat(replacement["source_checked_on"]),
                        provider=replacement["provider"], source_url=replacement["source_url"],
                        price_paise=int(replacement["price_inr"]) * 100, status="New replacement",
                        details=f"{offered}, {replacement['storage_gb']} GB. "
                                f"{replacement['selection_note']} Confirm stock and checkout price.",
                    )
