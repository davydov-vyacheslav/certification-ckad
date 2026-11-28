# Shell Toolbox for kubectl Output

> **Prerequisite topic.** The exam says "write the names to `/path/file`", "count them", "sort by X", "decode this". Doing that by hand costs minutes; a one-liner costs seconds. This page is the whole toolbox. Tasks: [practice.md](practice.md).
>
> The shell aliases (`k`, `$do`, `$now`) are set up in [week0/3-cluster-setup-local](../3-cluster-setup-local/README.md). Here, type `kubectl` in full.

---

## The idea: a pipeline

`kubectl` prints text. Each tool below does one small job on that text; chain them with `|`, redirect the end with `> file`.

| Job | Tool | Example |
|---|---|---|
| Pick a column | `awk '{print $2}'` | `kubectl get pods -A --no-headers \| awk '{print $2}'` |
| Pick by delimiter | `cut -d/ -f2`, `awk -F:` | `kubectl get pods -o name \| cut -d/ -f2` |
| Keep / drop lines | `grep`, `grep -v`, `grep -E 'a\|b'` | `... \| grep -v Running` |
| Filter by a value | `awk '$4 > 0'` | pods with RESTARTS > 0 |
| Count lines | `wc -l` | `... \| wc -l` |
| Count per value | `sort \| uniq -c \| sort -rn` | pods per namespace |
| Unique values | `sort -u` | distinct namespaces |
| Replace text | `sed 's/a/b/'`, `tr 'a-z' 'A-Z'` | strip a suffix |
| First / last lines | `head -n1`, `tail -n+2` | skip the header |
| Build commands from lines | `xargs` | `... \| xargs -n1 kubectl delete pod` |
| Save and show | `tee file` | `... \| tee out.txt` |
| YAML/JSON fields | `yq '.spec.containers[].image'`, `jq` | read a manifest |
| base64 | `base64 -d`, `echo -n x \| base64` | Secrets |

## Output control inside kubectl (prefer it to grep)

```bash
kubectl get pods -A --no-headers                     # no header line to strip
kubectl get pods -o name                             # pod/<name>, so cut -d/ -f2 for the bare name
kubectl get pods --sort-by=.metadata.creationTimestamp
kubectl get pods -o custom-columns=NS:.metadata.namespace,NAME:.metadata.name,IMG:.spec.containers[*].image
kubectl get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}{" "}{.metadata.name}{"\n"}{end}'
kubectl get secret s -o jsonpath='{.data.token}' | base64 -d
```

`--sort-by` always sorts ascending: reverse with `| tac`. `-o yaml | grep image:` also matches `status.containerStatuses[].image`, so use jsonpath on `.spec.containers` (and `.spec.initContainers`) instead.

## Traps that cost points

- `uniq` only merges **adjacent** lines. Always `sort` first.
- `sort -u` dedups, it does not count. Counting is `sort | uniq -c`; descending order is `sort -rn` (not `-u`).
- `uniq -c` pads with spaces. To get clean `name count`, finish with `awk '{print $2, $1}'`.
- `echo` appends `\n`. For Secret values and files compared by bytes use `echo -n` and check with `wc -c`.
- `kubectl get -o name` has the `pod/` prefix. Writing it into an answer file when only the name is asked loses the point.
- Quotes: `'...'` stops the shell from touching `$1`, `$do` or `{}`. `"..."` expands variables.
- Redirect: `>` overwrites, `>>` appends. Check the file with `cat` or `wc -l` before moving on.
- Run the command **without** the redirect first and read the output.

**Read:** [kubectl cheat sheet](https://kubernetes.io/docs/reference/kubectl/quick-reference/) · [JSONPath support](https://kubernetes.io/docs/reference/kubectl/jsonpath/)
