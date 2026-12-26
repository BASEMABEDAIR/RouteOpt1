"""Compile the report. Requires `pip install typst`.

usage: python report/build.py --name "Full Name" --id 12345 --email me@example.edu
                              [--ai-statement "What I checked and changed ..."]
"""
import argparse
from pathlib import Path

import typst

ROOT = Path(__file__).resolve().parent.parent
parser = argparse.ArgumentParser()
for option in ("--name", "--id", "--email", "--ai-statement"):
    parser.add_argument(option, default="")
options = parser.parse_args()
output = ROOT / f"CS612_{options.id or 'StudentID'}_Report.pdf"
typst.compile(ROOT / "report" / "report.typ", output=output, root=ROOT, sys_inputs={
    "name": options.name, "id": options.id, "email": options.email,
    "aistatement": options.ai_statement})
print(output)
