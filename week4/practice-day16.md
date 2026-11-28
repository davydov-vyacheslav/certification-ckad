# Day 16 — Ingress & Gateway API — Practice

> 🔧 **Prereq:** the ingress-nginx controller from [week0/3-cluster-setup-local/](../week0/3-cluster-setup-local/README.md). Confirm: `k get pods -n ingress-nginx`.
> ℹ️ **Gateway API tasks** additionally need the Gateway API CRDs + a Gateway controller installed. Easiest on a Killercoda Gateway scenario; the **manifests** below are what the exam grades regardless of controller.

## Setup

**Section A backends, namespace `w4a`:**
```bash
k create ns w4a
k -n w4a create deployment foo --image=hashicorp/http-echo -- /http-echo -text=foo -listen=:5678
k -n w4a create deployment bar --image=hashicorp/http-echo -- /http-echo -text=bar -listen=:5678
k -n w4a expose deployment foo --port=80 --target-port=5678
k -n w4a expose deployment bar --port=80 --target-port=5678
```
**Section B backends, namespace `w4b`:** same `foo`/`bar` pattern as above, in namespace `w4b`.

---

## 🟢 G1 — Single-rule Ingress
Create a deployment `site` (nginx) + Service `site` (port 80). Create an Ingress `site-ing` routing host `site.local` path `/` to `site:80`. Test with a Host header.

**Verify:** the curl returns nginx HTML.

## 🟢 G2 — Exact vs Prefix pathType
Add a rule where `/exact` is `Exact` and `/pre` is `Prefix`; explain the difference.

**Verify:** `/exact` matches only that exact path; `/pre`, `/pre/x`, `/pre/y/z` all match the Prefix rule.

## 🟢 G3 — Default backend
Create an Ingress with a **default backend** (catch-all) sending unmatched requests to `foo:80`.

**Verify:** a request to any unmatched path/host returns `foo`.

## 🟢 G4 — Inspect the Gateway CRDs
List the Gateway API resource types and any installed GatewayClass.

**Verify:** you see `gateways`, `httproutes`, `gatewayclasses` (and a GatewayClass if a controller is installed).

