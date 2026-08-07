# Aes sample web

Demo ASP.NET 8 app used as the **Aes demo workload**. Deploy with [`deploy/k8s`](../../deploy/k8s) or the `demo` Compose profile under [`examples/local`](../../examples/local).

Set `OTEL_EXPORTER_OTLP_ENDPOINT` to the Aes collector (NLB or `http://aes-collector:4318` locally) so traces land in the same OpenSearch-backed UI as the rest of Aes.

```bash
docker build -t aes-sample-web .
docker run --rm -p 8080:8080 \
  -e OTEL_EXPORTER_OTLP_ENDPOINT=http://host.docker.internal:4318 \
  -e OTEL_SERVICE_NAME=aes-sample-web \
  aes-sample-web
```
