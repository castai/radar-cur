# Radar CUR for Amazon EKS

> The default image is pending publication. Set `image.repository` to an accessible build before installing.

## Customer-hosted EKS deployment

Install the [Helm chart](charts/radar-cur/) in an EKS cluster managed by your team. It runs a PostgreSQL snapshot database, an internal reconciliation portal and a collector every 15 minutes. The bundled database and the collector cache each need a persistent volume. To reuse a database that already contains AWS, Azure, or GCP reports, set `database.host` and reference its existing writer and reader credentials. The chart then provisions only the collector cache. Helm uses the cluster default StorageClass when one exists. Set `database.storageClassName` or `collector.storageClassName` to choose another class. You can also supply separate pre-created, writable PVCs in the release namespace through `database.existingClaim` and `collector.existingClaim`. The chart has no EKS storage driver or StorageClass dependency.

1. Copy `examples/values.yaml` to `pilot-values.yaml`. The default image is `us-docker.pkg.dev/demos-321800/radar-cur-public/radar-cur:latest`. Set `image.repository` and `image.tag` to use a mirror or pin a build. For a private registry, configure `imagePullSecrets`.
2. Create an hourly CUR 2.0 Parquet export with resource IDs and EKS split cost allocation enabled. Include both the parent rows and split allocation fields. Provide each export's S3 bucket, prefix and name using `aws.feeds` in a copy of [the pilot values](examples/values.yaml). Give each feed a unique ID. Use one export per usage account and billing month.
3. Create a customer IAM role trusted by the EKS cluster's OIDC provider. Limit its trust conditions to `aud=sts.amazonaws.com` and `sub=system:serviceaccount:<namespace>:<release>-collector`. Enter the role ARN in `aws.roleArn`. Give it `s3:ListBucket` scoped by `s3:prefix` to the configured export's metadata paths and `s3:GetObject` scoped to its metadata and data paths. If the bucket uses SSE-KMS, grant the role decrypt rights on the export key. For cross-account buckets, apply the matching bucket and KMS policies.
4. Create the namespace and provision the existing Secrets referenced by `cast.existingSecret` and `database.existingSecret`. Configure the Cast API region and organization and reference the Secret key with `cast.key`. Use a key scoped to the EKS clusters and read-only Radar reports you want included. Supply distinct database passwords for the collector and portal. Use the keys `CAST_API_KEY` in `radar-cur-cast` and `PGPASSWORD` and `GRAFANA_DB_PASSWORD` in `radar-cur-db`. Keep Secret values in your secrets manager.
5. Install and test using your values file.

```sh
helm upgrade --install radar-cur charts/radar-cur -n radar-cur -f pilot-values.yaml
kubectl -n radar-cur rollout status statefulset/radar-cur-db  # Bundled database
helm test radar-cur -n radar-cur --logs
kubectl -n radar-cur create job --from=cronjob/radar-cur-collector radar-cur-initial
kubectl -n radar-cur logs job/radar-cur-initial
kubectl -n radar-cur port-forward deploy/radar-cur-portal 13037:3037
```

Open [the portal](http://127.0.0.1:13037/). The S3 test uses the collector's own identity and runs the same preflight. It checks List and, where a delivery exists, reads its manifest and every listed partition's first byte. For a fresh export, run the test again after AWS delivers the first files to verify GetObject and KMS access. An access failure stops the collector cycle with a nonzero exit and appears in the portal. The portal retains the last successful data.

The collector discovers every EKS cluster the key can see and keeps historical entries when either feed stops. If the cluster ARN is absent from Cast discovery, supply it in `aws.clusterArns`, keyed by Cast cluster UUID. The collector attributes costs from full EKS ARNs, known instance IDs, matching split allocation evidence and account-and-region-qualified cluster tags. The billing ledger shows cluster, general cloud and unresolved charges. Radar compute and CUR effective compute appear side by side, with CUR coverage and the observed number of billed instances. The Helm deployment serves the shared portal with Overview, Workloads, Workload Drill-down, Infrastructure, and Deliveries. Source health and billing attribution are added on Overview and Infrastructure. Workload and pod reports use AWS split allocation, including AWS workload tags when present. Idle is shown separately. Compare workload costs only when the split allocation ties back to the EC2 parent charges. For hourly cluster totals, the portal shows hours with both sources and flags incomplete CUR instance-hours. Verify the Radar fleet independently before treating an observed difference as a reconciliation gap. Normal CUR lag leaves newer Radar hours visible, and over 48 hours of missing CUR coverage is critical while Radar is still reporting.
