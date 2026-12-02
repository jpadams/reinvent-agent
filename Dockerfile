FROM ghcr.io/astral-sh/uv:python3.12-bookworm-slim

WORKDIR /app
# Dependencies first, so they're cached until the pins in planner.py change.
COPY planner.py ./
RUN uv run --no-project planner.py --help >/dev/null 2>&1 || true
COPY reinvent_graph.py reinvent-2026.rl ./
COPY web ./web

ENV HOST=0.0.0.0 PORT=8080 TRUST_PROXY=1
EXPOSE 8080
# OPENAI_API_KEY comes from the platform's secrets, never the image.
CMD ["uv", "run", "--no-project", "planner.py"]
