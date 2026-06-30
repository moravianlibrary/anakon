import os
import sys
import time
from uptime_kuma_api import UptimeKumaApi, MonitorType

KUMA_URL = os.environ.get("KUMA_URL", "http://uptime-kuma:3001")
KUMA_USERNAME = os.environ.get("KUMA_USERNAME", "admin")
KUMA_PASSWORD = os.environ.get("KUMA_PASSWORD", "")

MONITORS = [
    {
        "type": MonitorType.HTTP,
        "name": "Application",
        "url": "https://app.anakon.cz",
        "interval": 60,
    },
    {
        "type": MonitorType.HTTP,
        "name": "Backend API",
        "url": "https://api.anakon.cz/api/v3",
        "interval": 60,
    },
    {
        "type": MonitorType.HTTP,
        "name": "Kibana",
        "url": "http://kibana:5601",
        "interval": 60,
    },
    {
        "type": MonitorType.PORT,
        "name": "Elasticsearch",
        "hostname": "elasticsearch",
        "port": 9200,
        "interval": 60,
    },
    {
        "type": MonitorType.PORT,
        "name": "PostgreSQL",
        "hostname": "database",
        "port": 5432,
        "interval": 60,
    },
]


def configure(api):
    try:
        api.setup(KUMA_USERNAME, KUMA_PASSWORD)
        print("Admin account created.")
    except Exception as e:
        print(f"Setup skipped (likely already configured): {e}")

    api.login(KUMA_USERNAME, KUMA_PASSWORD)

    existing = {m["name"] for m in api.get_monitors()}

    for m in MONITORS:
        if m["name"] in existing:
            print(f"  skip  {m['name']}")
        else:
            api.add_monitor(**m)
            print(f"  added {m['name']}")


def main():
    if not KUMA_PASSWORD:
        print("KUMA_PASSWORD is not set.", file=sys.stderr)
        sys.exit(1)

    for attempt in range(1, 11):
        try:
            with UptimeKumaApi(KUMA_URL) as api:
                configure(api)
            print("Done.")
            return
        except Exception as e:
            print(f"Attempt {attempt}/10 failed: {e}")
            if attempt < 10:
                time.sleep(5)

    print("Could not connect to Uptime Kuma after 10 attempts.", file=sys.stderr)
    sys.exit(1)


if __name__ == "__main__":
    main()
