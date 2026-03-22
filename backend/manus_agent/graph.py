from __future__ import annotations

import json
from datetime import datetime
from typing import Any, Literal, TypedDict
from uuid import uuid4

from pydantic import BaseModel, Field

from manus_agent.config import BackendSettings
from manus_agent.llm import create_chat_model
from manus_agent.schemas import Artifact, PlanStep, RunRequest, RunResponse, StepResult


class GraphPlanStep(BaseModel):
    id: str
    title: str
    objective: str
    role: Literal["research", "reasoning", "coding", "delivery"] = "reasoning"
    tool_hint: str | None = None


class GraphPlan(BaseModel):
    title: str = "New Manus Run"
    steps: list[GraphPlanStep] = Field(default_factory=list)


class GraphExecution(BaseModel):
    summary: str
    output: str
    tool_used: str | None = None


class GraphFinalReport(BaseModel):
    final_response: str
    artifacts: list[Artifact] = Field(default_factory=list)


class ManusGraphState(TypedDict, total=False):
    run_id: str
    prompt: str
    context: str
    title: str
    selected_models: dict[str, str]
    plan: list[dict[str, Any]]
    step_results: list[dict[str, Any]]
    artifacts: list[dict[str, Any]]
    events: list[dict[str, Any]]
    status: str
    current_step_index: int
    final_response: str
    last_step_result: dict[str, Any]
    completed_all_steps: bool


def _now() -> str:
    return datetime.utcnow().isoformat(timespec="seconds") + "Z"


def _event(
    *,
    event_type: str,
    message: str,
    data: dict[str, Any] | None = None,
) -> dict[str, Any]:
    return {
        "type": event_type,
        "message": message,
        "timestamp": _now(),
        "data": data or {},
    }


def resolve_selected_models(
    settings: BackendSettings,
    request: RunRequest,
) -> dict[str, str]:
    base = settings.role_models
    if request.routing_profile:
        for profile in settings.routing_profiles:
            if profile.id == request.routing_profile:
                base = profile.role_models
                break

    return {
        "planner": request.planner_model or base["planner"],
        "executor": request.executor_model or base["executor"],
        "critic": request.critic_model or base["critic"],
        "reporter": request.reporter_model or base["reporter"],
    }


def _planner_prompt(prompt: str, context: str) -> str:
    return f"""
You are the planning brain of a Manus-style autonomous assistant.
Break the user request into 3 to 5 concrete steps.
Each step must have:
- id: short kebab-case
- title
- objective
- role: one of research, reasoning, coding, delivery
- tool_hint: optional short string

Return a compact plan for this request.

User request:
{prompt}

Additional context:
{context or "None"}
""".strip()


def _executor_prompt(
    *,
    prompt: str,
    context: str,
    step: dict[str, Any],
    previous_results: list[dict[str, Any]],
) -> str:
    prior = json.dumps(previous_results, ensure_ascii=True, indent=2)
    step_json = json.dumps(step, ensure_ascii=True, indent=2)
    return f"""
You are executing one step of a Manus-style agent run.
Work carefully, stay concrete, and produce a result that helps the next step.
If the step implies a tool, mention it in tool_used, but do not invent external results.

Overall task:
{prompt}

Additional context:
{context or "None"}

Current step:
{step_json}

Previous step results:
{prior}
""".strip()


def _reporter_prompt(
    *,
    prompt: str,
    context: str,
    plan: list[dict[str, Any]],
    step_results: list[dict[str, Any]],
) -> str:
    plan_json = json.dumps(plan, ensure_ascii=True, indent=2)
    steps_json = json.dumps(step_results, ensure_ascii=True, indent=2)
    return f"""
You are the final delivery layer of a Manus-style agent.
Turn the run into a polished final answer for the user.
Also create 1 to 3 artifacts that the frontend can render as cards.

Task:
{prompt}

Additional context:
{context or "None"}

Plan:
{plan_json}

Step results:
{steps_json}
""".strip()


