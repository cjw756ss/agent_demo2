from __future__ import annotations

from datetime import datetime
from typing import Any, Literal

from pydantic import BaseModel, Field


class PlanStep(BaseModel):
    id: str
    title: str
    objective: str
    role: Literal["research", "reasoning", "coding", "delivery"] = "reasoning"
    tool_hint: str | None = None


class StepResult(BaseModel):
    step_id: str
    title: str
    role: str
    status: Literal["completed", "failed"] = "completed"
    output: str
    tool_used: str | None = None


class Artifact(BaseModel):
    kind: Literal["summary", "markdown", "json", "checklist", "notes"] = "summary"
    title: str
    content: str


class StreamEvent(BaseModel):
    type: str
    message: str
    timestamp: datetime = Field(default_factory=datetime.utcnow)
    data: dict[str, Any] = Field(default_factory=dict)


class RoutingProfile(BaseModel):
    id: str
    label: str
    description: str
    role_models: dict[str, str]


class RunRequest(BaseModel):
    prompt: str = Field(min_length=1)
    context: str | None = None
    routing_profile: str | None = None
    planner_model: str | None = None
    executor_model: str | None = None
    critic_model: str | None = None
    reporter_model: str | None = None


class RunResponse(BaseModel):
    run_id: str
    title: str
    status: str
    selected_models: dict[str, str]
    plan: list[PlanStep]
    step_results: list[StepResult]
    artifacts: list[Artifact]
    final_response: str
    events: list[StreamEvent]


class HealthResponse(BaseModel):
    ok: bool
    status: Literal["ready", "degraded"]
    missing_packages: list[str] = Field(default_factory=list)
    default_model: str = ""


class ModelCatalogResponse(BaseModel):
    default_model: str
    role_models: dict[str, str]
    available_models: list[str]
    aliases: list[dict[str, str]]
    routing_profiles: list[RoutingProfile]
