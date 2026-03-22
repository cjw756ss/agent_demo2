from __future__ import annotations

import json
from typing import Any

from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import StreamingResponse

from manus_agent.config import get_settings
from manus_agent.dependencies import get_missing_packages
from manus_agent.graph import resolve_selected_models, run_agent, stream_agent
from manus_agent.schemas import HealthResponse, ModelCatalogResponse, RunRequest


app = FastAPI(
    title="Manus Style Backend",
    version="0.1.0",
    description="A LangGraph-style autonomous backend for a Manus-inspired product.",
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


def _sse(event: str, data: dict[str, Any]) -> str:
    return f"event: {event}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n"


@app.get("/api/health", response_model=HealthResponse)
async def health() -> HealthResponse:
    settings = get_settings()
    missing = get_missing_packages()
    return HealthResponse(
        ok=not missing and bool(settings.default_model),
        status="ready" if not missing and settings.default_model else "degraded",
        missing_packages=missing,
        default_model=settings.default_model,
    )


@app.get("/api/models", response_model=ModelCatalogResponse)
async def model_catalog() -> ModelCatalogResponse:
    settings = get_settings()
    return ModelCatalogResponse(
        default_model=settings.default_model,
        role_models=settings.role_models,
        available_models=settings.available_models,
        aliases=[descriptor.model_dump() for descriptor in settings.descriptors],
        routing_profiles=settings.routing_profiles,
    )


@app.post("/api/runs")
async def create_run(request: RunRequest):
    settings = get_settings()
    missing = get_missing_packages()
    if missing:
        raise HTTPException(
            status_code=503,
            detail={
                "message": "Backend dependencies are missing. Install backend/requirements.txt.",
                "missing_packages": missing,
            },
        )

    try:
        return await run_agent(settings, request)
    except RuntimeError as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@app.post("/api/runs/stream")
async def stream_run(request: RunRequest):
    settings = get_settings()
    missing = get_missing_packages()
    if missing:
        raise HTTPException(
            status_code=503,
            detail={
                "message": "Backend dependencies are missing. Install backend/requirements.txt.",
                "missing_packages": missing,
            },
        )

    async def event_generator():
        try:
            yield _sse(
                "run_started",
                {
                    "prompt": request.prompt,
                    "selected_models": resolve_selected_models(settings, request),
                },
            )
            async for update in stream_agent(settings, request):
                yield _sse("graph_update", update)
            yield _sse("done", {"ok": True})
        except RuntimeError as exc:
            yield _sse("error", {"message": str(exc)})

    return StreamingResponse(event_generator(), media_type="text/event-stream")
