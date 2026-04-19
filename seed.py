"""
Data seeding pipeline.
Processes local images into 3 tiers, uploads to Supabase Storage,
and inserts post rows into the database.

Usage:
    pip install supabase Pillow
    mkdir input_images && cp *.jpg input_images/
    python seed.py
"""

import os
import io
from PIL import Image
from supabase import create_client, Client

SUPABASE_URL = "YOUR_SUPABASE_URL"
SUPABASE_KEY = "YOUR_SUPABASE_SERVICE_ROLE_KEY"
BUCKET_NAME  = "media"
INPUT_DIR    = "input_images"

supabase: Client = create_client(SUPABASE_URL, SUPABASE_KEY)


def process_and_upload():
    if not os.path.exists(INPUT_DIR):
        print(f"Create '{INPUT_DIR}' and add images.")
        return

    for filename in os.listdir(INPUT_DIR):
        if not filename.lower().endswith(('.png', '.jpg', '.jpeg')):
            continue

        filepath  = os.path.join(INPUT_DIR, filename)
        base_name = os.path.splitext(filename)[0]
        print(f"Processing: {filename}...")

        with Image.open(filepath) as img:
            fmt = img.format or "JPEG"

            # Tier 1 — Raw original
            raw_bytes = io.BytesIO()
            img.save(raw_bytes, format=fmt)
            raw_path = f"{base_name}_raw.{fmt.lower()}"

            # Tier 2 — Mobile (1080×1080 max, WebP q80)
            mobile = img.copy()
            mobile.thumbnail((1080, 1080), Image.Resampling.LANCZOS)
            mobile_bytes = io.BytesIO()
            mobile.save(mobile_bytes, format="webp", quality=80)
            mobile_path = f"{base_name}_mobile.webp"

            # Tier 3 — Thumbnail (300×300 max, WebP q70)
            thumb = img.copy()
            thumb.thumbnail((300, 300), Image.Resampling.LANCZOS)
            thumb_bytes = io.BytesIO()
            thumb.save(thumb_bytes, format="webp", quality=70)
            thumb_path = f"{base_name}_thumb.webp"

        _upload(raw_path,    raw_bytes.getvalue(),    f"image/{fmt.lower()}")
        _upload(mobile_path, mobile_bytes.getvalue(), "image/webp")
        _upload(thumb_path,  thumb_bytes.getvalue(),  "image/webp")

        raw_url    = supabase.storage.from_(BUCKET_NAME).get_public_url(raw_path)
        mobile_url = supabase.storage.from_(BUCKET_NAME).get_public_url(mobile_path)
        thumb_url  = supabase.storage.from_(BUCKET_NAME).get_public_url(thumb_path)

        supabase.table("posts").insert({
            "media_thumb_url":  thumb_url,
            "media_mobile_url": mobile_url,
            "media_raw_url":    raw_url,
        }).execute()
        print(f"  ✓ {filename} seeded.\n")


def _upload(path, data, content_type):
    try:
        supabase.storage.from_(BUCKET_NAME).upload(
            path, data, {"content-type": content_type}
        )
    except Exception:
        print(f"  ⚠ Skipping {path} (may already exist).")


if __name__ == "__main__":
    process_and_upload()
    print("Pipeline complete.")
