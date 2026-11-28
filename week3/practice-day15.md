# Day 15 — Services: ClusterIP, NodePort, headless

> Theory: [README.md](README.md#day-15--services-clusterip-nodeport-headless)

> Namespace `w3e` for the extra reps below. A Service gives a stable address + load balancing to a set of pods (selected by labels).

---

## 🟢 G1 — ClusterIP and an in-cluster smoke test
Create a deployment `api` (image `nginx`, 3 replicas), expose it as a ClusterIP Service on port 80, and curl it from a throwaway pod by DNS name.

**Verify:** 3 endpoints; the probe pod retrieves nginx's page.

## 🟢 G2 — ClusterIP
Create Deployment `web` (`nginx`) and expose it as a ClusterIP Service on port 80.

**Verify:** a `ClusterIP` Service exists; `k -n w3e get endpointslices -l kubernetes.io/service-name=web` lists the pod IP.

## 🟢 G3 — NodePort
Expose `web` as a NodePort Service `web-np`.

**Verify:** a node port (30000–32767) is allocated; endpoints are populated.

## 🟢 G4 — Check endpoints
Confirm `web`'s Service is actually backed by pods.

**Verify:** both show the pod IP(s).

---

## 🟡 Y1 — Reach the app from a node on a chosen high port
Expose the `api` deployment via a **NodePort** Service `api-np` where the Service `port` is `8080`, the `targetPort` is `80` (the container), and the `nodePort` is `30080`. Reach it from the node.

**Verify:** `PORT(S)` shows `8080:30080/TCP`; curling `:30080` on a node returns nginx HTML.

## 🟡 Y2 — Traffic lands by port name, not number
Expose a Deployment whose container port is named `http`, with the Service targeting the **name** (not the number).

**Verify:** endpoints populate and traffic lands.

## 🟡 Y3 — One Service answers on two ports
Create a Service `multi` exposing both port 80 (→8080) and 443 (→8443) for a deployment.

**Verify:** `k -n w3e get svc multi` lists both ports.

## 🟡 Y4 — A Service with no endpoints starts routing
Service `api` returns nothing: its selector is `app=apiv1` (pods are `app=api`) and `targetPort: 80` (container listens on 8080). Fix both.

**Verify:** endpoints list pod IPs.

---

## 🟡 K1 — An in-cluster Service becomes reachable from outside
Namespace `svc15x`. Pod `nginx` (`nginx`, port 80) and an in-cluster-only Service `nginx` on port 80 for it. Check its endpoints. Then make the same Service (do not recreate it; prove it is the same object) reachable on a port of every node, find that port and reach the Pod via the IP of node `ckad-worker` and that port from a temporary Pod.

**Verify:** every point of the statement is shown with a command and its output.

## 🔴 R1 — Per-pod DNS names for a StatefulSet + make a dead Service serve traffic
**(a)** Create Service `db` and a StatefulSet `db` (2 replicas, nginx) so that each pod gets a stable DNS name (`db-0.db`, `db-1.db`) that resolves directly to that pod's IP (no virtual IP), **and** its own 1Gi single-writer persistent storage mounted at `/data`. Resolve those names from a pod. **(b)** Given [assets/day-15/broken-svc.yaml](assets/day-15/broken-svc.yaml) (a Service that does not serve traffic), find and fix every cause.


**Verify (a):** `db-0.db...` resolves to a pod IP; `k get pvc` shows one PVC per replica (`data-db-0`, `data-db-1`). **(b):** the Service `orders` lists 2 backend addresses (`k get endpointslices -l kubernetes.io/service-name=orders`) and a request through it from a throwaway Pod returns the nginx page.

## 🔴 R2 — A cluster name that is an alias for an outside host
Create a Service `ext` so that in-cluster lookups of `ext` return an alias to the external name `example.com`, with no pods or proxying involved.

**Verify:** `k -n w3e run t --image=busybox -it --rm --restart=Never -- nslookup ext.w3e.svc.cluster.local` returns a CNAME to `example.com`.

## 🔴 R3 — Keep a client on the same backend
Setup: `k create ns w3e 2>/dev/null; k -n w3e create deployment web --image=nginx --replicas=3; k -n w3e expose deployment web --port=80`.
Namespace `w3e`. Make Service `web` serve a given client from the same Pod on every request.

**Verify:** repeated requests from one client Pod hit the same backend: 10 requests from one client Pod show up in the logs of a single backend Pod.

## 🔴 R4 — A stable in-cluster name for a backend outside the cluster
Create Service `mysql` (port 3306) that sends traffic to the external address `192.0.2.10:3306`, which is not a Pod in the cluster.

**Verify:** `k -n w3e get endpointslices -l kubernetes.io/service-name=mysql` shows the external address.

**🧹 Cleanup:** `k delete ns w3e; k delete ns svc15x --ignore-not-found`
