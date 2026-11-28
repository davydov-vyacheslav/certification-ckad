# Initial Environment Setup & Local Cluster

> **Prerequisite topic, before Day 1.** Shell and editor setup, then the `kind` cluster (named `ckad`) that every day assumes is up and reachable via `kubectl`. Order: [1-vim](../1-vim/README.md) → [2-shell](../2-shell/README.md) → this page. Tasks live in [practice.md](practice.md).
>
> This is your **daily driver**. For a no-setup browser alternative (travel days, or to sanity-check a solution isn't accidentally kind-specific), see [references.md](../../references.md)'s Practice Environments (Killercoda).

---

## 1. Shell aliases & completion

Put in `~/.bashrc` (and re-source):

```bash
alias k=kubectl
export do='--dry-run=client -o yaml'   # "dry output": generate YAML, don't apply
export now='--force --grace-period=0'  # "delete now": fast pod deletion

# Bash completion (so TAB completes resources/verbs)
source <(kubectl completion bash)
complete -o default -F __start_kubectl k
```

## 2. Editor setup

On the exam you get a vim/nano environment; this config keeps YAML indentation from fighting you (the same config is in [1-vim](../1-vim/README.md), needed there first for the vim drills):

```vim
" ~/.vimrc — survival config for YAML
syntax on                    " highlight keys/strings/comments — makes YAML typos jump out
set bg=dark nu et ts=2 sw=2 ai
" bg=dark  → matches most terminal color schemes (flip to 'light' if yours isn't)
" nu       → number         (line numbers, for "jump to line N" and error messages)
" et       → expandtab      (spaces, not tabs — YAML hates tabs)
" ts=2     → tabstop=2      (a literal Tab character displays as 2 columns)
" sw=2     → shiftwidth=2   (2-space step for indent/outdent, >>/<< and visual->)
" ai       → autoindent     (new lines keep the previous line's indent)
" Press F2 to toggle paste mode when pasting blocks
set pastetoggle=<F2>
```

## 3. Install kind

See <https://kind.sigs.k8s.io/docs/user/quick-start/>:

```bash
# macOS
brew install kind kubectl
# Linux (amd64)
curl -Lo ./kind https://kind.sigs.k8s.io/dl/latest/kind-linux-amd64
chmod +x ./kind && sudo mv ./kind /usr/local/bin/kind
```

## 4. A CKAD-friendly multi-node cluster

Sample configuration (control-plane + 1 worker, ports mapped for Ingress practice) is provided in [`kind-ckad.yaml`](kind-ckad.yaml).

```bash
kind create cluster --name ckad --config kind-ckad.yaml
kubectl get nodes -o wide      # expect 1 control-plane + 1 worker, all Ready
```

## 5. Optional pieces you'll need on specific days

```bash
# Ingress controller (Day 16) — kind-specific manifest
# Pin a release tag instead of `main`; controller-v1.12.1 is an example, take a current tag (see https://github.com/kubernetes/ingress-nginx/releases, manifest deploy/static/provider/kind/deploy.yaml).
# Note: the ingress-nginx project has announced the end of its maintenance (around March 2026); it is still fine for practising Ingress here, but check its status.
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.12.1/deploy/static/provider/kind/deploy.yaml
# the kind manifest no longer pins the controller to the node with the 80/443 port mapping
kubectl -n ingress-nginx patch deployment ingress-nginx-controller \
  -p '{"spec":{"template":{"spec":{"nodeSelector":{"ingress-ready":"true"}}}}}'
kubectl -n ingress-nginx rollout status deployment ingress-nginx-controller --timeout=120s

# metrics-server (Day 14 for `kubectl top`, Day 19 for HPA) — needs an insecure-kubelet patch on kind
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl -n kube-system patch deployment metrics-server --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'

# Local registry (Day 20's image build, and any day you want to run something you built
# yourself). Start the registry and wire it into the cluster's docker network:
docker run -d --restart=always -p "127.0.0.1:5001:5000" --name kind-registry registry:2
docker network connect kind kind-registry || true   # "|| true": harmless if already connected

# Point each node's containerd at the registry via config_path (the mirrors= TOML key kind
# used to recommend now conflicts with newer node images' default config_path and breaks
# kubelet startup entirely — this hosts.toml approach is the current supported method):
for node in $(kind get nodes --name ckad); do
  docker exec "$node" mkdir -p "/etc/containerd/certs.d/localhost:5001"
  cat <<'EOF' | docker exec -i "$node" cp /dev/stdin "/etc/containerd/certs.d/localhost:5001/hosts.toml"
[host."http://kind-registry:5000"]
EOF
done

# Document the registry on the cluster (standard convention some tooling looks for)
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: local-registry-hosting
  namespace: kube-public
data:
  localRegistryHosting.v1: |
    host: "localhost:5001"
    help: "https://kind.sigs.k8s.io/docs/user/local-registry/"
EOF
```

To push an image you built (with `podman` or `docker`) into this registry: `podman tag <image> localhost:5001/<image> && podman push localhost:5001/<image> --tls-verify=false` (no TLS on this throwaway registry). Reference it in a Pod as `image: localhost:5001/<image>`. See [Week 1 Day 2, Task G1(b)](../../week1/practice-day02.md) for a worked example, and [Day 20](../../week4/README.md) for building images.

> **Note:** the `hosts.toml` step above is applied live via `docker exec`, so it works against an already-running cluster too — no need to recreate `ckad` just to pick up the registry. Just rerun the `for node in ...` loop (and the `docker network connect` before it) whenever you rebuild the registry container.

## 6. Storage note

kind ships a default `StorageClass` named **`standard`** (Rancher local-path provisioner), so dynamic PVC provisioning (Day 11) works out of the box: `kubectl get storageclass`.

> 🔖 **Bookmark for the exam:** you may use **kubernetes.io/docs** (and its subdomains) plus **helm.sh/docs** during the exam. Practice *finding* things there now — e.g., the "kubectl Cheat Sheet", and the YAML examples under Concepts/Tasks. Knowing where the copy-pasteable snippets live saves minutes.

## The 30-second bootstrap (on a fresh host)

On the exam (and on killer.sh) every task runs on a separate `ssh` host, so your own `~/.bashrc` and `~/.vimrc` are not there. The hosts already have `k` and completion; do only this at the start of a host:

```bash
cat ~/.vimrc                      # if ts/sw/et are already set, leave it
echo 'set ts=2 sw=2 et' > ~/.vimrc   # otherwise
export do="--dry-run=client -o yaml"   # optional, or type the flags in full
```
Practise writing `--dry-run=client -o yaml` in full as well, so that a missing `$do` never costs you time.

## The six reflexes

Drilled in [practice.md](practice.md) and throughout the program:

| # | Reflex | Command |
|---|---|---|
| 0 | default namespace | `k config set-context --current --namespace=dev` |
| 1 | Pod manifest without creating it | `k run nginx --image=nginx $do > pod.yaml` |
| 2 | Deployment manifest | `k create deploy web --image=nginx --replicas=3 $do > deploy.yaml` |
| 3 | one-off pod that runs a command and exits | `k run test --image=busybox --restart=Never -it --rm -- sh -c 'echo hi'` |
| 4 | expose fast | `k expose deploy web --port=80 --target-port=8080 --name=web-svc` |
| 5 | explain any field | `k explain pod.spec.containers.resources --recursive` |
