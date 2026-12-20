FROM python:3.13-slim
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY fixture.py .
USER 65532:65532
EXPOSE 8080
CMD ["uvicorn", "fixture:from_env", "--factory", "--host", "0.0.0.0", "--port", "8080", "--no-access-log"]
