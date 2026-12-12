FROM python:3.14-slim
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
COPY app app
COPY tests tests
RUN python -m unittest && rm -r tests
USER 10001
EXPOSE 8080
CMD ["python", "-m", "app"]
