# Vim for the Exam — Practice

> Theory lives in [README.md](README.md), read that first. Same rules as the main program: **attempt the task before asking the mentor for a solution**, type don't paste, time-box yourself.
>
>
> Do every task **without touching the arrow keys or the mouse** — that's the whole point.

---

## 🟢 V1 — Navigate and edit with hjkl only (5 min)

Create this file as `pod.yaml`:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web
spec:
  containers:
  - name: web
    image: nginx:1.25
```
Open it in vim. Using only `hjkl` to move (no arrow keys), get the cursor onto `1.25`, change it to `1.27` with `cw`, then save and quit.

**Verify:** `grep image pod.yaml` → `image: nginx:1.27`.

---

## 🟢 V2 — Fix a broken indentation with Visual-mode indent (10 min)

Create this file as `broken.yaml` exactly as shown (note the container's `- name:` line is indented **two spaces too far**, which breaks it out of the `containers:` list):
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web
spec:
  containers:
    - name: web
      image: nginx:1.27
```
Fix it **without** manually counting/deleting spaces character by character: enter Visual line mode (`V`) on the two misindented lines, extend the selection, and outdent with `<` until they line up under `containers:` correctly (2 spaces, matching `metadata:`/`spec:`).

**Verify:** `kubectl apply --dry-run=client -f broken.yaml` succeeds (it fails before your fix, with a schema/parsing error).

---

## 🟡 V3 — Bump every image tag in a manifest at once (15 min)

Create this file as `multi.yaml`:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: multi
spec:
  containers:
  - name: app
    image: nginx:1.25
  - name: sidecar
    image: nginx:1.25
  - name: helper
    image: nginx:1.25
```
**(a)** First, use `/nginx:1.25` then `n` twice to jump through all three matches one at a time (just to build the muscle memory — don't change anything yet). **(b)** Now fix all three at once with a single `:%s` command bumping every `nginx:1.25` to `nginx:1.27`.

**Verify:** `grep -c 'nginx:1.27' multi.yaml` → `3`.

---

## 🟡 V4 — Turn a one-container Pod into two by copying its block (20 min)

Starting from `pod.yaml` (the fixed version from V1, one container named `web`), use Visual line mode to select the entire container block (from `- name: web` through its `image:` line), yank it (`y`), paste a copy right below (`p`), then edit **only the pasted copy** so the Pod ends up with two containers: the original `web` (`nginx:1.27`) and a new one named `logger` running `busybox`.

**Verify:** the Pod has two containers with distinct `name`s (`web`, `logger`) and distinct images; `kubectl apply --dry-run=client -f pod.yaml` succeeds.

---

## 🔴 V5 — Timed drill: fix everything in one pass (10 min, self-timed)

Create this file as `messy.yaml` **exactly** as shown — it has multiple, independent problems:
```yaml
apiVersion: v1
kind: Pod
metadata:
  name: messy
spec:
  containers:
    - name: app
      image: nginx:1.25
  - name: sidecar
    image: nginx:1.25
```
Set a 3-minute timer. Using vim only (no manual retyping of the whole file), fix **all** of the following in one editing session: (1) the indentation is inconsistent between the two container entries — make both consistent and valid; (2) both images are on the old tag `nginx:1.25` — both must end up on `nginx:1.27`, changed in a single editing action rather than line by line; (3) add a third container named `sidecar2`, identical to `sidecar` apart from its name, without retyping it.

**Verify:** `kubectl apply --dry-run=client -f messy.yaml` succeeds; the Pod has exactly three containers (`app`, `sidecar`, `sidecar2`), all on `nginx:1.27`.
