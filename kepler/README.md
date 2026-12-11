# Kepler — Kubernetes Power Monitoring

Kepler (Kubernetes-based Efficiency Pods for Energy-aware Resource Management)
exposes power/energy metrics for Kubernetes workloads via Prometheus.

## Relevance to GitProfile

⚠️ **Not directly applicable** — GitProfile runs on Docker Compose locally,
not Kubernetes. Kepler is only relevant if you deploy GitProfile to Kubernetes.

## When to Use

If you migrate the ECS/Terraform deployment to Kubernetes (EKS, AKS, GKE),
deploy this DaemonSet to monitor power consumption of GitProfile workloads.

## Deploy

```bash
kubectl apply -f kepler-daemonset.yaml
```

## Metrics

Kepler exposes metrics on port 9420 for Prometheus scraping:
- `kepler_container_package_joules_total`
- `kepler_node_package_joules_total`
- `kepler_process_cpu_energy_per_package_joules`

## Integration with GitProfile

Add Kepler metrics to your Prometheus + Grafana stack to correlate power
usage with ECS task count, request rate, and database load.
