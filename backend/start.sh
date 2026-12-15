#!/bin/sh
# Optional one-time demo data (idempotent). Render free tier has no shell access.
if [ "$SEED_DEMO" = "true" ]; then
  python seed.py || echo "Seeding failed (continuing)"
fi
exec gunicorn run:app --bind 0.0.0.0:${PORT:-5000} --workers 1 --threads 4 --timeout 120
