# Day 6 — ConfigMaps

> Theory: [README.md](README.md#day-6--configmaps)

## 🟢 G1 — Create a ConfigMap two ways
Create a ConfigMap `app-config` with literals `APP_ENV=prod` and `LOG_LEVEL=info`. Separately, create `file-config` from a file `settings.conf` containing `timeout=30`.

**Verify:** `k -n w2a get cm app-config -o yaml` shows both keys; `k -n w2a describe cm file-config` shows `settings.conf` with `timeout=30`.

## 🟢 G2 — From literals
Create ConfigMap `cm-lit` with `LOG_LEVEL=debug` and `RETRIES=3`.

**Verify:** data shows both keys.

## 🟢 G3 — From a file
Create a file `app.properties` (`color=blue`), then a ConfigMap `cm-file` from it.

**Verify:** the key is the filename (`app.properties`) and the value is the file's content.

## 🟢 G4 — From an env-file
Create `vars.env` with two `KEY=VALUE` lines, then ConfigMap `cm-env` where **each line becomes a key**.

**Verify:** two separate keys `A` and `B` (contrast with `--from-file`, which makes the *file* the key).

## 🟢 K1 — ConfigMap key from a file
Namespace `cm6`. Create file `app.conf` containing `mode=fast`. Create ConfigMap `special-cm` with one command so that the file's content is stored under the key `special.conf` (the key must not be named after the file), alongside an extra entry `tier=gold`. Show the list of keys and the value of `special.conf`.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 Y1 — App settings arrive as env vars, singly and in bulk
Create a pod `cm-env` (image `busybox`, command `env && sleep 3600`) that gets `APP_ENV` from `app-config` as a single env var named `ENVIRONMENT`, **and** also imports *all* keys of `app-config` via `envFrom`.

**Verify:** `k -n w2a logs cm-env | grep -E 'ENVIRONMENT|APP_ENV|LOG_LEVEL'` → `ENVIRONMENT=prod`, `APP_ENV=prod`, `LOG_LEVEL=info`.

## 🟡 Y2 — Every config key shows up as a file
Create Pod `mountcm` (`busybox`, `sleep 3600`) mounting `cm-lit` at `/etc/config`. Each key becomes a file.

**Verify:** `k -n w2a exec mountcm -- ls /etc/config` → `LOG_LEVEL  RETRIES`; `... cat /etc/config/RETRIES` → `3`.

## 🟡 Y3 — One config value appears at an exact file path
Mount **only** the `LOG_LEVEL` key of `cm-lit` to the exact file `/etc/app/level`.

**Verify:** `k -n w2a exec <pod> -- cat /etc/app/level` → `debug`; no other keys present.

## 🟡 Y4 — One renamed setting plus a whole set, all as env
Create Pod `cmenv` exposing `cm-lit`'s `LOG_LEVEL` as env `LEVEL`, **and** importing all of `cm-env` via `envFrom`.

**Verify:** `k -n w2a exec cmenv -- sh -c 'echo $LEVEL $A $B'` → `debug 1 2`.

## 🟡 Y5 — Running pods pick up a changed setting
A Deployment `web` reads config from `cm-lit`. Change `LOG_LEVEL` to `info` and make running pods use it now.

**Verify:** new pods carry `LOG_LEVEL=info`.

## 🟡 K2 — Count and delete ConfigMaps by label
Setup: `k create ns w2a-1; k create ns w2a-2; for i in 1 2 3; do k -n w2a-1 create cm c$i; k -n w2a-1 label cm c$i purpose=cache; done; k -n w2a-1 create cm x1; for i in 1 2 3; do k -n w2a-2 create cm e$i; k -n w2a-2 label cm e$i purpose=expired; done; k -n w2a-2 create cm keep`.
In `w2a-1` find how many ConfigMaps are tagged for the `cache` purpose and write just that number to `~/cf-count`. In `w2a-2` remove every ConfigMap tagged for the `expired` purpose with a single command, leaving the others untouched.

**Verify:** `cat ~/cf-count` → `3` (just the number); `k -n w2a-2 get cm` → only `keep` (and `kube-root-ca.crt`).

## 🟡 K3 — One config source feeds env, arguments and a file
Namespace `cm6x`. ConfigMap `app-cfg` with keys `PORT=9000` and `MODE=debug`. (1) Pod `echo` (`busybox:1.36`, runs once and is never restarted, container named `main`) must print one line to stdout, `serving on 9000 in debug mode`, where the number and the word come from the ConfigMap (these values must not appear literally in the manifest), and no shell is involved in starting the process. (2) Pod `echo2` prints the same line, but the command is started through a shell that does the substitution itself. Show the logs of both Pods, the container name, and the part of the spec that shows where the values come from.

**Verify:** every point of the statement is shown with a command and its output.

## 🔴 R1 — Config as files, one value as a single file, and a missing key
Create a pod `cm-vol` (image `nginx`) that has all of `app-config` available as files under `/etc/appcfg`, and also **only** the `LOG_LEVEL` value as one single file `/etc/loglevel` (the rest of `/etc` must stay intact). Then make the pod also depend on a key `MISSING` that does not exist in the ConfigMap and observe how it fails; finally change it so the pod runs despite the missing key.

**Verify:** `k -n w2a exec cm-vol -- ls /etc/appcfg` shows `APP_ENV  LOG_LEVEL`; `k -n w2a exec cm-vol -- cat /etc/loglevel` shows `info` (a single file, not a directory). For the `MISSING` part, `k -n w2a describe pod cm-vol` shows the failure (`configmap ... not found` / `CreateContainerConfigError`) before the fix, and the pod is `Running` after it.

## 🔴 R2 — Nobody can change this config afterwards
Create ConfigMap `cm-imm` (`k=v`) that nobody can modify after creation (neither its data nor the lock itself), and prove a change is rejected.

**Verify:** an attempt to edit the data of `cm-imm` is rejected by the API server, and so is an attempt to make it editable again; `k -n w2a get cm cm-imm -o jsonpath='{.data.k}'` still prints `v`.

## 🔴 R3 — Multi-line config file in a CM
Store a small multi-line nginx-style snippet in ConfigMap `cm-conf` under the key `site.conf`. Make a pod see it as the file `/etc/nginx/conf.d/site.conf` and read it back intact.

**Verify:** `k -n w2a exec <pod> -- cat /etc/nginx/conf.d/site.conf` shows all lines.

## 🔴 R4 — Pod starts even though the referenced key is absent
Create Pod `optref` with an env var `MAYBE` fed from a ConfigMap key `NOPE` that does **not** exist, and make sure the pod still starts.

**Verify:** pod reaches `Running` although `NOPE` doesn't exist in the ConfigMap; `k -n w2a exec optref -- sh -c 'echo "[$MAYBE]"'` prints `[]`.

**🧹 Cleanup:** `k delete ns w2a; rm -f app.properties vars.env settings.conf app.conf ~/cf-count; k delete ns cm6 cm6x w2a-1 w2a-2 --ignore-not-found`
