from __future__ import annotations

import importlib
from typing import Iterable


REQUIRED_PACKAGES = (
    "fastapi",
    "uvicorn",
    "langgraph",
    "langchain",
    "langchain_openai",
)


def get_missing_packages(packages: Iterable[str] = REQUIRED_PACKAGES) -> list[str]:
    missing: list[str] = []
    for package in packages:
        try:
            importlib.import_module(package)
        except ModuleNotFoundError:
            missing.append(package)
    return missing

