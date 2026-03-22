# Backend

This backend is the first step of the Manus-style product build.

## What is included

- FastAPI service for health, model catalog, run execution, and SSE streaming
- LangGraph-style agent loop with planner -> executor -> critic -> reporter
- Role-based model selection sourced from `backend/.env`

## Install

```bash
cd backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
uvicorn main:app --reload
```

## Endpoints

- `GET /api/health`
- `GET /api/models`
- `POST /api/runs`
- `POST /api/runs/stream`

## Request example

```json
{
  "prompt": "Design a Manus-style onboarding flow for my AI product.",
  "context": "Target users are developers and product teams."
}
```
