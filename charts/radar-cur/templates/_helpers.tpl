{{- define "radar-cur.image" -}}
{{ printf "%s:%s" (required "Set image.repository to the registry image path" .Values.image.repository) (required "Set image.tag to a published build" .Values.image.tag) | quote }}
{{- end -}}

{{- define "radar-cur.pullPolicy" -}}
{{ default (ternary "Always" "IfNotPresent" (eq .Values.image.tag "latest")) .Values.image.pullPolicy }}
{{- end -}}

{{- define "radar-cur.dbEnv" -}}
- {name: PGHOST, value: {{ .host | quote }}}
- {name: PGDATABASE, value: radar_cur}
- {name: PGUSER, value: {{ .user | quote }}}
- name: PGPASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ .database.existingSecret | quote }}
      key: {{ .key | quote }}
{{- end -}}

{{- define "radar-cur.s3Env" -}}
- {name: AWS_REGION, value: {{ .Values.aws.region | quote }}}
- {name: AWS_EC2_METADATA_DISABLED, value: "true"}
- {name: PILOT_REQUIRE_IRSA, value: "1"}
- {name: PILOT_CONFIG, value: /config/feeds.json}
{{- end -}}
