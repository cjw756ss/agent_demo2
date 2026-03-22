from __future__ import annotations

from typing import Any

from manus_agent.config import BackendSettings


def create_chat_model(
    settings: BackendSettings,
    model_name: str,
    *,
    temperature: float = 0.2,
) -> Any:
    try:
        from langchain_openai import ChatOpenAI
    except ModuleNotFoundError as exc:
        raise RuntimeError(
            "Missing langchain_openai. Install backend/requirements.txt first."
        ) from exc

    if not settings.api_key:
        raise RuntimeError("Missing DASHSCOPE_API_KEY in backend/.env.")
    if not settings.base_url:
        raise RuntimeError("Missing DASHSCOPE_BASE_URL in backend/.env.")
    if not model_name:
        raise RuntimeError("No model configured for this agent role.")

    return ChatOpenAI(
        api_key=settings.api_key,
        base_url=settings.base_url,
        model=model_name,
        temperature=temperature,
    )