def _bootstrap_node(state: ManusGraphState) -> ManusGraphState:
    run_id = state.get("run_id") or f"run_{uuid4().hex[:10]}"
    prompt = state["prompt"]
    title = prompt.strip().splitlines()[0][:72] or "New Manus Run"

    return {
        "run_id": run_id,
        "title": title,
        "status": "planning",
        "events": state.get("events", [])
        + [
            _event(
                event_type="run_initialized",
                message="Run initialized.",
                data={"run_id": run_id, "title": title},
            )
        ],
    }


def _planner_node_factory(settings: BackendSettings):
    def planner_node(state: ManusGraphState) -> ManusGraphState:
        model_name = state["selected_models"]["planner"]
        planner = create_chat_model(settings, model_name, temperature=0.1)
        structured = planner.with_structured_output(GraphPlan)
        plan = structured.invoke(
            _planner_prompt(state["prompt"], state.get("context", ""))
        )

        steps = plan.steps or [
            GraphPlanStep(
                id="understand-task",
                title="Understand the task",
                objective="Clarify the scope and desired output.",
                role="reasoning",
            ),
            GraphPlanStep(
                id="produce-delivery",
                title="Produce the delivery",
                objective="Generate the best possible response for the user.",
                role="delivery",
            ),
        ]

        serialized_steps = [PlanStep.model_validate(step).model_dump() for step in steps]
        return {
            "title": plan.title or state["title"],
            "plan": serialized_steps,
            "status": "executing",
            "current_step_index": 0,
            "events": state.get("events", [])
            + [
                _event(
                    event_type="plan_created",
                    message="Execution plan created.",
                    data={"steps": serialized_steps, "planner_model": model_name},
                )
            ],
        }

    return planner_node


def _executor_node_factory(settings: BackendSettings):
    def executor_node(state: ManusGraphState) -> ManusGraphState:
        current_index = state.get("current_step_index", 0)
        step = state["plan"][current_index]
        model_name = state["selected_models"]["executor"]
        executor = create_chat_model(settings, model_name, temperature=0.2)
        structured = executor.with_structured_output(GraphExecution)
        result = structured.invoke(
            _executor_prompt(
                prompt=state["prompt"],
                context=state.get("context", ""),
                step=step,
                previous_results=state.get("step_results", []),
            )
        )

        step_result = StepResult(
            step_id=step["id"],
            title=step["title"],
            role=step["role"],
            output=result.output,
            tool_used=result.tool_used,
        ).model_dump()

        return {
            "last_step_result": step_result,
            "events": state.get("events", [])
            + [
                _event(
                    event_type="step_completed",
                    message=f"Completed step: {step['title']}.",
                    data={
                        "step": step,
                        "summary": result.summary,
                        "executor_model": model_name,
                    },
                )
            ],
        }

    return executor_node


def _critic_node_factory(settings: BackendSettings):
    def critic_node(state: ManusGraphState) -> ManusGraphState:
        latest = state["last_step_result"]
        step_results = [*state.get("step_results", []), latest]
        next_index = state.get("current_step_index", 0) + 1
        completed_all_steps = next_index >= len(state["plan"])

        return {
            "step_results": step_results,
            "current_step_index": next_index,
            "completed_all_steps": completed_all_steps,
            "status": "reporting" if completed_all_steps else "executing",
            "events": state.get("events", [])
            + [
                _event(
                    event_type="progress_updated",
                    message="Run progress updated.",
                    data={
                        "completed_steps": len(step_results),
                        "total_steps": len(state["plan"]),
                        "critic_model": state["selected_models"]["critic"],
                    },
                )
            ],
        }

    return critic_node