## 🟢 G5 — Create a Gateway
Create Gateway `web-gw` (gatewayClassName your controller's class, e.g. `nginx`) with an HTTP listener on port 80.

**Verify:** `k -n w4b get gateway web-gw` shows it `Programmed` (once a controller reconciles it).

## 🟢 G6 — Simple HTTPRoute
Attach an HTTPRoute `r` to `web-gw` sending host `app.local` to `foo:80`.

**Verify:** `k -n w4b get httproute r` shows it attached; requests for `app.local` reach `foo`.

## 🟡 Y1 — Two hosts, apps split by path, one host on HTTPS
Create two services `app1` and `app2`. Build an Ingress `fan` so that `shop.local/app1` → `app1:80` and `shop.local/app2` → `app2:80`, plus a second host `admin.local/` → `app1:80`. Add TLS for `shop.local` using a self-signed cert stored in a Secret.

**Verify:** `/app1` and `/app2` reach the right backends; HTTPS works for `shop.local`; `k describe ingress fan` lists the TLS entry.

## 🟡 Y2 — One host serves two backends by URL path
One host `app.local`: `/foo` → `foo:80`, `/bar` → `bar:80`.

**Verify:** `curl -H 'Host: app.local' localhost/foo` → `foo`; `/bar` → `bar`.

## 🟡 Y3 — The Host header alone picks the backend
Route `foo.local` → `foo:80` and `bar.local` → `bar:80`.

**Verify:** the `Host` header alone selects the backend (`curl -H 'Host: bar.local' localhost/` → `bar`).

## 🟡 Y4 — app.local is reachable over HTTPS
Add TLS for `app.local` using a secret `app-tls` (generate a self-signed cert first).

**Verify:** `curl -k --resolve app.local:443:127.0.0.1 https://app.local/` → `foo`.

## 🟡 Y5 — Backend receives the path without the /api prefix
Route `/api(/|$)(.*)` to `foo:80` but strip the `/api` prefix using the nginx rewrite-target annotation.

**Verify:** `/api/x` reaches the backend as `/x`.

## 🟡 Y6 — Two URL paths reach two backends (Gateway API)
One HTTPRoute: `/foo` → `foo:80`, `/bar` → `bar:80`.

**Verify:** `/foo` → foo, `/bar` → bar.

## 🟡 Y7 — A canary header sends requests to another backend
Route requests with header `x-env: canary` to `bar`, everything else to `foo`.

**Verify:** `curl -H 'x-env: canary' ...` → bar; without it → foo.

## 🟡 Y8 — Nine tenths of traffic to foo, one tenth to bar
Send 90% to `foo:80`, 10% to `bar:80`.

**Verify:** ~9 of 10 requests hit `foo`.

## 🟡 Y9 — Both hostnames reach the same backend
Make the route serve both `app.local` and `www.app.local`.

**Verify:** both hostnames reach `foo`.

## 🟡 K1 — Shop is reachable by hostname through the ingress controller
Time limit: 8 min.

**Setup:**
```bash
k create ns diag
k -n diag create deployment shop --image=nginx:1.27 --replicas=3
k -n diag expose deployment shop --name=shop-svc --port=80
```
In namespace `diag`, publish Service `shop-svc` through the nginx ingress class under the hostname `shop.local`: every path starting at `/` must go to `shop-svc` on port 80. Name the object `shop-ing`. Then prove from the command line that a request for `shop.local` returns the nginx page, and that a request for a different hostname does not.

**Verify:** `k get ingress -n diag` shows `shop-ing` with class `nginx` and host `shop.local`; `curl -H "Host: shop.local" http://localhost/` returns the nginx welcome page; `curl -H "Host: other.local" http://localhost/` returns something else (404). If the controller is not reachable on localhost: `k -n ingress-nginx port-forward svc/ingress-nginx-controller 8080:80` and `curl` against `127.0.0.1:8080`.

## 🔴 R1 — Role-oriented routing for `web-gw`
Model the same routing with the newer, role-oriented routing API (the cluster may not have its API types yet): an entry point `web-gw` accepting HTTP on port 80, and a route `web-route` attached to it that sends path `/v2` to service `app2` and everything else to `app1`. *(A Gateway controller must implement the class to actually serve traffic; authoring the objects correctly is the exam-relevant skill.)*

**Verify:** the API types for this routing model exist; `web-gw` and `web-route` are accepted without schema errors; the route is attached to `web-gw`.

## 🔴 R2 — Multi-host TLS
`foo.local` and `bar.local` must both be reachable over HTTPS, each routed to its own Service and presenting its own certificate, all defined by one single routing object.

**Verify:** each host serves HTTPS with its own cert.

## 🔴 R3 — Ingress without a class is still served
An Ingress that does not name any class must still be picked up by the nginx controller.

**Verify:** a new Ingress with **no** `ingressClassName` is still handled by nginx.

## 🔴 R4 — 10% of traffic to a canary backend
`app.local` must answer from `bar` for about 10% of requests and from `foo` for the rest.

**Verify:** ~1 in 10 requests to `app.local` returns `bar`.

## 🔴 R5 — HTTPS entry on `web-gw`
`web-gw` must also accept HTTPS on port 443 and terminate TLS with the certificate stored in Secret `gw-tls`.

**Verify:** the listener appears in `k -n w4b get gateway web-gw -o yaml`; HTTPS terminates with the referenced cert.

## 🔴 R6 — Extra header on requests reaching the backend
Requests that reach `foo` through the route must arrive at the backend carrying an extra header `x-source: gateway`.

**Verify:** the backend receives `x-source: gateway`.

## 🔴 R7 — Route to a Service in another namespace
The Gateway in `w4b` must be able to route to a Service in another namespace `backend-ns`, although by default no namespace may be referenced from another. Make it work and explain why it is refused otherwise.

**Verify:** before your change the route's status reports the backend as refused; afterwards the route is fully accepted and requests reach the Service in `backend-ns`.

---

**🧹 Cleanup:** `k delete ns w4a w4b backend-ns --ignore-not-found; rm -f t.crt t.key; k delete ns diag --ignore-not-found`
