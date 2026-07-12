"""Branding unifié — PDF, CSV, emails, QR (logo site, couleurs CHU)."""
from __future__ import annotations

import base64
import csv
from datetime import datetime
from io import BytesIO, StringIO
from typing import Any

import qrcode
from django.conf import settings
from django.http import HttpResponse
from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import mm
from reportlab.platypus import Image, Paragraph, Spacer

from clinical.models import ParametresSite


def safe_hex_color(value: str | None, default: str = "#0d5c52") -> colors.Color:
    raw = (value or default).strip()
    if not raw.startswith("#"):
        raw = f"#{raw}"
    try:
        return colors.HexColor(raw)
    except Exception:
        return colors.HexColor(default)


def get_site_branding() -> dict[str, Any]:
    site = ParametresSite.get_instance()
    primary = (site.couleur_primaire or "#0d5c52").strip()
    if not primary.startswith("#"):
        primary = f"#{primary}"
    logo_src = None
    logo_path = None
    if site.logo_base64:
        logo_src = site.logo_base64 if site.logo_base64.startswith("data:") else f"data:image/png;base64,{site.logo_base64}"
    elif site.logo:
        base = getattr(settings, "PUBLIC_BASE_URL", "http://127.0.0.1:8000").rstrip("/")
        logo_src = f"{base}{site.logo.url}"
        try:
            logo_path = site.logo.path
        except Exception:
            logo_path = None
    return {
        "site": site,
        "nom_site": site.nom_site or "SGHI Medical",
        "adresse": site.adresse_siege or "Brazzaville, République du Congo",
        "telephone": site.telephone_contact or "",
        "email": site.email_contact or getattr(settings, "DEFAULT_FROM_EMAIL", ""),
        "footer": site.footer_texte or "",
        "primary_color": primary,
        "primary_rl": safe_hex_color(primary),
        "logo_src": logo_src,
        "logo_path": logo_path,
        "generated_at": datetime.now().strftime("%d/%m/%Y %H:%M"),
    }


def email_branding_context(extra: dict | None = None) -> dict[str, Any]:
    ctx = get_site_branding()
    ctx.update(
        {
            "nom_site": ctx["nom_site"],
            "logo_src": ctx["logo_src"],
            "site_adresse": ctx["adresse"],
            "site_telephone": ctx["telephone"],
            "site_email": ctx["email"],
            "couleur_primaire": ctx["primary_color"],
            "annee": datetime.now().year,
        }
    )
    if extra:
        ctx.update(extra)
    return ctx


def pdf_logo_flowable(branding: dict | None = None, width: float = 50, height: float = 20):
    branding = branding or get_site_branding()
    if branding.get("logo_path"):
        try:
            img = Image(branding["logo_path"], width=width * mm, height=height * mm)
            img.hAlign = "CENTER"
            return img
        except Exception:
            pass
    if branding.get("logo_src") and str(branding["logo_src"]).startswith("data:image"):
        try:
            raw = branding["logo_src"].split(",", 1)[1]
            buf = BytesIO(base64.b64decode(raw))
            img = Image(buf, width=width * mm, height=height * mm)
            img.hAlign = "CENTER"
            return img
        except Exception:
            pass
    return None


def pdf_header_block(title: str, subtitle: str | None = None, branding: dict | None = None) -> list:
    branding = branding or get_site_branding()
    styles = getSampleStyleSheet()
    story: list = []
    logo = pdf_logo_flowable(branding)
    if logo:
        story.append(logo)
        story.append(Spacer(1, 8))
    title_style = ParagraphStyle(
        "BrandedTitle",
        parent=styles["Heading1"],
        fontSize=20,
        textColor=branding["primary_rl"],
        alignment=TA_CENTER,
        spaceAfter=10,
    )
    story.append(Paragraph(f"<b>{branding['nom_site']}</b>", ParagraphStyle("SiteName", parent=styles["Normal"], alignment=TA_CENTER, fontSize=11)))
    story.append(Paragraph(branding["adresse"], ParagraphStyle("Addr", parent=styles["Normal"], alignment=TA_CENTER, fontSize=9, textColor=colors.grey)))
    if branding["telephone"] or branding["email"]:
        contact = " · ".join(x for x in [f"Tel: {branding['telephone']}" if branding["telephone"] else "", branding["email"]] if x)
        story.append(Paragraph(contact, ParagraphStyle("Contact", parent=styles["Normal"], alignment=TA_CENTER, fontSize=8, textColor=colors.grey)))
    story.append(Spacer(1, 14))
    story.append(Paragraph(title, title_style))
    if subtitle:
        story.append(Paragraph(subtitle, ParagraphStyle("Sub", parent=styles["Normal"], alignment=TA_CENTER, fontSize=10, textColor=colors.grey)))
    story.append(Spacer(1, 16))
    return story


def pdf_footer_block(branding: dict | None = None) -> list:
    branding = branding or get_site_branding()
    styles = getSampleStyleSheet()
    story: list = [Spacer(1, 20)]
    if branding.get("footer"):
        story.append(Paragraph(branding["footer"], ParagraphStyle("Footer", parent=styles["Normal"], fontSize=8, textColor=colors.grey)))
    story.append(
        Paragraph(
            f"<font size=7>Document généré le {branding['generated_at']} — {branding['nom_site']}</font>",
            ParagraphStyle("Gen", parent=styles["Normal"], alignment=TA_CENTER, textColor=colors.grey),
        )
    )
    return story


def qr_flowable(data: str, size_mm: float = 36) -> list:
    styles = getSampleStyleSheet()
    qr = qrcode.QRCode(version=None, box_size=4, border=2)
    qr.add_data(data)
    qr.make(fit=True)
    img = qr.make_image(fill_color="black", back_color="white")
    buf = BytesIO()
    img.save(buf, format="PNG")
    buf.seek(0)
    flow = Image(buf, width=size_mm * mm, height=size_mm * mm)
    flow.hAlign = "CENTER"
    return [
        flow,
        Spacer(1, 4),
        Paragraph(
            "Scannez pour vérifier en ligne",
            ParagraphStyle("QrHint", parent=styles["Normal"], alignment=TA_CENTER, fontSize=7, textColor=colors.grey),
        ),
    ]


def branded_csv_response(
    filename: str,
    headers: list[str],
    rows: list[list],
    title: str | None = None,
) -> HttpResponse:
    branding = get_site_branding()
    output = StringIO()
    writer = csv.writer(output, delimiter=";")
    writer.writerow([branding["nom_site"]])
    writer.writerow([branding["adresse"]])
    if branding["telephone"]:
        writer.writerow([f"Tel: {branding['telephone']}"])
    if title:
        writer.writerow([title])
    writer.writerow([f"Export du {branding['generated_at']}"])
    writer.writerow([])
    writer.writerow(headers)
    for row in rows:
        writer.writerow(row)
    response = HttpResponse(output.getvalue(), content_type="text/csv; charset=utf-8")
    response["Content-Disposition"] = f'attachment; filename="{filename}"'
    return response
