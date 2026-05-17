"""Phase 1 — Upload data/partitioned/**/loans.csv to GCS.

Destination:
    gs://de-zoomcamp-2025-12345-credit-data-lake/lending-club/{year}/{month}/loans.csv
"""

from pathlib import Path
from google.cloud import storage

PROJECT_ID = "de-zoomcamp-2025-12345"
BUCKET_NAME = "de-zoomcamp-2025-12345-credit-data-lake"
GCS_PREFIX = "lending-club"
LOCAL_DIR = Path("data/partitioned")


def main() -> None:
    client = storage.Client(project=PROJECT_ID)
    bucket = client.bucket(BUCKET_NAME)

    files = sorted(LOCAL_DIR.rglob("*.csv"))
    print(f"Uploading {len(files)} files to gs://{BUCKET_NAME}/{GCS_PREFIX}/ ...")
    for filepath in files:
        relative = filepath.relative_to(LOCAL_DIR)
        gcs_path = f"{GCS_PREFIX}/{relative}"
        blob = bucket.blob(gcs_path)
        blob.upload_from_filename(str(filepath))
        print(f"  uploaded gs://{BUCKET_NAME}/{gcs_path}")

    print("Done.")


if __name__ == "__main__":
    main()
