{{/*
Expand the name of the chart.
*/}}
{{- define "reloading.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
We truncate at 63 chars because some Kubernetes name fields are limited to this (by the DNS naming spec).
If release name contains chart name it will be used as a full name.
*/}}
{{- define "reloading.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "reloading.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "reloading.labels" -}}
helm.sh/chart: {{ include "reloading.chart" . }}
{{ include "reloading.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "reloading.selectorLabels" -}}
app.kubernetes.io/name: {{ include "reloading.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Create the name of the service account to use
*/}}
{{- define "reloading.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
{{- default (include "reloading.fullname" .) .Values.serviceAccount.name }}
{{- else }}
{{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/*
JDBC URL of the database
*/}}
{{- define "reloading.jdbcUrl" -}}
{{- $host := required "database.host is required: the host name of the PostgreSQL server" .Values.database.host -}}
{{- printf "jdbc:postgresql://%s:%v/%s" $host .Values.database.port .Values.database.name -}}
{{- with .Values.database.parameters }}?{{ . }}{{- end }}
{{- end }}

{{/*
Whether the chart creates a Secret: for the database password and/or the client secret given as values
*/}}
{{- define "reloading.createSecret" -}}
{{- if or (not .Values.database.existingSecret) (not .Values.oidc.existingSecret) }}true{{- end }}
{{- end }}
