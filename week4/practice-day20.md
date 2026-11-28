# Day 20 — Container images: build, ship, run — Practice

> Container images are on the exam. Commands use `podman`; with Docker just swap the binary.

## 🟢 G1 — Write, build, run, verify (5–15 min)
Write a Dockerfile that starts `FROM docker.io/httpd:2.4` and replaces the default index page with `Hello, CKAD!`. Build it as `simplesite:1.0`, run it publishing container port 80 to host port 8080, and confirm with `curl`.

**Verify:** `curl` returns the custom text; `podman images` lists `simplesite:1.0`.

## 🟢 G2 — Save and load an image
Save `simplesite:1.0` to `simplesite.tar`, delete the image, then restore it from the tar. Check that the tag survived.

**Verify:** `podman images` lists `simplesite:1.0` again after `load`; the tar file exists and is non-empty.

## 🟢 G3 — Container lifecycle
Run `simplesite:1.0` detached as `web` with host port 8081, passing `-e MODE=prod`. Then: show its last 5 log lines, run `printenv MODE` inside it, copy `/usr/local/apache2/htdocs/index.html` to the current directory, stop it, show it in the list of **all** containers, remove it.

**Verify:** `printenv` prints `prod`; the copied file contains `Hello, CKAD!`; after `rm`, `podman ps -a` no longer lists `web`.

## 🟡 Y1 — Runtime image ships only the built page (25–40 min)
Given three HTML fragments (below), write a **multi-stage** Dockerfile: build stage (`alpine`) concatenates the fragments into one `index.html`; runtime stage (`nginx:alpine`) ships **only** that built file — the build stage and source fragments never reach the runtime image. Build and tag it `site:1.0`, then run and verify it **locally with podman** (no cluster involved — this topic is pure image-building; you already know from Week 1 how to run it in Kubernetes).

```bash
mkdir site && cd site
echo '<html><body>'      > header.txt
echo '<h1>Hello, CKAD!</h1>' > body.txt
echo '</body></html>'    > footer.txt
```

**Verify:** `curl` returns the concatenated HTML; `podman history site:1.0` shows the final image is just `nginx:alpine` plus one small `COPY` layer — no `alpine` builder, no source fragments.

## 🟡 Y2 — Restored image keeps its metadata, flattened one loses it (15–20 min)
Using `site:1.0` from Y1: (1) write it to `site.tar` with `save`, remove the image, restore it with `load`. (2) Start a container `site` from it, `export` the container filesystem to `site-fs.tar`, and `import` it as `site:flat`. Compare the two images and say what was lost.

**Verify:** after `load`, `podman images` lists `site:1.0` with its tag and `podman history` shows several layers. `site:flat` has a single layer, no `CMD`/`ENV` (`podman inspect site:flat`), and `podman run --rm site:flat` fails until you pass a command or `--change 'CMD ...'`.

## 🟡 Y3 — One image runs from a local registry under two tags (15–20 min)
Start a throw-away registry (`registry:2`, host port 5001) if the one from [week0/3-cluster-setup-local/](../week0/3-cluster-setup-local/README.md) is not running. Tag `site:1.0` as `localhost:5001/team/site:1.0` **and** `localhost:5001/team/site:latest`, push both, delete the local copies, then run a container from the registry image.

**Verify:** `curl localhost:5001/v2/team/site/tags/list` shows both tags; the container answers on its published port; `podman images` shows the pulled image after the delete.

## 🔴 R1 — A Dockerfile that builds fine but doesn't run right, then a cache fix (40–60 min)
Set up this build context first:

```bash
mkdir -p buildctx/libs && cd buildctx
echo "font-a data" > libs/font-a.txt
echo "font-b data" > libs/font-b.txt
printf '#!/bin/sh\nwhile true; do echo hi; sleep 5; done\n' > app.sh
```

`libs/` stands in for a handful of rarely-changing static files (think fonts, vendored assets — anything that doesn't change every commit); `app.sh` stands in for your "application" (changes often). Save the Dockerfile below as `buildctx/Dockerfile`, build it, and run it. **The build itself succeeds with no errors** — that's the trap. Something is still wrong with the *image*. Find it, fix it, and — once you're in there — also reorder the Dockerfile so that changing `app.sh` doesn't needlessly invalidate the `libs/` processing step.

```Dockerfile
# broken.Dockerfile
FROM busybox:1.36
COPY . .
RUN find libs -type f -exec md5sum {} \; > libs.sum
CMD sh app.sh
WORKDIR /app
```

**Verify:** `podman build -t broken -f Dockerfile .` completes with no errors. running `broken` does not give you a working container (show how you notice, and what `podman run --rm broken sh -c 'ls'` prints). After your fix, `podman run --rm app:1.0 sh -c 'ls'` shows `app.sh`, `libs`, and `libs.sum`; rebuilding after touching only `app.sh` shows the `libs.sum` layer as `CACHED`.

## 🔴 R2 — Debug a container that exits (20–30 min)
Build this image, run it, and find out why it exits at once without changing the image first. Then fix the Dockerfile so the container stays up and serves.

```Dockerfile
FROM nginx:alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
ENTRYPOINT ["nginx"]
CMD ["-g", "daemon on;"]
```
```bash
printf 'server {
  listen 80
  location / { return 200 "ok\n"; }
}
' > nginx.conf
```

**Verify:** you name every root cause of the exit, backed by evidence (container logs and the image's start command). After the fix `curl localhost:8080` returns `ok` and `podman ps` shows the container `Up`.

## 🔴 K1 — Run and inspect a container without a shell
Start container `web` from `simplesite:1.0`, reachable on host port 8080. Show the default page it serves without ever opening a shell in it. Have a second container `cold` from the same image that exists but is not running, and show its status. Save the complete filesystem of `web` as `web.tar` and list its first 5 entries. Leave no containers behind.

**Verify:** every point of the statement is shown with a command and its output.

## 🔴 K2 — Edit, build, push, run, log, load
Setup:
```bash
mkdir -p ~/sun && cd ~/sun
cat > Dockerfile <<'EOT'
FROM alpine:3.20
ENV SUN_CIPHER_ID=changeme
CMD ["sh","-c","while true; do echo \"cipher=$SUN_CIPHER_ID\"; sleep 5; done"]
EOT
podman pull alpine:3.20 && podman save -o ~/container.tar alpine:3.20 && podman rmi alpine:3.20
```
(1) The container must print the cipher id `5b9c1065-e39d-4a43-a04a-e59bcea3e03f`. (2) Publish the result as `localhost:5001/sun-cipher:v1` in the local registry. (3) Run it in the background as `sun-cipher`. (4) Save what it has printed so far to `~/sun-logs`. (5) Restore `alpine:3.20` into local storage from `~/container.tar`.

**Verify:** `curl localhost:5001/v2/sun-cipher/tags/list` has `v1`; `grep cipher= ~/sun-logs` shows the new id; `podman images` lists `alpine:3.20` again; `podman ps` shows `sun-cipher` up.

**🧹 Cleanup:** `podman rm -f web site fromreg sun-cipher test 2>/dev/null; podman rm -f registry 2>/dev/null` (the last only if you started a throw-away registry named `registry` for Y3, never the kind registry); `podman rmi -f simplesite:1.0 simplesite:latest site:1.0 site:flat localhost:5001/team/site:1.0 localhost:5001/team/site:latest localhost:5001/sun-cipher:v1 sun-cipher alpine:3.20 2>/dev/null; rm -rf ~/sun ~/container.tar ~/sun-logs simplesite.tar site`
