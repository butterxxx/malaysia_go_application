import csv
import io
import os
import tempfile
import time
import zipfile
from datetime import datetime, timezone

import requests


GTFS_URL = (
    "https://api.data.gov.my/gtfs-static/prasarana"
    "?category=rapid-bus-penang"
)

SOURCE_CATEGORY = "rapid-bus-penang"
BATCH_SIZE = 1000

SUPABASE_URL = os.environ["SUPABASE_URL"].rstrip("/")
SUPABASE_SECRET_KEY = os.environ["SUPABASE_SECRET_KEY"]

REST_URL = f"{SUPABASE_URL}/rest/v1"

HEADERS = {
    "apikey": SUPABASE_SECRET_KEY,
    "Authorization": f"Bearer {SUPABASE_SECRET_KEY}",
    "Content-Type": "application/json",
    "Prefer": "resolution=merge-duplicates,return=minimal",
}


def request_with_retry(
    method,
    url,
    *,
    params=None,
    json=None,
    timeout=120,
    retries=5,
):
    last_error = None

    for attempt in range(1, retries + 1):
        try:
            response = requests.request(
                method,
                url,
                headers=HEADERS,
                params=params,
                json=json,
                timeout=timeout,
            )

            if response.status_code < 400:
                return response

            last_error = RuntimeError(
                f"HTTP {response.status_code}: {response.text}"
            )

        except requests.RequestException as error:
            last_error = error

        if attempt < retries:
            wait_seconds = min(2 ** attempt, 20)

            print(
                f"Request failed. "
                f"Retrying in {wait_seconds}s "
                f"({attempt}/{retries})"
            )

            time.sleep(wait_seconds)

    raise RuntimeError(
        f"Supabase request failed after {retries} attempts: "
        f"{last_error}"
    )


def upsert_batch(
    table,
    rows,
    conflict_columns,
):
    if not rows:
        return

    request_with_retry(
        "POST",
        f"{REST_URL}/{table}",
        params={
            "on_conflict": conflict_columns,
        },
        json=rows,
    )


def download_gtfs():
    print("Downloading Rapid Penang GTFS...")

    response = requests.get(
        GTFS_URL,
        stream=True,
        timeout=(30, 300),
    )

    response.raise_for_status()

    temporary_file = tempfile.NamedTemporaryFile(
        suffix=".zip",
        delete=False,
    )

    downloaded = 0

    with temporary_file as file:
        for chunk in response.iter_content(
            chunk_size=1024 * 1024,
        ):
            if not chunk:
                continue

            file.write(chunk)
            downloaded += len(chunk)

    print(
        f"GTFS downloaded: "
        f"{downloaded / 1024 / 1024:.2f} MB"
    )

    return temporary_file.name


def open_csv(
    archive,
    filename,
):
    gtfs_file = archive.open(filename)

    text_file = io.TextIOWrapper(
        gtfs_file,
        encoding="utf-8-sig",
        newline="",
    )

    return text_file, csv.DictReader(text_file)


def clean(value):
    if value is None:
        return ""

    return str(value).strip()


def nullable(value):
    value = clean(value)

    return value if value else None


def integer(value, default=None):
    value = clean(value)

    if not value:
        return default

    try:
        return int(value)
    except ValueError:
        return default


def number(value, default=None):
    value = clean(value)

    if not value:
        return default

    try:
        return float(value)
    except ValueError:
        return default


def boolean(value):
    return clean(value) == "1"


def gtfs_date(value):
    value = clean(value)

    if len(value) != 8:
        raise ValueError(
            f"Invalid GTFS date: {value}"
        )

    return (
        f"{value[0:4]}-"
        f"{value[4:6]}-"
        f"{value[6:8]}"
    )


