from __future__ import annotations

import json
import os
from functools import lru_cache
from pathlib import Path

from dotenv import load_dotenv
from pydantic import BaseModel, Field

from manus_agent.schemas import RoutingProfile


ENV_PATH = Path(__file__).resolve().parents[1] / ".env"


class ModelDescriptor(BaseModel):
    key: str
    label: str
    value: str
    source: str


class BackendSettings(BaseModel):
    api_key: str = ""
    base_url: str = ""
    default_model: str = ""
    available_models_raw: str = ""
    aliases: dict[str, str] = Field(default_factory=dict)
    role_models: dict[str, str] = Field(default_factory=dict)
    routing_profiles: list[RoutingProfile] = Field(default_factory=list)

    @property
    def available_models(self) -> list[str]:
        parts = _parse_available_models(self.available_models_raw)
        ordered: list[str] = []
        seen: set[str] = set()
        for model_name in [*parts, *self.aliases.values()]:
            if model_name and model_name not in seen:
                seen.add(model_name)
                ordered.append(model_name)
        return ordered

    @property
    def descriptors(self) -> list[ModelDescriptor]:
        return [
            ModelDescriptor(
                key=key,
                label=key.removeprefix("MODEL_").replace("_", " ").title(),
                value=value,
                source="env",
            )
            for key, value in sorted(self.aliases.items())
        ]


def _load_env() -> None:
    if ENV_PATH.exists():
        load_dotenv(ENV_PATH, override=False)


def _parse_available_models(raw_value: str) -> list[str]:
    cleaned = raw_value.strip()
    if not cleaned:
        return []

    if cleaned.startswith("["):
        try:
            parsed = json.loads(cleaned)
            if isinstance(parsed, list):
                return [str(item).strip() for item in parsed if str(item).strip()]
        except json.JSONDecodeError:
            pass

    normalized = cleaned.replace(";", ",").replace("\n", ",")
    return [item.strip() for item in normalized.split(",") if item.strip()]


def _model_picker(aliases: dict[str, str], default_model: str):
    def first(*keys: str) -> str:
        for key in keys:
            value = aliases.get(key)
            if value:
                return value
        return default_model

    return first


def _pick_role_model(aliases: dict[str, str], default_model: str) -> dict[str, str]:
    first = _model_picker(aliases, default_model)
    return {
        "planner": first("MODEL_QWEN_3_MAX", "MODEL_GLM_47", "MODEL_KIMI_K25"),
        "executor": first(
            "MODEL_QWEN_3_CODER_PLUS",
            "MODEL_QWEN_3_CODER_NEXT",
            "MODEL_QWEN_35_PLUS",
        ),
        "critic": first("MODEL_GLM_47", "MODEL_MINIMAX_M25", "MODEL_QWEN_35_PLUS"),
        "reporter": first("MODEL_KIMI_K25", "MODEL_MINIMAX_M25", "MODEL_QWEN_35_PLUS"),
    }


def _build_routing_profiles(
    aliases: dict[str, str],
    default_model: str,
    role_models: dict[str, str],
) -> list[RoutingProfile]:
    first = _model_picker(aliases, default_model)

    return [
        RoutingProfile(
            id="balanced",
            label="Balanced",
            description="A premium default mix for planning, execution, critique, and delivery.",
            role_models=role_models,
        ),
        RoutingProfile(
            id="builder",
            label="Builder",
            description="Biases the run toward shipping and implementation-heavy execution.",
            role_models={
                "planner": first("MODEL_QWEN_35_PLUS", "MODEL_QWEN_3_MAX"),
                "executor": first(
                    "MODEL_QWEN_3_CODER_PLUS",
                    "MODEL_QWEN_3_CODER_NEXT",
                    "MODEL_QWEN_35_PLUS",
                ),
                "critic": first("MODEL_GLM_5", "MODEL_MINIMAX_M25", "MODEL_GLM_47"),
                "reporter": first("MODEL_QWEN_35_PLUS", "MODEL_KIMI_K25"),
            },
        ),
        RoutingProfile(
            id="strategist",
            label="Strategist",
            description="Stronger planning and delivery for product thinking, research, and polished output.",
            role_models={
                "planner": first("MODEL_QWEN_3_MAX", "MODEL_GLM_47", "MODEL_KIMI_K25"),
                "executor": first("MODEL_GLM_47", "MODEL_QWEN_35_PLUS"),
                "critic": first("MODEL_GLM_47", "MODEL_GLM_5", "MODEL_MINIMAX_M25"),
                "reporter": first("MODEL_KIMI_K25", "MODEL_MINIMAX_M25"),
            },
        ),
    ]


@lru_cache(maxsize=1)
def get_settings() -> BackendSettings:
    _load_env()

    aliases = {
        key: value
        for key, value in os.environ.items()
        if key.startswith("MODEL_") and value.strip()
    }
    default_model = os.getenv("DASHSCOPE_MODEL", "").strip()
    role_models = _pick_role_model(aliases, default_model)

    return BackendSettings(
        api_key=os.getenv("DASHSCOPE_API_KEY", "").strip(),
        base_url=os.getenv("DASHSCOPE_BASE_URL", "").strip(),
        default_model=default_model,
        available_models_raw=os.getenv("AVAILABLE_MODELS", "").strip(),
        aliases=aliases,
        role_models=role_models,
        routing_profiles=_build_routing_profiles(aliases, default_model, role_models),
    )
