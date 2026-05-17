"""Phase 1 — Split lending_club_2015_2016.csv into one CSV per (year, month).

Output layout:
    data/partitioned/{year}/{month:02d}/loans.csv

Each monthly file becomes one GCS object in Phase 1's upload step.
"""

import pandas as pd
from pathlib import Path

SOURCE_CSV = Path(
    "../../01-docker-terraform/credit-pipeline/data/lending_club_2015_2016.csv"
)
OUTPUT_DIR = Path("data/partitioned")


def main() -> None:
    print(f"Reading {SOURCE_CSV} ...")
    df = pd.read_csv(SOURCE_CSV, low_memory=False)
    print(f"  loaded {len(df):,} rows, {len(df.columns)} columns")

    df["issue_d"] = pd.to_datetime(df["issue_d"], format="%b-%Y", errors="coerce")
    df = df.dropna(subset=["issue_d"])

    df["default_flag"] = df["loan_status"].map(
        {"Fully Paid": 0, "Charged Off": 1, "Default": 1}
    )

    df["int_rate"] = (
        df["int_rate"].astype(str).str.replace("%", "").str.strip()
    )
    df["int_rate"] = pd.to_numeric(df["int_rate"], errors="coerce")

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    groups = df.groupby([df["issue_d"].dt.year, df["issue_d"].dt.month])
    for (year, month), group in groups:
        folder = OUTPUT_DIR / str(int(year)) / f"{int(month):02d}"
        folder.mkdir(parents=True, exist_ok=True)
        filepath = folder / "loans.csv"
        group.to_csv(filepath, index=False)
        print(f"  wrote {len(group):>7,} rows -> {filepath}")

    print("Done.")


if __name__ == "__main__":
    main()
