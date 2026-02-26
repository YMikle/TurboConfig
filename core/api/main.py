from fastapi import FastAPI
from core.logic.health import health_check

app = FastAPI(title="TurboConfig Core")

@app.get("/health")
def health():
    return health_check()