def _reporter_node_factory(settings: BackendSettings):
    def reporter_node(state: ManusGraphState) -> ManusGraphState:
        model_name = state["selected_models"]["reporter"]
        reporter = create_chat_model(settings, model_name, temperature=0.2)
        structured = reporter.with_structured_output(GraphFinalReport)
        report = structured.invoke(
            _reporter_prompt(
                prompt=state["prompt"],
                context=state.get("context", ""),
                plan=state["plan"],
                step_results=state.get("step_results", []),
            )
        )

        artifacts = report.artifacts or [
            Artifact(
                kind="summary",
                title="Run Summary",
                content=report.final_response,
            )
        ]
        serialized_artifacts = [
            Artifact.model_validate(item).model_dump() for item in artifacts
        ]

        return {
            "artifacts": serialized_artifacts,
            "final_response": report.final_response,
            "status": "completed",
            "events": state.get("events", [])
            + [
                _event(
                    event_type="run_completed",
                    message="Run completed.",
                    data={
                        "artifact_count": len(serialized_artifacts),
                        "reporter_model": model_name,
                    },
                )
            ],
        }

    return reporter_node


def _should_continue(state: ManusGraphState) -> str:
    return "reporter" if state.get("completed_all_steps") else "executor"


def build_graph(settings: BackendSettings) -> Any:
    try:
        from langgraph.checkpoint.memory import MemorySaver
        from langgraph.graph import END, START, StateGraph
    except ModuleNotFoundError as exc:
        raise RuntimeError(
            "Missing LangGraph dependencies. Install backend/requirements.txt first."
        ) from exc

    workflow = StateGraph(ManusGraphState)
    workflow.add_node("bootstrap", _bootstrap_node)
    workflow.add_node("planner", _planner_node_factory(settings))
    workflow.add_node("executor", _executor_node_factory(settings))
    workflow.add_node("critic", _critic_node_factory(settings))
    workflow.add_node("reporter", _reporter_node_factory(settings))

    workflow.add_edge(START, "bootstrap")
    workflow.add_edge("bootstrap", "planner")
    workflow.add_edge("planner", "executor")
    workflow.add_edge("executor", "critic")
    workflow.add_conditional_edges(
        "critic",
        _should_continue,
        {
            "executor": "executor",
            "reporter": "reporter",
        },
    )
    workflow.add_edge("reporter", END)

    return workflow.compile(checkpointer=MemorySaver())


async def run_agent(settings: BackendSettings, request: RunRequest) -> RunResponse:
    graph = build_graph(settings)
    initial_state: ManusGraphState = {
        "prompt": request.prompt,
        "context": request.context or "",
        "selected_models": resolve_selected_models(settings, request),
        "plan": [],
        "step_results": [],
        "artifacts": [],
        "events": [],
        "status": "queued",
        "current_step_index": 0,
        "final_response": "",
    }

    config = {"configurable": {"thread_id": f"thread_{uuid4().hex[:8]}"}}
    final_state = await graph.ainvoke(initial_state, config=config)

    return RunResponse(
        run_id=final_state["run_id"],
        title=final_state["title"],
        status=final_state["status"],
        selected_models=final_state["selected_models"],
        plan=[PlanStep.model_validate(item) for item in final_state.get("plan", [])],
        step_results=[
            StepResult.model_validate(item) for item in final_state.get("step_results", [])
        ],
        artifacts=[Artifact.model_validate(item) for item in final_state.get("artifacts", [])],
        final_response=final_state.get("final_response", ""),
        events=final_state.get("events", []),
    )


async def stream_agent(settings: BackendSettings, request: RunRequest):
    graph = build_graph(settings)
    initial_state: ManusGraphState = {
        "prompt": request.prompt,
        "context": request.context or "",
        "selected_models": resolve_selected_models(settings, request),
        "plan": [],
        "step_results": [],
        "artifacts": [],
        "events": [],
        "status": "queued",
        "current_step_index": 0,
        "final_response": "",
    }
    config = {"configurable": {"thread_id": f"thread_{uuid4().hex[:8]}"}}

    async for chunk in graph.astream(initial_state, config=config, stream_mode="updates"):
        yield chunk
