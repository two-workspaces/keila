# Keila on Railway: the official image, pinned, behind a small entrypoint that checks
# the variables, waits for Postgres and shows a notice page instead of crash-looping.
FROM pentacent/keila:0.40.2

COPY --chmod=755 railway-entrypoint.sh /opt/railway/railway-entrypoint.sh
COPY railway-notice.exs /opt/railway/railway-notice.exs

# Uploads (images in campaigns and forms) live here; the template mounts a volume at /data.
ENV USER_CONTENT_DIR=/data/uploads

ENTRYPOINT ["/opt/railway/railway-entrypoint.sh"]