def sync_csv(
    archive,
    filename,
    table,
    conflict_columns,
    mapper,
    synced_at,
    required=True,
):
    try:
        text_file, reader = open_csv(
            archive,
            filename,
        )
    except KeyError:
        if required:
            raise

        print(
            f"{filename} not found. Skipping."
        )

        return 0

    batch = []
    processed = 0
    skipped = 0

    try:
        for row in reader:
            try:
                mapped = mapper(
                    row,
                    synced_at,
                )
            except Exception as error:
                skipped += 1

                if skipped <= 10:
                    print(
                        f"Skipped invalid row "
                        f"in {filename}: {error}"
                    )

                continue

            if mapped is None:
                skipped += 1
                continue

            batch.append(mapped)

            if len(batch) >= BATCH_SIZE:
                upsert_batch(
                    table,
                    batch,
                    conflict_columns,
                )

                processed += len(batch)
                batch.clear()

                if processed % 10000 == 0:
                    print(
                        f"{filename}: "
                        f"{processed:,} synced"
                    )

        if batch:
            upsert_batch(
                table,
                batch,
                conflict_columns,
            )

            processed += len(batch)

    finally:
        text_file.close()

    print(
        f"{filename}: "
        f"{processed:,} synced, "
        f"{skipped:,} skipped"
    )

    return processed


def map_agency(
    row,
    synced_at,
):
    agency_name = clean(
        row.get("agency_name")
    )

    agency_id = (
        clean(row.get("agency_id"))
        or agency_name
    )

    if not agency_id or not agency_name:
        return None

    return {
        "agency_id": agency_id,
        "agency_name": agency_name,
        "agency_url": nullable(
            row.get("agency_url")
        ),
        "agency_timezone": nullable(
            row.get("agency_timezone")
        ),
        "agency_phone": nullable(
            row.get("agency_phone")
        ),
        "agency_lang": nullable(
            row.get("agency_lang")
        ),
        "source_category": SOURCE_CATEGORY,
        "synced_at": synced_at,
    }


def map_route(
    row,
    synced_at,
):
    route_id = clean(
        row.get("route_id")
    )

    if not route_id:
        return None

    return {
        "route_id": route_id,
        "agency_id": nullable(
            row.get("agency_id")
        ),
        "route_short_name": nullable(
            row.get("route_short_name")
        ),
        "route_long_name": nullable(
            row.get("route_long_name")
        ),
        "route_type": integer(
            row.get("route_type"),
            3,
        ),
        "source_category": SOURCE_CATEGORY,
        "synced_at": synced_at,
    }


def map_stop(
    row,
    synced_at,
):
    stop_id = clean(
        row.get("stop_id")
    )

    stop_name = clean(
        row.get("stop_name")
    )

    latitude = number(
        row.get("stop_lat")
    )

    longitude = number(
        row.get("stop_lon")
    )

    if (
        not stop_id
        or not stop_name
        or latitude is None
        or longitude is None
    ):
        return None

    return {
        "stop_id": stop_id,
        "stop_code": nullable(
            row.get("stop_code")
        ),
        "stop_name": stop_name,
        "latitude": latitude,
        "longitude": longitude,
        "source_category": SOURCE_CATEGORY,
        "synced_at": synced_at,
    }


def map_calendar(
    row,
    synced_at,
):
    service_id = clean(
        row.get("service_id")
    )

    if not service_id:
        return None

    return {
        "service_id": service_id,
        "monday": boolean(
            row.get("monday")
        ),
        "tuesday": boolean(
            row.get("tuesday")
        ),
        "wednesday": boolean(
            row.get("wednesday")
        ),
        "thursday": boolean(
            row.get("thursday")
        ),
        "friday": boolean(
            row.get("friday")
        ),
        "saturday": boolean(
            row.get("saturday")
        ),
        "sunday": boolean(
            row.get("sunday")
        ),
        "start_date": gtfs_date(
            row.get("start_date")
        ),
        "end_date": gtfs_date(
            row.get("end_date")
        ),
        "source_category": SOURCE_CATEGORY,
        "synced_at": synced_at,
    }


def map_trip(
    row,
    synced_at,
):
    trip_id = clean(
        row.get("trip_id")
    )

    route_id = clean(
        row.get("route_id")
    )

    if not trip_id or not route_id:
        return None

    return {
        "trip_id": trip_id,
        "route_id": route_id,
        "service_id": nullable(
            row.get("service_id")
        ),
        "trip_headsign": nullable(
            row.get("trip_headsign")
        ),
        "direction_id": integer(
            row.get("direction_id")
        ),
        "shape_id": nullable(
            row.get("shape_id")
        ),
        "source_category": SOURCE_CATEGORY,
        "synced_at": synced_at,
    }


