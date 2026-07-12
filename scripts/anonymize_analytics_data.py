#!/usr/bin/env python3
import argparse
import csv
import hashlib
from pathlib import Path


def hash_value(value: str) -> str:
    return hashlib.sha256(value.encode("utf-8")).hexdigest()[:16]


def anonymize_row(row: dict, columns: list[str]) -> dict:
    out = dict(row)
    for col in columns:
        if col in out and out[col] not in (None, ""):
            out[col] = hash_value(str(out[col]))
    return out


def main() -> None:
    parser = argparse.ArgumentParser(description="Anonymize CSV analytics exports")
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--columns", default="patient_id,nom,prenom,email,telephone")
    args = parser.parse_args()

    src = Path(args.input)
    dst = Path(args.output)
    columns = [c.strip() for c in args.columns.split(",") if c.strip()]

    with src.open("r", encoding="utf-8", newline="") as fh_in, dst.open("w", encoding="utf-8", newline="") as fh_out:
        reader = csv.DictReader(fh_in)
        writer = csv.DictWriter(fh_out, fieldnames=reader.fieldnames)
        writer.writeheader()
        for row in reader:
            writer.writerow(anonymize_row(row, columns))

    print(f"Anonymized export written to {dst}")


if __name__ == "__main__":
    main()
