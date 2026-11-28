# Day 7 — Secrets & ServiceAccounts

> Theory: [README.md](README.md#day-7--secrets--serviceaccounts)

## 🟢 G1 — Create and inspect a Secret
Create a generic Secret `db-cred` with `username=admin` and `password=s3cr3t`. Show that the stored values are base64, then decode the password.

**Verify:** decoded password is `s3cr3t`.

## 🟢 G2 — Secret from a file
Create `token.txt` (`abc123`), then Secret `s-file` from it.

**Verify:** decodes to `abc123`. (`echo -n` avoids a trailing newline in the value.)

## 🟢 G3 — Create a ServiceAccount
Create ServiceAccount `app-sa`.

**Verify:** the SA exists.

## 🟢 K1 — Short-lived ServiceAccount token
Namespace `tok7`. ServiceAccount `myuser`. Obtain an API token for it that is valid for 30 minutes and show the subject (`sub`) and expiry (`exp`) claims from the token.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 Y1 — App reads a password from env and files, pulls from a private registry
**(a)** Create a pod `sec-consumer` (busybox, `sleep 3600`) that exposes `password` from `db-cred` as env var `DB_PASS`, and also mounts the whole secret at `/etc/db`.
**(b)** Create a docker-registry secret `regcred` for server `registry.example.com` (user `bob`, password `pw`, email `bob@example.com`) and reference it via `imagePullSecrets` in a pod `private-app`.

**Verify (b):** `k get pod private-app -o jsonpath='{.spec.imagePullSecrets[0].name}'` → `regcred`. (The image won't actually pull without a real registry — the exam scores the *reference*, not a successful pull.)

## 🟡 Y2 — Password reaches the container as an env var
Create Pod `senv` (`busybox`, `sleep 3600`) exposing `s-lit`'s `pass` as env `DB_PASS`.

**Verify:** `k -n w2b exec senv -- printenv DB_PASS` → `p@ss`.

## 🟡 Y3 — Credentials appear as readable files, already decoded
Mount `s-lit` into Pod `svol` (`busybox`, `sleep 3600`) at `/etc/secret`. Confirm each key is a file with its **decoded** content.

**Verify:** `k -n w2b exec svol -- cat /etc/secret/user` → `admin` (already decoded in the file).

## 🟡 Y4 — Pod can authenticate to a private registry
Create a docker-registry Secret `regcred` and a Pod `pullp` that uses it via `imagePullSecrets`.

**Verify:** `k -n w2b get pod pullp -o jsonpath='{.spec.imagePullSecrets}'` lists `regcred`.

## 🟡 Y5 — Pod runs under a dedicated identity with a token
Run Pod `sa-pod` (`nginx`) as `app-sa` and confirm the token is mounted.

**Verify:** `k -n w2b get pod sa-pod -o jsonpath='{.spec.serviceAccountName}'` → `app-sa`; the token lives at `/var/run/secrets/kubernetes.io/serviceaccount/token`.

## 🟡 K2 — A permanent API token exists for a service identity
In namespace `w2b` ServiceAccount `neptune-sa` exists (create it). Since Kubernetes 1.24 no token Secret is created automatically. Obtain a non-expiring token for this ServiceAccount, stored as a Secret in the cluster, and write the **plain-text (decoded)** token into `~/token`.

**Verify:** `k -n w2b get secret -o jsonpath='{.items[*].type}'` contains `kubernetes.io/service-account-token`; `wc -c ~/token` > 800 and the last byte is not a newline.

## 🟡 K3 — A private key is available to the app but read-only
Namespace `sec7`. File `id_rsa` with any text. Store it as an SSH-credential Secret `ssh-sec` (the Secret type must be the dedicated SSH one). Pod `consumer` (`nginx`) must see the Secret's files under `/var/app` and be unable to modify them. Show the file content from inside the Pod and prove that writing to `/var/app` is impossible.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K4 — Pod pulls its image with stored registry credentials
Namespace `sec7b`. File `config.json` in Docker credentials format with a single registry `registry.example.com` (any credentials). Create a Secret `regcred2` from this file, of the type suited for registry credentials. Pod `pull2` (`nginx`) must use it when pulling its image. Show the Secret type and where the Pod spec refers to it.

**Verify:** every point of the statement is shown with a command and its output.

## 🟡 K5 — App with config, secret and identity wired in
Namespace `app7`. ConfigMap `app-config` with `LOG_LEVEL=debug`. Secret `db-creds` with `username=admin` and `password=s3cr3t`. ServiceAccount `api-sa`. Pod `api` (`busybox:1.36`, runs `sleep 3600`) runs under `api-sa`, sees `LOG_LEVEL` from the ConfigMap as an environment variable, and has the Secret's files under `/etc/db` without being able to change them.

**Verify:** `k -n app7 get pod api` is `Running`; `k -n app7 exec api -- sh -c 'echo $LOG_LEVEL; ls /etc/db; touch /etc/db/x'` prints `debug`, the two file names `password` and `username`, and a read-only filesystem error; `k -n app7 get pod api -o jsonpath='{.spec.serviceAccountName}'` prints `api-sa`.

## 🔴 R1 — ServiceAccounts: dedicated identity, and a Pod with no API credentials
**(a)** Create a ServiceAccount `app-sa`. Create a Deployment `sa-app` (image `nginx`, 1 replica) whose pods run under the identity `app-sa`. Confirm the pods use it and that they can read an API token.
**(b)** Create a pod `no-token` (busybox, `sleep 3600`) that has no API credentials available inside the container at all.

**Verify:** `sa-app` pods report `app-sa`; `no-token` has no token directory. (Granting that SA actual permissions is RBAC — see **Day 18**.)

## 🔴 R2 — TLS secret
Generate a self-signed certificate and key and store them in the cluster as Secret `tls-sec`, using the Secret type intended for TLS.

**Verify:** type is `kubernetes.io/tls` with `tls.crt` + `tls.key` keys. This is what an Ingress references for HTTPS (Day 16).

## 🔴 R3 — Every Pod of this identity is credential-free unless it asks otherwise
In namespace `w2b` create ServiceAccount `quiet-sa`. Create Deployment `quiet` (`nginx`, 2 replicas) running as `quiet-sa`, and make sure that no Pod using `quiet-sa` carries API credentials by default, including Pods created later by anyone who just sets `serviceAccountName: quiet-sa`. One exception: Pod `needs-api` (`busybox`, `sleep 3600`) also runs as `quiet-sa` but must still be able to read an API token.

**Verify:** `k -n w2b exec deploy/quiet -- ls /var/run/secrets/kubernetes.io/serviceaccount` fails; `k -n w2b exec needs-api -- ls /var/run/secrets/kubernetes.io/serviceaccount` lists `token`.

## 🔴 R4 — Short-lived, audience-restricted token that the kubelet renews
Create Pod `projtok` (`nginx`) that finds, at `/var/run/secrets/tokens/token`, a short-lived token of its ServiceAccount issued for the audience `vault`, valid for 1 hour and refreshed by the kubelet (not the default token).

**Verify:** `k -n w2b exec projtok -- cat /var/run/secrets/tokens/token` returns a JWT whose decoded payload shows `"aud":["vault"]` and an `exp` about one hour after `iat`.

**🧹 Cleanup:** `k delete ns w2b; rm -f token.txt ~/token tls.crt tls.key; k delete ns sec7 sec7b tok7 --ignore-not-found; k delete ns app7 --ignore-not-found`
