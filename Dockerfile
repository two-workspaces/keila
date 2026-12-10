# Keila on Railway: the official image, pinned, behind a small entrypoint that checks
# the variables, waits for Postgres and shows a notice page instead of crash-looping.
FROM pentacent/keila:0.40.2

COPY --chmod=755 railway-entrypoint.sh /opt/railway/railway-entrypoint.sh
COPY railway-notice.exs /opt/railway/railway-notice.exs

# Uploads (images in campaigns and forms) live here; the template mounts a volume at /data.
ENV USER_CONTENT_DIR=/data/uploads

# Keila's Tz library otherwise downloads the newest IANA data on every boot and
# recompiles it, which peaks above 0.5 GB and got the service OOM-killed on a
# Free-plan-sized cap. The image's bundled tzdata is updated with each upgrade.
ENV DISABLE_TZDATA_UPDATES=true

ENTRYPOINT ["/opt/railway/railway-entrypoint.sh"]
