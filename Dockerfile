# Use a Python image with uv pre-installed
FROM ghcr.io/astral-sh/uv:python3.13-alpine AS uv

# Install the project into `/app`
WORKDIR /app

# Copy from the cache instead of linking since it's a mounted volume
ENV UV_LINK_MODE=copy

# Install the project's dependencies using the lockfile
RUN --mount=type=cache,target=/root/.cache/uv \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    uv sync --frozen --extra wpad --no-install-project --no-dev --no-editable

# Allow injecting the package version at build time so that the image
# reports the correct version even without a .git directory.
# Fork releases are tagged X.Y.Z-multi-user, which PEP 440 spells X.Y.Z+multi.user.
ARG VERSION

COPY . /app
RUN if [ -n "$VERSION" ] && echo "$VERSION" | grep -qE '^[0-9]'; then \
      VERSION=$(echo "$VERSION" | sed 's/-multi-user$/+multi.user/'); \
      sed -i "s/fallback-version = \"[^\"]*\"/fallback-version = \"$VERSION\"/" pyproject.toml; \
    fi
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --frozen --extra wpad --no-dev --no-editable && \
    find /app/.venv -name '__pycache__' -type d -exec rm -rf {} + && \
    find /app/.venv -name '*.pyc' -delete && \
    find /app/.venv -name '*.pyo' -delete && \
    echo "Cleaned up .venv"

# Final stage
FROM python:3.13-alpine

# Create a non-root user 'app'
RUN adduser -D -h /home/app -s /bin/sh app
WORKDIR /app
USER app

COPY --from=uv --chown=app:app /app/.venv /app/.venv

# Place executables in the environment at the front of the path
ENV PATH="/app/.venv/bin:$PATH"

# Disable Python output buffering for proper stdio communication
ENV PYTHONUNBUFFERED=1

# Multi-user mode: server holds no credentials; each client supplies its own
# per request via headers. Example:
#   docker run -p 9000:9000 \
#     -e JIRA_URL=https://your-company.atlassian.net \
#     -e CONFLUENCE_URL=https://your-company.atlassian.net/wiki \
#     -e MCP_ATLASSIAN_MULTI_USER_MODE=true \
#     your-image --transport streamable-http --port 9000
# Clients then send one of:
#   Authorization: Basic <base64(email:api_token)>   (Cloud)
#   Authorization: Bearer <oauth_token> (Cloud OAuth; Cloud ID resolved server-side)
#   Authorization: Token <personal_access_token>     (Server/DC)

ENTRYPOINT ["mcp-atlassian"]
