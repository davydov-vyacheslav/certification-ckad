# Shell Toolbox — Practice

> Theory lives in [README.md](README.md), read that first. Attempt each task before asking the mentor for a solution; type, don't paste. Run the pipeline **without** the redirect first and read the output, then write the file.
>
>
> SH1–SH4 and SH6–SH10 work on a text fixture, no cluster needed. SH5 and SH11–SH13 need the cluster: do them after [week0/3-cluster-setup-local](../3-cluster-setup-local/README.md).

## Fixture

```bash
mkdir -p ~/shell-drill && cd ~/shell-drill
cat > pods.txt <<'EOT'
kube-system   coredns-7db6d8ff4d-abcde   1/1   Running            0   3d
kube-system   coredns-7db6d8ff4d-fghij   1/1   Running            0   3d
kube-system   etcd-ckad-control-plane    1/1   Running            0   3d
kube-system   kube-proxy-x1              1/1   Running            0   3d
kube-system   kube-proxy-x2              1/1   Running            0   3d
dev           web-6d4cf56db6-aaaaa       1/1   Running            0   2h
dev           web-6d4cf56db6-bbbbb       1/1   Running            2   2h
dev           api-5f7b9c8d4-ccccc        0/1   CrashLoopBackOff   7   1h
prod          web-6d4cf56db6-ddddd       1/1   Running            0   1h
prod          api-5f7b9c8d4-eeeee        1/1   Running            0   1h
prod          db-0                       0/1   Pending            0   5m
prod          job-1-fffff                0/1   Completed          0   30m
EOT
```
Columns: `NAMESPACE NAME READY STATUS RESTARTS AGE`, no header.

---

## 🟢 SH1 — Count (3 min)
How many pods are in `pods.txt`? Print only the number.

**Verify:** `12`.

## 🟢 SH2 — Pick a column (3 min)
Write all pod names (column 2) to `names.txt`, one per line.

**Verify:** `wc -l names.txt` → 12; first line `coredns-7db6d8ff4d-abcde`.

## 🟢 SH3 — Filter (4 min)
Write the names of pods whose STATUS is **not** `Running` to `bad.txt`.

**Verify:** `cat bad.txt` → `api-5f7b9c8d4-ccccc`, `db-0`, `job-1-fffff` (three lines, names only).

## 🟢 SH4 — Distinct values (4 min)
Print the distinct namespaces, alphabetically.

**Verify:** `dev`, `kube-system`, `prod` — three lines.

## 🟢 SH5 — Save a list to a file
Save the names of all Namespaces in the cluster to `~/namespaces.txt` (extra columns like STATUS are fine, but names only is cleaner). *(needs cluster, 3 min)*

**Verify:** `wc -l ~/namespaces.txt` equals `kubectl get ns --no-headers | wc -l`; `kube-system` is in the file.

## 🟡 SH6 — Namespaces ranked by pod count (8 min)
Write `ns-count.txt` with lines `<namespace> <count>` (single space, no leading spaces), the namespace with the most pods first.

**Verify:** first line `kube-system 5`, then `prod 4`, then `dev 3`; `head -c1 ns-count.txt` is a letter, not a space.

## 🟡 SH7 — Pods that restarted at least once (6 min)
Write to `restarted.txt` the `name restarts` of pods that restarted at least once (RESTARTS > 0).

**Verify:** two lines: `web-6d4cf56db6-bbbbb 2` and `api-5f7b9c8d4-ccccc 7`.

## 🟡 SH8 — Distinct app names with pod counts (8 min)
Turn the pod names into **app names** by removing the ReplicaSet hash and pod suffix (`web-6d4cf56db6-aaaaa` → `web`, `kube-proxy-x1` → `kube-proxy`, `db-0` → `db`). Print distinct app names with how many pods each has, most first.

**Verify:** `web 3` first; then `kube-proxy 2`, `coredns 2`, `api 2` (any order among equals); then `etcd`, `db`, `job` with 1. Say which `sed`/`cut` rule you chose and where it would break (hint: `kube-proxy`, `cut -d- -f1` gives `kube`).

## 🟡 SH9 — A password that decodes to exactly its own bytes (6 min)
Encode the password `s3cr3t` the way a Secret needs it, then decode it back. Show with `wc -c` that the encoded value has no trailing newline problem: decoding must give exactly 6 bytes.

**Verify:** `echo -n s3cr3t | base64` → `czNjcjN0`; decoded `wc -c` → `6` (with plain `echo` it would be `7`).

## 🟡 SH10 — Distinct images a Pod uses, init containers included (6 min)
```bash
cat > two.yaml <<'EOT'
apiVersion: v1
kind: Pod
metadata:
  name: two
spec:
  initContainers:
  - name: setup
    image: busybox:1.36
  containers:
  - name: app
    image: nginx:1.27
  - name: side
    image: busybox:1.36
EOT
```
Print the distinct images used by this Pod (init containers included) with `yq`, then do the same with `grep`+`awk`+`sort -u` and say which is safer.

**Verify:** `busybox:1.36` and `nginx:1.27`, two lines.

---

## 🔴 SH11 — One line per object from a list (needs cluster, 10 min)
List every Pod in the cluster as `namespace/name`, one per line, sorted, letting `kubectl` itself produce the lines (no awk/cut/sed text parsing of its table output).

**Verify:** `kubectl get pods -A --no-headers | wc -l` equals the number of lines; first line like `ingress-nginx/ingress-nginx-controller-…`.

## 🔴 SH12 — Images in a cluster (needs cluster, 12 min)
Write to `images.txt` the distinct container images that Pods in all namespaces are *specified* to run (init containers included; not what the nodes report having pulled), with counts, most used first.

**Verify:** no `-arm64`/digest duplicates from node-reported image names; counts add up to the total number of containers (`kubectl get pods -A -o jsonpath='{..containers[*].name}' | wc -w`, plus init).

## 🔴 SH13 — Combine kubectl and shell (needs cluster, 10 min)
Create namespaces `sh1`, `sh2`, `sh3` and one pod `p` in each. In one pipeline, delete every pod whose namespace name starts with `sh`, without typing any namespace by hand, then prove they are gone.

**Verify:** `kubectl get pods -A | grep -c ' p '` → `0`; namespaces untouched.

---

**🧹 Cleanup:** `cd ~; rm -rf ~/shell-drill; kubectl delete ns sh1 sh2 sh3 --ignore-not-found`
