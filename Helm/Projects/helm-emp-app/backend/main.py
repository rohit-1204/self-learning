from fastapi import FastAPI

app = FastAPI()

@app.get("/")
def home():
    return {"message": "Backend is running"}

@app.get("/api/employees")
def employees():
    return [
        {"id": 1, "name": "Rohit"},
        {"id": 2, "name": "Amit"},
        {"id": 3, "name": "Priya"}
    ]