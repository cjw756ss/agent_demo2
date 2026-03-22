# frontend

Flutter frontend for the Manus-style workbench.

## Included

- Premium task workspace instead of the default counter app
- Backend connection controls for `health`, `models`, and `runs`
- Role-model routing controls for planner, executor, critic, and reporter
- Run overview, plan rendering, execution notes, and artifact cards

## Run

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

The UI expects the FastAPI backend to be running at `http://127.0.0.1:8000` by default.
