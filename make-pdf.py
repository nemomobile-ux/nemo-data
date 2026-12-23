#!/usr/bin/python3
# Writes documents/project-workshop-vienna.pdf: one A4 page of text in Helvetica, no other tools needed.
# Usage: ./make-pdf.py
import os

# (font size, text) per line, from the top of the page
lines = [
    (22, "Project workshop"),
    (12, "Albertina, Vienna - Saturday 14:00 to 16:00"),
    (12, ""),
    (15, "Goals"),
    (12, "- Agree on the features of the next release"),
    (12, "- Split the work between the Prague and Vienna teams"),
    (12, "- Plan the tests on real phones"),
    (12, ""),
    (15, "Programme"),
    (12, "14:00  Welcome and a short demo of the phone"),
    (12, "14:20  What the users asked for"),
    (12, "14:50  Coffee break"),
    (12, "15:05  Planning in small groups"),
    (12, "15:40  Results and next steps"),
    (12, ""),
    (15, "Travel"),
    (12, "The train leaves Brno main station at 7:00 and arrives in Vienna at 8:30."),
    (12, "Helena has the tickets for the whole team."),
]

text = "BT\n"
y = 780
for size, line in lines:
    y -= size + 10
    line = line.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")
    text += f"/F1 {size} Tf 1 0 0 1 60 {y} Tm ({line}) Tj\n"
text += "ET\n"

objects = [
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R "
    "/Resources << /Font << /F1 5 0 R >> >> >>",
    f"<< /Length {len(text)} >>\nstream\n{text}endstream",
    "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>",
    "<< /Title (Project workshop) >>",
]

pdf = "%PDF-1.4\n"
offsets = []
for number, body in enumerate(objects, start=1):
    offsets.append(len(pdf))
    pdf += f"{number} 0 obj\n{body}\nendobj\n"
xref = len(pdf)
pdf += f"xref\n0 {len(objects) + 1}\n0000000000 65535 f \n"
for offset in offsets:
    pdf += f"{offset:010d} 00000 n \n"
pdf += f"trailer\n<< /Size {len(objects) + 1} /Root 1 0 R /Info 6 0 R >>\nstartxref\n{xref}\n%%EOF\n"

path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "documents", "project-workshop-vienna.pdf")
with open(path, "w", encoding="ascii") as output:
    output.write(pdf)
