# Monitoring Guide

This guide covers the ai-net observability stack: Prometheus metrics collection, AlertManager routing, and Grafana dashboards.

## Stack Overview

| Component    | Port | Purpose                                          |
| ------------ | ---- | ------------------------------------------------ |
| Prometheus   | 9090 | Metrics collection and alert rule evaluation     |
| AlertManager | 9093 | Alert routing, grouping, and Slack notifications |
| Grafana      | 3001 | Dashboards and visualization                     |

Start the full monitoring stack:

```bash
docker compose --profile monitoring up -d
```

## Alert Configuration

Alerts are routed to the `#ai-net-alerts` Slack channel. Set the webhook URL before starting:

```bash
export SLACK_WEBHOOK_URL=https://hooks.slack.com/services/YOUR/WEBHOOK/URL
docker compose --profile monitoring up -d
```

### SLO Alerts

| Alert                       | Condition            | Severity | Window |
| --------------------------- | -------------------- | -------- | ------ |
| `SLOHttpErrorRateBreach`    | HTTP 5xx rate > 1%   | Warning  | 5 min  |
| `SLOHttpErrorRateCritical`  | HTTP 5xx rate > 5%   | Critical | 2 min  |
| `SLOLatencyP99Breach`       | p99 latency > 500 ms | Warning  | 5 min  |
| `SLOLatencyP99Critical`     | p99 latency > 2 s    | Critical | 2 min  |
| `SLOTaskQueueDepthBreach`   | Queue depth > 100    | Warning  | 5 min  |
| `SLOTaskQueueDepthCritical` | Queue depth > 500    | Critical | 2 min  |

---

## Runbooks

### Runbook: SLO HTTP Error Rate {#runbook-slo-http-error-rate}

**Alert:** `SLOHttpErrorRateBreach` / `SLOHttpErrorRateCritical`

**Symptom:** More than 1% (warning) or 5% (critical) of HTTP requests return 5xx responses over a 5-minute window.

**Diagnosis:**

```bash
# Check backend logs for error patterns
docker compose logs backend --since 10m | grep -E '"status":(5[0-9]{2})'

# Check error rate in Prometheus
# http://localhost:9090/graph?g0.expr=sum(rate(http_requests_total%7Bstatus%3D~%225..%22%7D%5B5m%5D))%2Fsum(rate(http_requests_total%5B5m%5D))
```

**Fix:**

1. Check for database connectivity issues: `docker compose exec backend curl -s http://localhost:3000/health`
2. Check Redis connectivity: `docker compose exec redis redis-cli ping`
3. Review recent deployments for regressions.
4. If Venice AI is down, the circuit breaker should engage — verify with `docker compose logs backend | grep circuit`.

**Prevention:** Ensure error budget burn rate alerts are acknowledged within the SLA window.

---

### Runbook: SLO p99 Latency {#runbook-slo-p99-latency}

**Alert:** `SLOLatencyP99Breach` / `SLOLatencyP99Critical`

**Symptom:** 99th percentile HTTP request latency exceeds 500 ms (warning) or 2 s (critical) for 5 minutes.

**Diagnosis:**

```bash
# Check slow endpoints
docker compose logs backend --since 10m | grep -E '"duration":[0-9]{4,}'

# Check database query performance
docker compose exec backend sqlite3 /workspace/backend/data/ai-net.db \
  ".timer on" ".tables"
```

**Fix:**

1. Check for Venice AI latency spikes (external dependency).
2. Verify Redis cache hit rate: `docker compose exec redis redis-cli INFO stats | grep keyspace_hits`
3. Check for N+1 query patterns in recent code changes.
4. Consider scaling backend replicas if CPU-bound.

**Prevention:** Add query time indexes; cache agent registry responses in Redis.

---

### Runbook: SLO Task Queue Depth {#runbook-slo-task-queue-depth}

**Alert:** `SLOTaskQueueDepthBreach` / `SLOTaskQueueDepthCritical`

**Symptom:** Task queue has more than 100 (warning) or 500 (critical) pending tasks for 5+ minutes.

**Diagnosis:**

```bash
# Check queue depth
curl -s http://localhost:3000/metrics | grep ainet_queue_pending

# Check for stuck tasks
docker compose logs backend --since 30m | grep -E 'task.*(stuck|timeout|error)'
```

**Fix:**

1. Identify stuck tasks and drain the queue: `GET /api/admin/tasks?status=pending&limit=100`
2. Check Venice AI quota limits and rate limiting.
3. Restart the coordinator if it has deadlocked: `docker compose restart backend`
4. For critical queue depth: consider pausing new task submissions.

**Prevention:** Implement dead-letter queue for tasks that exceed the max retry count.

---

## Dashboard Links

- **ai-net Observability:** http://localhost:3001/d/ai-net/ai-net-observability
- **Prometheus targets:** http://localhost:9090/targets
- **AlertManager status:** http://localhost:9093/#/alerts

## Silence an alert

```bash
# Via AlertManager API
curl -X POST http://localhost:9093/api/v2/silences \
  -H "Content-Type: application/json" \
  -d '{
    "matchers": [{"name": "alertname", "value": "SLOHttpErrorRateBreach", "isRegex": false}],
    "startsAt": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'",
    "endsAt": "'$(date -u -d '+2 hours' +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -v+2H +%Y-%m-%dT%H:%M:%SZ)'",
    "createdBy": "operator",
    "comment": "Planned maintenance"
  }'
```
