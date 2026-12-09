FROM python:3.12-slim AS build
COPY requirements.txt /tmp/
RUN pip wheel --wheel-dir=/wheels -r /tmp/requirements.txt
FROM python:3.12-slim
COPY --from=build /wheels /wheels
RUN pip install --no-cache-dir --no-index --find-links=/wheels fastapi uvicorn psycopg[binary] prometheus-client && rm -rf /wheels
ARG SERVICE
WORKDIR /app
COPY common/runtime.py ${SERVICE}/main.py ./
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
USER 10001:10001
EXPOSE 8080
CMD ["uvicorn","main:app","--host","0.0.0.0","--port","8080"]
