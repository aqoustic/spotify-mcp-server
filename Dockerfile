# Multi-stage build using uv and python:3.12-slim
FROM ghcr.io/astral-sh/uv:0.6.14 AS uv_bin

FROM python:3.12-slim AS builder

WORKDIR /app

ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy

# Install uv binary from uv image
COPY --from=uv_bin /uv /uvx /bin/

# Copy dependencies definitions
COPY pyproject.toml uv.lock ./

# Install dependencies into virtualenv
RUN uv sync --frozen --no-install-project --no-dev

# Final runtime image
FROM python:3.12-slim AS runner

WORKDIR /app

# Ensure Python doesn't buffer stdout/stderr
ENV PYTHONUNBUFFERED=1 \
    PATH="/app/.venv/bin:$PATH" \
    PORT=8001 \
    HOST=0.0.0.0 \
    MCP_TRANSPORT=sse

# Copy installed virtual environment from builder
COPY --from=builder /app/.venv /app/.venv

# Copy application source code
COPY main.py spotify_auth.py get_token.py README.md ./

EXPOSE 8001

CMD ["python", "main.py"]
