# Helm chart: reloading - digital reloading logbook

[reloading](https://github.com/thomashoell/reloading) is a logbook for reloading ammunition: components and their
lots, loads, case and cartridge batches, velocity series. A Spring Boot application with server-rendered pages.

It needs

- a PostgreSQL database, version 18 or newer (not part of this chart),
- an OpenID Connect provider for the login. The application is made for Keycloak.

## Getting started

```console
$ helm repo add thomashoell https://thomashoell.github.io/helm-charts/
$ helm repo update
$ helm install reloading thomashoell/reloading \
    --set database.host=postgres.db.svc \
    --set database.existingSecret=reloading-db \
    --set oidc.issuerUri=https://keycloak.example.com/realms/example \
    --set oidc.existingSecret=reloading-oidc \
    --set ingress.enabled=true \
    --set 'ingress.hosts[0].host=reloading.example.com' \
    --set 'ingress.hosts[0].paths[0].path=/'
```

The chart is also available as OCI artifact: `oci://ghcr.io/thomashoell/charts/reloading`.

The chart refuses to render without `database.host`, `oidc.issuerUri` and the two secrets (as values or as
existing Secrets).

## Database

The application creates and updates its schema at startup (Liquibase) and loads the master data (manufacturers,
calibers, components). The database user needs to own the database or its schema `public`. Nothing has to be
prepared except an empty database.

`database.existingSecret` points to a Secret with user name and password, by default in the keys `username` and
`password` - the format of the `<cluster>-app` Secret of CloudNativePG.

## Login and roles (Keycloak)

Create a confidential OpenID Connect client (client authentication on, standard flow):

- Valid redirect URI: `https://<host>/login/oauth2/code/keycloak`
- Valid post logout redirect URI: `https://<host>/`
- Client roles: `admin`, `editor`, `viewer`
- Client scope `roles`, mapper `client roles`: switch on **Add to ID token** (or **Add to userinfo**). Keycloak
  only adds client roles to the access token by default; without this everybody is a viewer.

| Role | May |
|---|---|
| `viewer` (also: no role) | read the data of every user |
| `editor` | also create data and change their own |
| `admin` | also change the data of others |

A changed role takes effect with the next login.

## Configuration parameters

| Parameter | Description | Default |
|---|---|---|
| `database.host` | Host name of the PostgreSQL server (>= 18). Required | `""` |
| `database.port` / `database.name` | Port and name of the database | `5432` / `reloading` |
| `database.parameters` | Parameters appended to the JDBC URL, e.g. `sslmode=verify-full` | `""` |
| `database.username` / `database.password` | Credentials, stored in a Secret created by the chart. Prefer `database.existingSecret` | `reloading` / `""` |
| `database.existingSecret` | Existing Secret with user name and password | `""` |
| `database.existingSecretUsernameKey` / `database.existingSecretPasswordKey` | Keys in the existing Secret | `username` / `password` |
| `oidc.issuerUri` | Issuer, e.g. `https://keycloak.example.com/realms/example`. Required | `""` |
| `oidc.clientId` | Client id; its client roles are the roles of the application | `reloading` |
| `oidc.clientSecret` | Client secret, stored in a Secret created by the chart. Prefer `oidc.existingSecret` | `""` |
| `oidc.existingSecret` / `oidc.existingSecretKey` | Existing Secret with the client secret and its key | `""` / `client-secret` |
| `forwardHeaders` | Trust `X-Forwarded-*` of the ingress, needed for the redirect URI of the login | `true` |
| `javaOpts` | JVM options (`JAVA_TOOL_OPTIONS`) | `-XX:MaxRAMPercentage=75` |
| `ingress.enabled` / `.className` / `.annotations` / `.hosts` / `.tls` | Ingress for the application port | disabled |
| `service.type` / `service.port` | Service of the application | `ClusterIP` / `80` |
| `service.managementPort` | Service port for health and metrics (no login) | `8081` |
| `serviceMonitor.enabled` / `.interval` / `.labels` | ServiceMonitor for `/actuator/prometheus` (Prometheus Operator) | `false` |
| `startupProbe.periodSeconds` / `.failureThreshold` | How long the application may take to start | `5` / `60` (5 minutes) |
| `reloader.enabled` | Restart the pod when a referenced Secret changes ([Stakater Reloader](https://github.com/stakater/Reloader)) | `false` |
| `extraEnv` / `extraEnvFrom` | Additional environment variables; any Spring Boot property can be set this way | `[]` |
| `extraVolumes` / `extraVolumeMounts` | Additional volumes, e.g. a CA bundle | `[]` |
| `replicaCount` | Number of replicas. Sessions are kept in memory: more than one needs sticky sessions | `1` |
| `image.repository` / `image.tag` | Image | `ghcr.io/thomashoell/reloading` / chart `appVersion` |
| `serviceAccount.create` / `.name` / `.annotations` | Service account | `true` / generated / `{}` |
| `serviceAccount.automountServiceAccountToken` | Mount the API token into the pod (the application doesn't need it) | `false` |
| `podSecurityContext` / `securityContext` | Non-root user 65532, read-only root filesystem, no capabilities | see `values.yaml` |
| `podAnnotations`, `resources`, `nodeSelector`, `tolerations`, `affinity` | Usual pod settings | empty |

Database password and client secret are passed as environment variables from Secrets. The pod restarts when the
chart's own Secret changes; after changing an existing Secret, restart it with `kubectl rollout restart` or enable
`reloader.enabled`.

## Security

- The application port (8080) requires a login for everything.
- The management port (8081) serves `/actuator/health` and `/actuator/prometheus` **without** login. The Service
  exposes it inside the cluster for the probes and for Prometheus. The Ingress of this chart only routes the
  application port; never route the management port to the outside.
- The container runs as non-root with a read-only root filesystem; `/tmp` is an `emptyDir`.

## Resources

The JVM needs about 300 MiB. A sensible start:

```yaml
resources:
  requests:
    cpu: 100m
    memory: 384Mi
  limits:
    memory: 512Mi
```

Without a CPU limit the first start (schema and master data) takes a few seconds; with a tight limit it can take
a minute or more - raise `startupProbe.failureThreshold` if the pod is restarted while starting.
