import tempfile
from pathlib import Path

import pymupdf


ROOT = Path(__file__).resolve().parents[1]
REPORTS = ROOT / "assets" / "demo_reports" / "reports"
TABLE = pymupdf.Rect(51.35, 225.56, 521.91, 355.57)
X = [51.35, 112.0, 309.0, 377.0, 521.91]
FONT_SIZE = 6.6
LINE_HEIGHT = 10.0
CELL_PADDING = 4.0
GRID = (0.79, 0.84, 0.85)
TEXT = (0.20, 0.25, 0.28)

REPORTS_TO_FIX = {
    "Female_Antenatal_05_NEW_CBC.pdf": [
        ("Patient name", "DEMO PATIENT F-001", "Patient ID", "SYN-F-001"),
        ("Age / Sex", "27 years / Female", "Accession ID", "SYN-F-ANC-005"),
        (
            "Specimen",
            "Whole blood (EDTA) / synthetic specimen record",
            "Collection date",
            "2026-12-11",
        ),
        (
            "Report date",
            "2026-12-11",
            "Clinical context",
            "Second trimester\n27 weeks + 0 days",
        ),
        ("Requesting unit", "PreNest Demo Unit", "Report status", "Synthetic fixture"),
    ],
    "Male_Semen_Analysis_05_NEW.pdf": [
        ("Patient name", "DEMO PATIENT M-001", "Patient ID", "SYN-M-001"),
        ("Age / Sex", "29 years / Male", "Accession ID", "SYN-M-SA-005"),
        (
            "Specimen",
            "Semen (synthetic specimen record)",
            "Collection date",
            "2026-12-11",
        ),
        (
            "Report date",
            "2026-12-11",
            "Clinical context",
            "Male fertility demonstration profile",
        ),
        ("Requesting unit", "PreNest Demo Unit", "Report status", "Synthetic fixture"),
    ],
}


def wrap_text(text, font, max_width):
    lines = []
    for paragraph in text.splitlines() or [""]:
        current = ""
        for word in paragraph.split():
            candidate = f"{current} {word}".strip()
            if font.text_length(candidate, fontsize=FONT_SIZE) <= max_width:
                current = candidate
                continue
            if current:
                lines.append(current)
            if font.text_length(word, fontsize=FONT_SIZE) <= max_width:
                current = word
                continue
            fragment = ""
            for character in word:
                if font.text_length(fragment + character, fontsize=FONT_SIZE) > max_width:
                    lines.append(fragment)
                    fragment = character
                else:
                    fragment += character
            current = fragment
        if current:
            lines.append(current)
    return lines or [""]


def draw_table(page, rows):
    font = pymupdf.Font("helv")
    wrapped_rows = []
    row_heights = []
    for row in rows:
        cells = []
        for column, value in enumerate(row):
            width = X[column + 1] - X[column] - CELL_PADDING * 2
            cells.append(wrap_text(value, font, width))
        wrapped_rows.append(cells)
        line_count = max(len(lines) for lines in cells)
        row_heights.append(max(25.0, line_count * LINE_HEIGHT + 4.0))

    if sum(row_heights) > TABLE.height:
        raise ValueError("Wrapped report details exceed the available table area.")

    background = (0.98, 0.99, 0.99)
    top = TABLE.y0
    for row_index, (cells, height) in enumerate(zip(wrapped_rows, row_heights)):
        bottom = top + height
        for column in range(4):
            cell = pymupdf.Rect(X[column], top, X[column + 1], bottom)
            page.draw_rect(
                cell,
                color=GRID,
                fill=background if row_index % 2 == 0 else (1, 1, 1),
                width=0.45,
                overlay=True,
            )
            text = "\n".join(cells[column])
            text_rect = cell + (CELL_PADDING, 0, -CELL_PADDING, 0)
            text_height = len(cells[column]) * LINE_HEIGHT
            text_rect.y0 += (height - text_height) / 2 - 0.5
            text_rect.y1 = text_rect.y0 + text_height + 1
            spare = page.insert_textbox(
                text_rect,
                text,
                fontname="helv",
                fontsize=FONT_SIZE,
                lineheight=1.1,
                color=TEXT,
                overlay=True,
            )
            if spare < -0.01:
                raise ValueError(f"Text does not fit in table cell: {text!r}")
        top = bottom


def regenerate(file_name, rows):
    path = REPORTS / file_name
    document = pymupdf.open(path)
    if len(document) != 1:
        raise ValueError(f"Expected a single-page report: {file_name}")

    page = document[0]
    original_text = page.get_text()
    required = [
        fragment
        for row in rows
        for value in row
        for fragment in value.replace(" • ", "\n").splitlines()
    ]
    missing = [value for value in required if value not in original_text]
    if missing:
        raise ValueError(f"{file_name} is missing expected source text: {missing}")

    page.add_redact_annot(TABLE, fill=(1, 1, 1), cross_out=False)
    page.apply_redactions(images=0, graphics=1, text=0)
    draw_table(page, rows)

    with tempfile.NamedTemporaryFile(
        prefix=f"{path.stem}_",
        suffix=".pdf",
        dir=path.parent,
        delete=False,
    ) as temporary:
        temporary_path = Path(temporary.name)
    try:
        document.save(temporary_path, garbage=4, deflate=True)
        generated = pymupdf.open(temporary_path)
        text = generated[0].get_text()
        generated.close()
        missing_after = [value for value in required if value not in text]
        if missing_after:
            raise ValueError(
                f"Generated {file_name} lost source text: {missing_after}"
            )
        path.write_bytes(temporary_path.read_bytes())
    finally:
        if not document.is_closed:
            document.close()
        if temporary_path.exists():
            temporary_path.unlink()


if __name__ == "__main__":
    for report_name, table_rows in REPORTS_TO_FIX.items():
        regenerate(report_name, table_rows)
        print(f"Regenerated {report_name}")
