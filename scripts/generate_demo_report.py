#!/usr/bin/env python3
"""Generate a synthetic report that exercises one yellow scan-gate case."""

from __future__ import annotations

import argparse
from pathlib import Path

from reportlab.lib.pagesizes import A4
from reportlab.pdfgen.canvas import Canvas


ROOT = Path(__file__).resolve().parents[1]
DEFAULT_OUTPUT = ROOT / "assets" / "demo_reports" / "demo_scan_yellow_test.pdf"
PROTECTED_REPORT_NAMES = {
    "demo_scan_dec.pdf",
    "report1_jan.pdf",
    "report2_apr.pdf",
    "report3_jul.pdf",
    "report4_oct.pdf",
}

# AMH is intentionally reported in pmol/L instead of the saved trend's ng/mL.
# The value is equivalent, but the scanner should request one tap after
# conversion; the other nine tests should remain auto-verified.
ROWS = (
    ("Hemoglobin", "12.7", "g/dL", "12.0 - 15.0"),
    ("Fasting Blood Sugar", "94", "mg/dL", "70 - 99"),
    ("HbA1c", "5.5", "%", "4.0 - 5.6"),
    ("Fasting Insulin", "14.2", "uIU/mL", "2.6 - 24.9"),
    ("TSH", "2.6", "uIU/mL", "0.4 - 4.0"),
    ("LH", "9.4", "mIU/mL", "2.4 - 12.6"),
    ("FSH", "6.1", "mIU/mL", "3.5 - 12.5"),
    ("Prolactin", "17.0", "ng/mL", "4.8 - 23.3"),
    ("AMH", "20.0", "pmol/L", "7.1 - 28.6"),
    ("Serum Testosterone", "42", "ng/dL", "8 - 48"),
)


def build_report(output: Path) -> None:
    if output.name.lower() in PROTECTED_REPORT_NAMES:
        raise ValueError(f"Refusing to overwrite an existing demo report: {output}")

    output.parent.mkdir(parents=True, exist_ok=True)
    page_width, page_height = A4
    pdf = Canvas(str(output), pagesize=A4, pageCompression=0)
    pdf.setTitle("Synthetic Demo Lab Report - Yellow Gate Test")
    pdf.setAuthor("PreNest synthetic demo data")
    pdf.setSubject("Fictional data for scanner confidence-gate testing")

    pdf.setFont("Helvetica-Bold", 15)
    pdf.drawString(
        50,
        page_height - 50,
        "SAMPLE DIAGNOSTICS - DEMO DATA, NOT A REAL REPORT",
    )

    pdf.setFont("Helvetica", 11)
    pdf.drawString(50, page_height - 80, "Patient: Demo User (fictional)")
    pdf.drawString(50, page_height - 98, "Report Date: 25/12/2026")
    pdf.drawString(50, page_height - 116, "Cycle Day: 8")

    columns = (
        (50, "Test Name"),
        (250, "Result"),
        (340, "Unit"),
        (430, "Reference Range"),
    )
    pdf.setFont("Helvetica-Bold", 11)
    for x, label in columns:
        pdf.drawString(x, page_height - 155, label)

    pdf.setStrokeColorRGB(0.35, 0.35, 0.35)
    pdf.setLineWidth(0.7)
    pdf.line(50, page_height - 162, page_width - 50, page_height - 162)

    pdf.setFont("Helvetica", 11)
    for index, row in enumerate(ROWS):
        y = page_height - 185 - index * 26
        for (x, _), value in zip(columns, row, strict=True):
            pdf.drawString(x, y, value)

    pdf.save()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--output",
        type=Path,
        default=DEFAULT_OUTPUT,
        help=f"PDF destination (default: {DEFAULT_OUTPUT})",
    )
    args = parser.parse_args()
    try:
        build_report(args.output.resolve())
    except (OSError, ValueError) as error:
        parser.error(str(error))
    print(f"Generated synthetic yellow-gate demo PDF: {args.output.resolve()}")


if __name__ == "__main__":
    main()
