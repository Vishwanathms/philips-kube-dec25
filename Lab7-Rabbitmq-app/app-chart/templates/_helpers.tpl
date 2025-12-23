{{/*
Expand the name of the chart.
*/}}
{{- define "python-rabbitmq-app.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "python-rabbitmq-app.fullname" -}}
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
{{- define "python-rabbitmq-app.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "python-rabbitmq-app.labels" -}}
helm.sh/chart: {{ include "python-rabbitmq-app.chart" . }}
{{ include "python-rabbitmq-app.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "python-rabbitmq-app.selectorLabels" -}}
app.kubernetes.io/name: {{ include "python-rabbitmq-app.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
API Selector labels
*/}}
{{- define "python-rabbitmq-app.apiSelectorLabels" -}}
{{ include "python-rabbitmq-app.selectorLabels" . }}
app.kubernetes.io/component: api
{{- end }}

{{/*
Consumer Selector labels
*/}}
{{- define "python-rabbitmq-app.consumerSelectorLabels" -}}
{{ include "python-rabbitmq-app.selectorLabels" . }}
app.kubernetes.io/component: consumer
{{- end }}