def map_stop_time(
    row,
    synced_at,
):
    trip_id = clean(
        row.get("trip_id")
    )

    stop_id = clean(
        row.get("stop_id")
    )

    stop_sequence = integer(
        row.get("stop_sequence")
    )

    if (
        not trip_id
        or not stop_id
        or stop_sequence is None
    ):
        return None

    return {
        "trip_id": trip_id,
        "stop_id": stop_id,
        "stop_sequence": stop_sequence,
        "arrival_time": nullable(
            row.get("arrival_time")
        ),
        "departure_time": nullable(
            row.get("departure_time")
        ),
        "stop_headsign": nullable(
            row.get("stop_headsign")
        ),
        "shape_distance_traveled": number(
            row.get("shape_dist_traveled")
        ),
        "source_category": SOURCE_CATEGORY,
        "synced_at": synced_at,
    }


def map_shape(
    row,
    synced_at,
):
    shape_id = clean(
        row.get("shape_id")
    )

    sequence = integer(
        row.get("shape_pt_sequence")
    )

    latitude = number(
        row.get("shape_pt_lat")
    )

    longitude = number(
        row.get("shape_pt_lon")
    )

    if (
        not shape_id
        or sequence is None
        or latitude is None
        or longitude is None
    ):
        return None

    return {
        "shape_id": shape_id,
        "shape_pt_sequence": sequence,
        "latitude": latitude,
        "longitude": longitude,
        "shape_distance_traveled": number(
            row.get("shape_dist_traveled")
        ),
        "source_category": SOURCE_CATEGORY,
        "synced_at": synced_at,
    }


def run_sync():
    started_at = datetime.now(
        timezone.utc
    )

    synced_at = (
        started_at.isoformat()
    )

    print(
        "Rapid Penang GTFS sync started:"
    )

    print(synced_at)

    zip_path = download_gtfs()

    try:
        with zipfile.ZipFile(
            zip_path,
            "r",
        ) as archive:
            print(
                "GTFS files:"
            )

            for name in archive.namelist():
                print(f"  {name}")

            counts = {}

            counts["agencies"] = sync_csv(
                archive,
                "agency.txt",
                "transit_agency",
                "agency_id",
                map_agency,
                synced_at,
            )

            counts["routes"] = sync_csv(
                archive,
                "routes.txt",
                "transit_route",
                "route_id",
                map_route,
                synced_at,
            )

            counts["stops"] = sync_csv(
                archive,
                "stops.txt",
                "transit_stop",
                "stop_id",
                map_stop,
                synced_at,
            )

            counts["calendars"] = sync_csv(
                archive,
                "calendar.txt",
                "transit_service_calendar",
                "service_id",
                map_calendar,
                synced_at,
                required=False,
            )

            counts["trips"] = sync_csv(
                archive,
                "trips.txt",
                "transit_trip",
                "trip_id",
                map_trip,
                synced_at,
            )

            counts["stop_times"] = sync_csv(
                archive,
                "stop_times.txt",
                "transit_stop_time",
                "trip_id,stop_sequence",
                map_stop_time,
                synced_at,
            )

            counts["shapes"] = sync_csv(
                archive,
                "shapes.txt",
                "transit_shape",
                "shape_id,shape_pt_sequence",
                map_shape,
                synced_at,
                required=False,
            )

    finally:
        try:
            os.remove(zip_path)
        except OSError:
            pass

    ended_at = datetime.now(
        timezone.utc
    )

    duration = (
        ended_at - started_at
    ).total_seconds()

    print("")
    print(
        "Rapid Penang GTFS sync completed."
    )

    print(
        f"Duration: {duration:.1f} seconds"
    )

    print("Results:")

    for name, count in counts.items():
        print(
            f"  {name}: {count:,}"
        )


if __name__ == "__main__":
    run_sync()